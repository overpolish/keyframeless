/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#import "TextStrokes.h"

#import <CoreText/CoreText.h>

#import "TextGlyphStrokes.h"
#import "TextRaster.h"
#import "TextStrokeOwners.h"

// How wide the strokes are drawn, in the host's pixels: thin, as the layers
// measure their own pen width from the segments themselves. The segment
// numbers are drawn a little wider, without antialiasing, so every pixel the
// distance field may take as a stroke has one.
static const CGFloat TextStrokeCoverageWidth = 1.5, TextStrokeNearestWidth = 2.5;

// Every stroke of the text in frame space, in the order a pen draws them,
// each a run of TextStrokePoints; `traced` receives the indices of those
// traced from outlines rather than given by a stroke font.
static NSArray<NSData *> *TextPosedStrokes(TextScene *scene, NSMutableIndexSet *traced) {
  NSMutableArray<NSData *> *strokes = [NSMutableArray array];
  [scene.layout enumerateGlyphsUsingBlock:^(NSUInteger word, NSUInteger character, NSString *characters, CTFontRef font,
                                            CGGlyph glyph, CGPoint origin) {
    NSArray<NSData *> *glyphStrokes = TextGlyphStrokes(font, glyph, characters);
    if (!glyphStrokes.count) return;
    if (!TextGlyphHasPenStrokes(font, characters)) [traced addIndexesInRange:NSMakeRange(strokes.count, glyphStrokes.count)];
    CGFloat size = CTFontGetSize(font);
    // Placed at the glyph, moved with its character and word, then with the
    // whole text, as the glyphs are drawn; the thickness scales with them.
    CGAffineTransform place = CGAffineTransformConcat(
        CGAffineTransformConcat(CGAffineTransformMake(size, 0, 0, size, origin.x, origin.y),
                                [scene transformOfCharacter:character word:word]),
        scene.wholeTransform);
    CGFloat thickness = sqrt(fabs(place.a * place.d - place.b * place.c));
    for (NSData *stroke in glyphStrokes) {
      NSMutableData *posed = [stroke mutableCopy];
      TextStrokePoint *points = posed.mutableBytes;
      for (NSUInteger i = 0; i < posed.length / sizeof(TextStrokePoint); ++i)
        points[i] = (TextStrokePoint){CGPointApplyAffineTransform(points[i].point, place), points[i].radius * thickness};
      [strokes addObject:posed];
    }
  }];
  return strokes;
}

// Draws a segment, already in the region's pixels with y up, into the
// planes: the pixels within half TextStrokeCoverageWidth of it covered, and
// those within half TextStrokeNearestWidth given its number, `earliest` only
// where it has none yet. Stamped by hand, as thousands of separate strokes
// through Core Graphics take far longer than measuring each pixel nearby.
static void TextStampSegment(CGPoint from, CGPoint to, size_t width, size_t height, uint8_t *coverage, uint16_t *earliest,
                             uint16_t *latest, uint16_t number) {
  CGFloat thin = TextStrokeCoverageWidth / 2, near = TextStrokeNearestWidth / 2;
  long left = MAX((long)floor(MIN(from.x, to.x) - near), 0L), right = MIN((long)ceil(MAX(from.x, to.x) + near), (long)width - 1);
  long bottom = MAX((long)floor(MIN(from.y, to.y) - near), 0L), top = MIN((long)ceil(MAX(from.y, to.y) + near), (long)height - 1);
  CGFloat dx = to.x - from.x, dy = to.y - from.y, lengthSquared = dx * dx + dy * dy;
  for (long y = bottom; y <= top; ++y)
    for (long x = left; x <= right; ++x) {
      CGFloat px = x + 0.5 - from.x, py = y + 0.5 - from.y;
      CGFloat t = lengthSquared > 0 ? MIN(MAX((px * dx + py * dy) / lengthSquared, 0.0), 1.0) : 0;
      CGFloat distance = hypot(px - dx * t, py - dy * t);
      if (distance > near) continue;
      // Rows run down from the top, as Core Graphics lays out its bitmaps.
      size_t at = (height - 1 - (size_t)y) * width + (size_t)x;
      if (!earliest[at]) earliest[at] = number;
      latest[at] = number;
      if (distance <= thin) coverage[at] = 255;
    }
}

BOOL TextRasterizeStrokes(TextScene *scene, CGSize frame, CGRect image, CGRect region, const uint8_t *shape, uint8_t *coverage,
                          uint16_t *earliest, uint16_t *latest, simd_float2 *owner, NSData *_Nullable *_Nonnull segments) {
  size_t width = (size_t)CGRectGetWidth(region), height = (size_t)CGRectGetHeight(region);
  *segments = [NSData data];
  if (!width || !height || frame.width <= 0 || frame.height <= 0) return NO;
  memset(coverage, 0, width * height);
  memset(earliest, 0, width * height * sizeof(uint16_t));
  memset(latest, 0, width * height * sizeof(uint16_t));
  for (size_t i = 0; i < width * height; ++i) owner[i] = (simd_float2){-1, 0};
  NSMutableIndexSet *traced = [NSMutableIndexSet indexSet];
  NSArray<NSData *> *strokes = scene ? TextPosedStrokes(scene, traced) : @[];
  NSMutableData *table = [NSMutableData data], *tracedSegments = [NSMutableData data];
  CGFloat total = 0;
  for (NSUInteger index = 0; index < strokes.count; ++index) {
    NSData *stroke = strokes[index];
    uint8_t isTraced = [traced containsIndex:index];
    const TextStrokePoint *points = stroke.bytes;
    for (NSUInteger i = 1;
         i < stroke.length / sizeof(TextStrokePoint) && table.length / sizeof(TextStrokeSegment) < TextStrokeSegmentLimit; ++i) {
      CGPoint from = points[i - 1].point, to = points[i].point;
      CGFloat length = hypot(to.x - from.x, to.y - from.y);
      TextStrokeSegment segment = {{(float)from.x, (float)from.y}, {(float)to.x, (float)to.y}, (float)total, (float)length,
                                   {(float)points[i - 1].radius, (float)points[i].radius}};
      [table appendBytes:&segment length:sizeof segment];
      [tracedSegments appendBytes:&isTraced length:1];
      total += length;
    }
  }
  if (total <= 0) return YES;
  NSUInteger count = table.length / sizeof(TextStrokeSegment);
  TextStrokeSegment *segment = table.mutableBytes;
  for (NSUInteger i = 0; i < count; ++i) {
    segment[i].start /= (float)total;
    segment[i].length /= (float)total;
  }
  *segments = table;
  CGAffineTransform toRegion = TextFrameToRegion(frame, image, region, height);
  // Copying over in drawing order, one plane keeps where strokes cross the
  // segment the pen reaches first and the other the one it reaches last.
  for (NSUInteger i = 0; i < count; ++i) {
    CGPoint from = CGPointApplyAffineTransform(CGPointMake(segment[i].from.x, segment[i].from.y), toRegion);
    CGPoint to = CGPointApplyAffineTransform(CGPointMake(segment[i].to.x, segment[i].to.y), toRegion);
    TextStampSegment(from, to, width, height, coverage, earliest, latest, (uint16_t)(i + 1));
  }
  TextStampOwners(segment, tracedSegments.bytes, count, toRegion, width, height, owner, shape);
  return YES;
}

// The segments as rows of TextStrokeSegmentRow segments, two texels each; the
// rest of the last row lies far off, so no pixel finds it near.
static const NSUInteger TextStrokeSegmentRow = 1024;

static id<MTLTexture> TextSegmentTable(id<MTLDevice> device, NSData *segments) {
  NSUInteger count = segments.length / sizeof(TextStrokeSegment), rows = MAX((count + TextStrokeSegmentRow - 1) / TextStrokeSegmentRow, (NSUInteger)1);
  NSMutableData *table = [NSMutableData dataWithLength:rows * TextStrokeSegmentRow * sizeof(TextStrokeSegment)];
  TextStrokeSegment *row = table.mutableBytes;
  for (NSUInteger i = count; i < rows * TextStrokeSegmentRow; ++i) row[i] = (TextStrokeSegment){{1e9f, 1e9f}, {1e9f, 1e9f}, 2, 0, {0, 0}};
  memcpy(row, segments.bytes, segments.length);
  return TextUploadedTexture(device, table.bytes, TextStrokeSegmentRow * 2, rows, MTLPixelFormatRGBA32Float, 16);
}

BOOL TextMeasureStrokes(TextScene *scene, CGSize frame, CGRect image, CGRect region, const uint8_t *shape, RSMetal *metal,
                        id<MTLCommandBuffer> commands, float reach, id<MTLTexture> *field, id<MTLTexture> *table,
                        id<MTLTexture> *owner) {
  NSUInteger width = (NSUInteger)CGRectGetWidth(region), height = (NSUInteger)CGRectGetHeight(region);
  id<MTLDevice> device = metal.device;
  size_t pixels = width * height;
  NSMutableData *thin = [NSMutableData dataWithLength:pixels];
  NSMutableData *earliest = [NSMutableData dataWithLength:pixels * 2], *latest = [NSMutableData dataWithLength:pixels * 2];
  NSData *segments = nil;
  NSMutableData *owners = [NSMutableData dataWithLength:pixels * sizeof(simd_float2)];
  if (!TextRasterizeStrokes(scene, frame, image, region, shape, thin.mutableBytes, earliest.mutableBytes,
                            latest.mutableBytes, owners.mutableBytes, &segments))
    return NO;
  *owner = TextUploadedTexture(device, owners.bytes, width, height, MTLPixelFormatRG32Float, sizeof(simd_float2));
  NSMutableData *twice = [NSMutableData dataWithLength:pixels * 2], *both = [NSMutableData dataWithLength:pixels * 4];
  const uint8_t *cover = thin.bytes;
  const uint16_t *firstAt = earliest.bytes, *lastAt = latest.bytes;
  uint8_t *coverTwice = twice.mutableBytes;
  uint16_t *numbersAt = both.mutableBytes;
  for (size_t i = 0; i < pixels; ++i) {
    coverTwice[2 * i] = coverTwice[2 * i + 1] = cover[i];
    numbersAt[2 * i] = firstAt[i];
    numbersAt[2 * i + 1] = lastAt[i];
  }
  id<MTLTexture> strokeCoverage = TextUploadedTexture(device, twice.bytes, width, height, MTLPixelFormatRG8Unorm, 2);
  id<MTLTexture> numbers = TextUploadedTexture(device, both.bytes, width, height, MTLPixelFormatRG16Unorm, 4);
  *field = [metal textureWithFormat:MTLPixelFormatRGBA32Float width:width height:height];
  *table = TextSegmentTable(device, segments);
  return strokeCoverage && numbers && *field && *table && *owner &&
         RSEncodeDistanceField(metal, commands, strokeCoverage, numbers, (simd_uint2){0, 1}, reach, *field);
}
