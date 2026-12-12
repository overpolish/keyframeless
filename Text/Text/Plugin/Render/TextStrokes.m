/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#import "TextStrokes.h"

#import <CoreText/CoreText.h>

#import "TextRaster.h"
#import "TextStrokeFont.h"

// How wide the strokes are drawn, in the host's pixels: thin, as the layers
// measure their own pen width from the segments themselves. The segment
// numbers are drawn a little wider, without antialiasing, so every pixel the
// distance field may take as a stroke has one.
static const CGFloat TextStrokeCoverageWidth = 1.5, TextStrokeNearestWidth = 2.5;

// Every stroke of the text in frame space, in the order a pen draws them.
static NSArray<NSData *> *TextPosedStrokes(TextScene *scene) {
  NSMutableArray<NSData *> *strokes = [NSMutableArray array];
  [scene.layout enumerateGlyphsUsingBlock:^(NSUInteger word, NSString *characters, CTFontRef font, CGPoint origin) {
    NSString *family = CFBridgingRelease(CTFontCopyFamilyName(font));
    TextStrokeFont *strokeFont = family ? [TextStrokeFont strokeFontForFamily:family] : nil;
    NSArray<NSData *> *glyph = [strokeFont strokesForCharacter:characters];
    if (!glyph.count) return;
    CGFloat scale = CTFontGetSize(font) / strokeFont.unitsPerEm;
    // Placed at the glyph, moved with its word, then with the whole text, as
    // the glyphs are drawn.
    CGAffineTransform place = CGAffineTransformConcat(
        CGAffineTransformConcat(CGAffineTransformMake(scale, 0, 0, scale, origin.x, origin.y), [scene transformOfWord:word]),
        scene.wholeTransform);
    for (NSData *stroke in glyph) {
      NSMutableData *posed = [stroke mutableCopy];
      CGPoint *points = posed.mutableBytes;
      for (NSUInteger i = 0; i < posed.length / sizeof(CGPoint); ++i) points[i] = CGPointApplyAffineTransform(points[i], place);
      [strokes addObject:posed];
    }
  }];
  return strokes;
}

BOOL TextRasterizeStrokes(TextScene *scene, CGSize frame, CGRect image, CGRect region, uint8_t *coverage,
                          uint16_t *earliest, uint16_t *latest, NSData *_Nullable *_Nonnull segments) {
  size_t width = (size_t)CGRectGetWidth(region), height = (size_t)CGRectGetHeight(region);
  *segments = [NSData data];
  if (!width || !height || frame.width <= 0 || frame.height <= 0) return NO;
  memset(coverage, 0, width * height);
  memset(earliest, 0, width * height * sizeof(uint16_t));
  memset(latest, 0, width * height * sizeof(uint16_t));
  NSArray<NSData *> *strokes = scene ? TextPosedStrokes(scene) : @[];
  NSMutableData *table = [NSMutableData data];
  CGFloat total = 0;
  for (NSData *stroke in strokes) {
    const CGPoint *points = stroke.bytes;
    for (NSUInteger i = 1; i < stroke.length / sizeof(CGPoint) && table.length / sizeof(TextStrokeSegment) < TextStrokeSegmentLimit;
         ++i) {
      CGFloat length = hypot(points[i].x - points[i - 1].x, points[i].y - points[i - 1].y);
      TextStrokeSegment segment = {
          {(float)points[i - 1].x, (float)points[i - 1].y}, {(float)points[i].x, (float)points[i].y}, (float)total, (float)length, {0, 0}};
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
  CGFloat pixel = CGRectGetWidth(image) / frame.width;

  CGContextRef thin = CGBitmapContextCreate(coverage, width, height, 8, width, NULL, (CGBitmapInfo)kCGImageAlphaOnly);
  CGColorSpaceRef gray = CGColorSpaceCreateDeviceGray();
  CGContextRef first = CGBitmapContextCreate(earliest, width, height, 16, width * 2, gray,
                                             (CGBitmapInfo)kCGImageAlphaNone | kCGBitmapByteOrder16Little);
  CGContextRef last = CGBitmapContextCreate(latest, width, height, 16, width * 2, gray,
                                            (CGBitmapInfo)kCGImageAlphaNone | kCGBitmapByteOrder16Little);
  CGColorSpaceRelease(gray);
  if (!thin || !first || !last) {
    if (thin) CGContextRelease(thin);
    if (first) CGContextRelease(first);
    if (last) CGContextRelease(last);
    return NO;
  }
  CGContextConcatCTM(thin, toRegion);
  CGContextSetLineCap(thin, kCGLineCapRound);
  CGContextSetLineJoin(thin, kCGLineJoinRound);
  CGContextSetLineWidth(thin, TextStrokeCoverageWidth / pixel);
  CGContextSetGrayStrokeColor(thin, 1, 1);
  CGContextRef planes[] = {first, last};
  for (int plane = 0; plane < 2; ++plane) {
    CGContextRef numbers = planes[plane];
    CGContextConcatCTM(numbers, toRegion);
    CGContextSetShouldAntialias(numbers, NO);
    CGContextSetBlendMode(numbers, kCGBlendModeCopy);
    CGContextSetLineCap(numbers, kCGLineCapRound);
    CGContextSetLineWidth(numbers, TextStrokeNearestWidth / pixel);
  }
  for (NSUInteger i = 0; i < count; ++i) {
    CGContextMoveToPoint(thin, segment[i].from.x, segment[i].from.y);
    CGContextAddLineToPoint(thin, segment[i].to.x, segment[i].to.y);
  }
  CGContextStrokePath(thin);
  // Copying over, one plane keeps where strokes cross the segment the pen
  // reaches first and the other the one it reaches last.
  for (NSUInteger i = 0; i < count; ++i) {
    NSUInteger back = count - 1 - i;
    CGContextSetGrayStrokeColor(first, (CGFloat)(back + 1) / 65535, 1);
    CGContextStrokeLineSegments(first, (CGPoint[]){{segment[back].from.x, segment[back].from.y}, {segment[back].to.x, segment[back].to.y}}, 2);
    CGContextSetGrayStrokeColor(last, (CGFloat)(i + 1) / 65535, 1);
    CGContextStrokeLineSegments(last, (CGPoint[]){{segment[i].from.x, segment[i].from.y}, {segment[i].to.x, segment[i].to.y}}, 2);
  }
  CGContextRelease(thin);
  CGContextRelease(first);
  CGContextRelease(last);
  return YES;
}
