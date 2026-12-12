/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#import "TextStrokes.h"

#import <CoreText/CoreText.h>

#import "TextGlyphStrokes.h"
#import "TextRaster.h"

// How wide the strokes are drawn, in the host's pixels: thin, as the layers
// measure their own pen width from the segments themselves. The segment
// numbers are drawn a little wider, without antialiasing, so every pixel the
// distance field may take as a stroke has one.
static const CGFloat TextStrokeCoverageWidth = 1.5, TextStrokeNearestWidth = 2.5;

// Every stroke of the text in frame space, in the order a pen draws them,
// each a run of TextStrokePoints.
static NSArray<NSData *> *TextPosedStrokes(TextScene *scene) {
  NSMutableArray<NSData *> *strokes = [NSMutableArray array];
  [scene.layout enumerateGlyphsUsingBlock:^(NSUInteger word, NSString *characters, CTFontRef font, CGGlyph glyph, CGPoint origin) {
    NSArray<NSData *> *glyphStrokes = TextGlyphStrokes(font, glyph, characters);
    if (!glyphStrokes.count) return;
    CGFloat size = CTFontGetSize(font);
    // Placed at the glyph, moved with its word, then with the whole text, as
    // the glyphs are drawn; the thickness scales with them.
    CGAffineTransform place = CGAffineTransformConcat(
        CGAffineTransformConcat(CGAffineTransformMake(size, 0, 0, size, origin.x, origin.y), [scene transformOfWord:word]),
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

// Stamps where a run of the strokes, from `from` to `to` in the region's
// pixels, covers with its thickness, `radius` at either end in those pixels:
// each pixel it covers that no earlier run has takes where along the strokes
// its nearest point lies and how much that changes a frame pixel on.
static void TextStampOwner(CGPoint from, CGPoint to, CGPoint radius, CGPoint along, CGFloat rate, size_t width, size_t height,
                           simd_float2 *owner) {
  CGFloat reach = MAX(radius.x, radius.y);
  long left = MAX((long)floor(MIN(from.x, to.x) - reach), 0L), right = MIN((long)ceil(MAX(from.x, to.x) + reach), (long)width - 1);
  long bottom = MAX((long)floor(MIN(from.y, to.y) - reach), 0L), top = MIN((long)ceil(MAX(from.y, to.y) + reach), (long)height - 1);
  CGFloat dx = to.x - from.x, dy = to.y - from.y, lengthSquared = dx * dx + dy * dy;
  for (long y = bottom; y <= top; ++y)
    for (long x = left; x <= right; ++x) {
      size_t at = (height - 1 - (size_t)y) * width + (size_t)x;
      if (owner[at].x >= 0) continue;
      CGFloat px = x + 0.5 - from.x, py = y + 0.5 - from.y;
      CGFloat t = lengthSquared > 0 ? MIN(MAX((px * dx + py * dy) / lengthSquared, 0.0), 1.0) : 0;
      if (hypot(px - dx * t, py - dy * t) <= radius.x + (radius.y - radius.x) * t)
        owner[at] = (simd_float2){(float)(along.x + along.y * t), (float)rate};
    }
}

// The owner plane: the segments stamped in the order the pen draws them, run
// together into pieces about half a stroke's thickness long, so each pixel
// is stamped a few times rather than once for every short segment nearby.
static void TextStampOwners(const TextStrokeSegment *segment, NSUInteger count, CGAffineTransform toRegion, size_t width,
                            size_t height, simd_float2 *owner) {
  CGFloat scale = sqrt(fabs(toRegion.a * toRegion.d - toRegion.b * toRegion.c));
  for (NSUInteger first = 0; first < count;) {
    NSUInteger last = first;
    CGFloat length = hypot(segment[first].to.x - segment[first].from.x, segment[first].to.y - segment[first].from.y);
    CGFloat piece = MAX(2 / scale, 0.5 * MIN(segment[first].radius.x, segment[first].radius.y));
    while (last + 1 < count && length < piece && simd_equal(segment[last + 1].from, segment[last].to)) {
      ++last;
      length += hypot(segment[last].to.x - segment[last].from.x, segment[last].to.y - segment[last].from.y);
    }
    CGPoint from = CGPointApplyAffineTransform(CGPointMake(segment[first].from.x, segment[first].from.y), toRegion);
    CGPoint to = CGPointApplyAffineTransform(CGPointMake(segment[last].to.x, segment[last].to.y), toRegion);
    CGFloat progress = segment[last].start + segment[last].length - segment[first].start;
    CGFloat straight = hypot(segment[last].to.x - segment[first].from.x, segment[last].to.y - segment[first].from.y);
    TextStampOwner(from, to, CGPointMake(segment[first].radius.x * scale, segment[last].radius.y * scale),
                   CGPointMake(segment[first].start, progress), straight > 0 ? progress / straight : 0, width, height, owner);
    first = last + 1;
  }
}

BOOL TextRasterizeStrokes(TextScene *scene, CGSize frame, CGRect image, CGRect region, uint8_t *coverage,
                          uint16_t *earliest, uint16_t *latest, simd_float2 *owner, NSData *_Nullable *_Nonnull segments) {
  size_t width = (size_t)CGRectGetWidth(region), height = (size_t)CGRectGetHeight(region);
  *segments = [NSData data];
  if (!width || !height || frame.width <= 0 || frame.height <= 0) return NO;
  memset(coverage, 0, width * height);
  memset(earliest, 0, width * height * sizeof(uint16_t));
  memset(latest, 0, width * height * sizeof(uint16_t));
  for (size_t i = 0; i < width * height; ++i) owner[i] = (simd_float2){-1, 0};
  NSArray<NSData *> *strokes = scene ? TextPosedStrokes(scene) : @[];
  NSMutableData *table = [NSMutableData data];
  CGFloat total = 0;
  for (NSData *stroke in strokes) {
    const TextStrokePoint *points = stroke.bytes;
    for (NSUInteger i = 1;
         i < stroke.length / sizeof(TextStrokePoint) && table.length / sizeof(TextStrokeSegment) < TextStrokeSegmentLimit; ++i) {
      CGPoint from = points[i - 1].point, to = points[i].point;
      CGFloat length = hypot(to.x - from.x, to.y - from.y);
      TextStrokeSegment segment = {{(float)from.x, (float)from.y}, {(float)to.x, (float)to.y}, (float)total, (float)length,
                                   {(float)points[i - 1].radius, (float)points[i].radius}};
      [table appendBytes:&segment length:sizeof segment];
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
  TextStampOwners(segment, count, toRegion, width, height, owner);
  return YES;
}

void TextFillOwners(simd_float2 *owner, const uint8_t *shape, size_t width, size_t height) {
  NSMutableData *queueData = [NSMutableData dataWithLength:width * height * sizeof(uint32_t)];
  uint32_t *queue = queueData.mutableBytes;
  size_t head = 0, tail = 0;
  for (size_t i = 0; i < width * height; ++i)
    if (owner[i].x >= 0) queue[tail++] = (uint32_t)i;
  while (head < tail) {
    size_t at = queue[head++], x = at % width, y = at / width;
    for (long dy = -1; dy <= 1; ++dy)
      for (long dx = -1; dx <= 1; ++dx) {
        long nx = (long)x + dx, ny = (long)y + dy;
        if ((!dx && !dy) || nx < 0 || ny < 0 || (size_t)nx >= width || (size_t)ny >= height) continue;
        size_t next = (size_t)ny * width + (size_t)nx;
        if (owner[next].x >= 0 || !shape[4 * next]) continue;
        owner[next] = owner[at];
        queue[tail++] = (uint32_t)next;
      }
  }
}
