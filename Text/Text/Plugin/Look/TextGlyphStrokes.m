/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#import "TextGlyphStrokes.h"

#import "TextGlyphSkeleton.h"
#import "TextStrokeFont.h"

// How many pixels to the em a glyph is traced at: fine enough for the
// hairlines of a serif face, small enough to trace a glyph in a millisecond
// or two.
static const CGFloat TextTraceEm = 128, TextTraceMargin = 3;

// A glyph drawn for tracing: its mask, how thick it is at each pixel, and
// where its pixels lie in ems.
typedef struct {
  size_t width, height;
  NSMutableData *mask, *radius;
  CGRect bounds;
} TextTraceImage;

static CGPoint TextPixelOfEm(TextTraceImage image, CGPoint em) {
  return CGPointMake(em.x * TextTraceEm - CGRectGetMinX(image.bounds) + TextTraceMargin,
                     (CGFloat)image.height - (em.y * TextTraceEm - CGRectGetMinY(image.bounds) + TextTraceMargin));
}

static CGPoint TextEmOfPixel(TextTraceImage image, CGPoint pixel) {
  return CGPointMake((pixel.x + 0.5 + CGRectGetMinX(image.bounds) - TextTraceMargin) / TextTraceEm,
                     ((CGFloat)image.height - pixel.y - 0.5 + CGRectGetMinY(image.bounds) - TextTraceMargin) / TextTraceEm);
}

// Half the glyph's thickness at a point on a stroke: the distance to its edge
// from the deepest pixel nearby, the middle of the stroke.
static CGFloat TextRadiusAt(TextTraceImage image, CGPoint em) {
  CGPoint pixel = TextPixelOfEm(image, em);
  const float *radius = image.radius.bytes;
  float deepest = 0;
  for (long y = (long)pixel.y - 1; y <= (long)pixel.y + 1; ++y)
    for (long x = (long)pixel.x - 1; x <= (long)pixel.x + 1; ++x)
      if (x >= 0 && y >= 0 && (size_t)x < image.width && (size_t)y < image.height)
        deepest = MAX(deepest, radius[(size_t)y * image.width + (size_t)x]);
  return deepest / TextTraceEm;
}

static BOOL TextTraceImageOf(CTFontRef font, CGGlyph glyph, TextTraceImage *image) {
  CTFontRef sized = CTFontCreateCopyWithAttributes(font, TextTraceEm, NULL, NULL);
  CGPathRef path = CTFontCreatePathForGlyph(sized, glyph, NULL);
  CFRelease(sized);
  if (!path) return NO;
  CGRect bounds = CGRectIntegral(CGPathGetPathBoundingBox(path));
  if (CGRectIsEmpty(bounds) || CGPathIsEmpty(path)) {
    CGPathRelease(path);
    return NO;
  }
  size_t width = (size_t)CGRectGetWidth(bounds) + 2 * (size_t)TextTraceMargin;
  size_t height = (size_t)CGRectGetHeight(bounds) + 2 * (size_t)TextTraceMargin;
  NSMutableData *alpha = [NSMutableData dataWithLength:width * height];
  CGContextRef context = CGBitmapContextCreate(alpha.mutableBytes, width, height, 8, width, NULL, (CGBitmapInfo)kCGImageAlphaOnly);
  CGContextTranslateCTM(context, TextTraceMargin - CGRectGetMinX(bounds), TextTraceMargin - CGRectGetMinY(bounds));
  CGContextAddPath(context, path);
  CGContextFillPath(context);
  CGContextRelease(context);
  CGPathRelease(path);
  *image = (TextTraceImage){width, height, [NSMutableData dataWithLength:width * height],
                            [NSMutableData dataWithLength:width * height * sizeof(float)], bounds};
  const uint8_t *coverage = alpha.bytes;
  uint8_t *mask = image->mask.mutableBytes;
  for (size_t i = 0; i < width * height; ++i) mask[i] = coverage[i] >= 128;
  TextDistanceInside(mask, width, height, image->radius.mutableBytes);
  return YES;
}

// Points along a stroke in ems, with the glyph's thickness at each.
static NSData *TextStrokeWithRadii(TextTraceImage image, NSData *points) {
  const CGPoint *em = points.bytes;
  NSUInteger count = points.length / sizeof(CGPoint);
  NSMutableData *stroke = [NSMutableData dataWithLength:count * sizeof(TextStrokePoint)];
  TextStrokePoint *out = stroke.mutableBytes;
  CGFloat known = 0;
  for (NSUInteger i = 0; i < count; ++i) {
    out[i] = (TextStrokePoint){em[i], TextRadiusAt(image, em[i])};
    known = MAX(known, out[i].radius);
  }
  // A stroke font's line may stray just outside the outline built round it.
  for (NSUInteger i = 0; i < count; ++i)
    if (out[i].radius <= 0) out[i].radius = known;
  // Where strokes join, the middle line runs through the thick of the join,
  // which would make the stroke swallow part of the next; it is kept near
  // the stroke's usual thickness.
  NSMutableArray<NSNumber *> *radii = [NSMutableArray arrayWithCapacity:count];
  for (NSUInteger i = 0; i < count; ++i) [radii addObject:@(out[i].radius)];
  [radii sortUsingSelector:@selector(compare:)];
  CGFloat usual = radii[count / 2].doubleValue * 1.25;
  for (NSUInteger i = 0; i < count; ++i) out[i].radius = MIN(out[i].radius, usual);
  return stroke;
}

// A traced line, in pixels, as a smooth stroke in thousandths of an em:
// the stair steps averaged out, straight runs reduced to their ends, then
// curved like a stroke font's strokes.
static NSData *TextSmoothTraced(TextTraceImage image, NSData *line) {
  const CGPoint *pixels = line.bytes;
  NSUInteger count = line.length / sizeof(CGPoint);
  NSMutableData *units = [NSMutableData dataWithLength:MAX(count, (NSUInteger)2) * sizeof(CGPoint)];
  CGPoint *point = units.mutableBytes;
  for (NSUInteger i = 0; i < count; ++i) {
    CGPoint sum = CGPointZero;
    NSUInteger from = i > 2 ? i - 2 : 0, to = MIN(i + 2, count - 1);
    if (i == 0 || i + 1 == count) from = to = i;
    for (NSUInteger j = from; j <= to; ++j) sum = CGPointMake(sum.x + pixels[j].x, sum.y + pixels[j].y);
    CGPoint em = TextEmOfPixel(image, CGPointMake(sum.x / (to - from + 1), sum.y / (to - from + 1)));
    point[i] = CGPointMake(em.x * 1000, em.y * 1000);
  }
  // A dot is a short stroke where it lies.
  if (count == 1) point[1] = CGPointMake(point[0].x + 1, point[0].y);
  NSData *smooth = TextStrokeSmoothed(units);
  NSMutableData *ems = [smooth mutableCopy];
  CGPoint *em = ems.mutableBytes;
  for (NSUInteger i = 0; i < ems.length / sizeof(CGPoint); ++i) em[i] = CGPointMake(em[i].x / 1000, em[i].y / 1000);
  return ems;
}

static CGFloat TextStrokeSpan(NSData *stroke) {
  const TextStrokePoint *p = stroke.bytes;
  CGFloat length = 0;
  for (NSUInteger i = 1; i < stroke.length / sizeof(TextStrokePoint); ++i)
    length += hypot(p[i].point.x - p[i - 1].point.x, p[i].point.y - p[i - 1].point.y);
  return length;
}

static NSData *TextReversed(NSData *stroke) {
  NSUInteger count = stroke.length / sizeof(TextStrokePoint);
  NSMutableData *reversed = [NSMutableData dataWithLength:stroke.length];
  const TextStrokePoint *from = stroke.bytes;
  TextStrokePoint *to = reversed.mutableBytes;
  for (NSUInteger i = 0; i < count; ++i) to[i] = from[count - 1 - i];
  return reversed;
}

// Which way a hand writes a stroke: a loop from its top, anticlockwise; an
// upright stroke downwards; any other left to right.
static NSData *TextWrittenWay(NSData *stroke) {
  NSUInteger count = stroke.length / sizeof(TextStrokePoint);
  const TextStrokePoint *p = stroke.bytes;
  CGPoint first = p[0].point, last = p[count - 1].point;
  BOOL loop = count > 8 && hypot(last.x - first.x, last.y - first.y) < 2 * p[0].radius + 0.01;
  if (!loop) {
    BOOL upright = fabs(last.y - first.y) > fabs(last.x - first.x);
    return (upright ? last.y > first.y : last.x < first.x) ? TextReversed(stroke) : stroke;
  }
  NSUInteger top = 0;
  CGFloat area = 0;
  for (NSUInteger i = 0; i + 1 < count; ++i) {
    if (p[i].point.y > p[top].point.y) top = i;
    area += p[i].point.x * p[i + 1].point.y - p[i + 1].point.x * p[i].point.y;
  }
  NSMutableData *turned = [NSMutableData dataWithCapacity:stroke.length];
  for (NSUInteger i = 0; i + 1 < count; ++i) [turned appendBytes:&p[(top + i) % (count - 1)] length:sizeof(TextStrokePoint)];
  [turned appendBytes:&p[top] length:sizeof(TextStrokePoint)];
  return area < 0 ? TextReversed(turned) : turned;
}

// The strokes in the order a hand takes them: from the top left, the
// nearest start next, dots once the rest are written.
static NSArray<NSData *> *TextWritingOrder(NSArray<NSData *> *traced) {
  NSMutableArray<NSData *> *strokes = [NSMutableArray array], *dots = [NSMutableArray array];
  CGPoint pen = CGPointMake(INFINITY, -INFINITY);
  for (NSData *stroke in traced) {
    NSData *way = TextWrittenWay(stroke);
    const TextStrokePoint *p = way.bytes;
    pen = CGPointMake(MIN(pen.x, p[0].point.x), MAX(pen.y, p[0].point.y));
    [(TextStrokeSpan(way) < 3 * p[0].radius ? dots : strokes) addObject:way];
  }
  NSMutableArray<NSData *> *ordered = [NSMutableArray array];
  while (strokes.count) {
    NSUInteger nearest = 0;
    CGFloat best = INFINITY;
    for (NSUInteger i = 0; i < strokes.count; ++i) {
      CGPoint start = ((const TextStrokePoint *)strokes[i].bytes)[0].point;
      CGFloat distance = hypot(start.x - pen.x, start.y - pen.y);
      if (distance < best) {
        best = distance;
        nearest = i;
      }
    }
    NSData *next = strokes[nearest];
    [strokes removeObjectAtIndex:nearest];
    [ordered addObject:next];
    pen = ((const TextStrokePoint *)next.bytes)[next.length / sizeof(TextStrokePoint) - 1].point;
  }
  [dots sortUsingComparator:^NSComparisonResult(NSData *a, NSData *b) {
    return [@(((const TextStrokePoint *)a.bytes)[0].point.x) compare:@(((const TextStrokePoint *)b.bytes)[0].point.x)];
  }];
  [ordered addObjectsFromArray:dots];
  return ordered;
}

BOOL TextGlyphHasPenStrokes(CTFontRef font, NSString *characters) {
  NSString *family = CFBridgingRelease(CTFontCopyFamilyName(font));
  return family && [[TextStrokeFont strokeFontForFamily:family] strokesForCharacter:characters].count > 0;
}

static NSArray<NSData *> *TextWorkOutStrokes(CTFontRef font, CGGlyph glyph, NSString *characters) {
  TextTraceImage image;
  if (!TextTraceImageOf(font, glyph, &image)) return @[];
  NSString *family = CFBridgingRelease(CTFontCopyFamilyName(font));
  TextStrokeFont *strokeFont = family ? [TextStrokeFont strokeFontForFamily:family] : nil;
  NSArray<NSData *> *given = [strokeFont strokesForCharacter:characters];
  NSMutableArray<NSData *> *strokes = [NSMutableArray array];
  if (given.count) {
    for (NSData *units in given) {
      NSMutableData *ems = [units mutableCopy];
      CGPoint *em = ems.mutableBytes;
      for (NSUInteger i = 0; i < ems.length / sizeof(CGPoint); ++i)
        em[i] = CGPointMake(em[i].x / strokeFont.unitsPerEm, em[i].y / strokeFont.unitsPerEm);
      [strokes addObject:TextStrokeWithRadii(image, ems)];
    }
    return strokes;
  }
  NSMutableData *thinned = [image.mask mutableCopy];
  TextThin(thinned.mutableBytes, image.width, image.height);
  TextPruneSpurs(thinned.mutableBytes, image.width, image.height, image.radius.bytes);
  for (NSData *line in TextTraceLines(thinned.bytes, image.width, image.height)) {
    NSData *smooth = TextSmoothTraced(image, line);
    if (smooth.length >= 2 * sizeof(CGPoint)) [strokes addObject:TextStrokeWithRadii(image, smooth)];
  }
  if (strokes.count) return TextWritingOrder(strokes);
  CGRect ems = CGRectMake(CGRectGetMinX(image.bounds) / TextTraceEm, CGRectGetMinY(image.bounds) / TextTraceEm,
                          CGRectGetWidth(image.bounds) / TextTraceEm, CGRectGetHeight(image.bounds) / TextTraceEm);
  TextStrokePoint across[2] = {{CGPointMake(CGRectGetMinX(ems), CGRectGetMidY(ems)), CGRectGetHeight(ems) / 2},
                               {CGPointMake(CGRectGetMaxX(ems), CGRectGetMidY(ems)), CGRectGetHeight(ems) / 2}};
  return @[ [NSData dataWithBytes:across length:sizeof across] ];
}

NSArray<NSData *> *TextGlyphStrokes(CTFontRef font, CGGlyph glyph, NSString *characters) {
  static NSCache<NSString *, NSArray<NSData *> *> *cache;
  static dispatch_once_t once;
  dispatch_once(&once, ^{
    cache = [[NSCache alloc] init];
  });
  NSString *name = CFBridgingRelease(CTFontCopyPostScriptName(font));
  NSString *key = [NSString stringWithFormat:@"%@\n%u\n%@", name, glyph, characters];
  NSArray<NSData *> *strokes = [cache objectForKey:key];
  if (!strokes) {
    strokes = TextWorkOutStrokes(font, glyph, characters);
    [cache setObject:strokes forKey:key];
  }
  return strokes;
}
