/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#import "TextStrokes.h"

#import <CoreText/CoreText.h>

#import "TextRaster.h"
#import "TextStrokeFont.h"

// How wide the strokes are drawn, in the host's pixels: thin, as a distance
// field measured from them gives each layer its own pen width.
static const CGFloat TextStrokeCoverageWidth = 1.5, TextStrokeProgressWidth = 2.5;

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

static CGFloat TextStrokeLength(NSData *stroke) {
  const CGPoint *points = stroke.bytes;
  CGFloat length = 0;
  for (NSUInteger i = 1; i < stroke.length / sizeof(CGPoint); ++i)
    length += hypot(points[i].x - points[i - 1].x, points[i].y - points[i - 1].y);
  return length;
}

BOOL TextRasterizeStrokes(TextScene *scene, CGSize frame, CGRect image, CGRect region, uint8_t *coverage,
                          uint16_t *progress, uint16_t *direction) {
  size_t width = (size_t)CGRectGetWidth(region), height = (size_t)CGRectGetHeight(region);
  if (!width || !height || frame.width <= 0 || frame.height <= 0) return NO;
  memset(coverage, 0, width * height);
  memset(progress, 0, width * height * sizeof(uint16_t));
  memset(direction, 0, width * height * sizeof(uint16_t));
  NSArray<NSData *> *strokes = scene ? TextPosedStrokes(scene) : @[];
  CGFloat total = 0;
  for (NSData *stroke in strokes) total += TextStrokeLength(stroke);
  if (total <= 0) return YES;
  CGAffineTransform toRegion = TextFrameToRegion(frame, image, region, height);
  CGFloat pixel = CGRectGetWidth(image) / frame.width;

  CGContextRef thin = CGBitmapContextCreate(coverage, width, height, 8, width, NULL, (CGBitmapInfo)kCGImageAlphaOnly);
  CGColorSpaceRef gray = CGColorSpaceCreateDeviceGray();
  CGContextRef along = CGBitmapContextCreate(progress, width, height, 16, width * 2, gray,
                                             (CGBitmapInfo)kCGImageAlphaNone | kCGBitmapByteOrder16Little);
  CGContextRef heading = CGBitmapContextCreate(direction, width, height, 16, width * 2, gray,
                                               (CGBitmapInfo)kCGImageAlphaNone | kCGBitmapByteOrder16Little);
  CGColorSpaceRelease(gray);
  if (!thin || !along || !heading) {
    if (thin) CGContextRelease(thin);
    if (along) CGContextRelease(along);
    if (heading) CGContextRelease(heading);
    return NO;
  }
  CGContextConcatCTM(thin, toRegion);
  CGContextSetLineCap(thin, kCGLineCapRound);
  CGContextSetLineJoin(thin, kCGLineJoinRound);
  CGContextSetLineWidth(thin, TextStrokeCoverageWidth / pixel);
  CGContextSetGrayStrokeColor(thin, 1, 1);
  CGContextConcatCTM(along, toRegion);
  CGContextSetShouldAntialias(along, NO);
  CGContextSetBlendMode(along, kCGBlendModeCopy);
  CGContextSetLineCap(along, kCGLineCapRound);
  CGContextSetLineWidth(along, TextStrokeProgressWidth / pixel);
  CGContextConcatCTM(heading, toRegion);
  CGContextSetShouldAntialias(heading, NO);
  CGContextSetBlendMode(heading, kCGBlendModeCopy);
  CGContextSetLineCap(heading, kCGLineCapRound);
  CGContextSetLineWidth(heading, TextStrokeProgressWidth / pixel);

  // Where each segment starts along the whole, so segments can be drawn last
  // first: copying over, the first to reach a pixel is the one kept.
  NSMutableArray<NSNumber *> *starts = [NSMutableArray array];
  CGFloat travelled = 0;
  for (NSData *stroke in strokes) {
    const CGPoint *points = stroke.bytes;
    NSUInteger count = stroke.length / sizeof(CGPoint);
    CGContextAddLines(thin, points, count);
    for (NSUInteger i = 1; i < count; ++i) {
      [starts addObject:@(travelled)];
      travelled += hypot(points[i].x - points[i - 1].x, points[i].y - points[i - 1].y);
    }
  }
  CGContextStrokePath(thin);
  NSUInteger segment = starts.count;
  for (NSData *stroke in strokes.reverseObjectEnumerator) {
    const CGPoint *points = stroke.bytes;
    for (NSUInteger i = stroke.length / sizeof(CGPoint) - 1; i >= 1; --i) {
      CGFloat value = starts[--segment].doubleValue / total;
      CGContextSetGrayStrokeColor(along, MAX(value, 1.0 / 65535), 1);
      CGContextStrokeLineSegments(along, (CGPoint[]){points[i - 1], points[i]}, 2);
      // Which way the segment runs, in frame space, a half turn being the
      // same line.
      CGFloat angle = atan2(points[i].y - points[i - 1].y, points[i].x - points[i - 1].x);
      CGContextSetGrayStrokeColor(heading, fmod(angle + 2 * M_PI, M_PI) / M_PI, 1);
      CGContextStrokeLineSegments(heading, (CGPoint[]){points[i - 1], points[i]}, 2);
    }
  }
  CGContextRelease(thin);
  CGContextRelease(along);
  CGContextRelease(heading);
  return YES;
}
