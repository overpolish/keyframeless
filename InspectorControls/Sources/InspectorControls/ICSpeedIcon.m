/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#import "ICSpeedIcon.h"

// Measured from Final Cut Pro's Speed menu at eight times, in a 20-point
// square with y running down: a line under a point wide, and a dot 3 points
// across at the keyframe.
static const CGFloat ICIconSize = 20, ICIconLine = 0.8, ICIconDot = 1.5;

static NSPoint ICAt(CGFloat x, CGFloat y) {
  return NSMakePoint(x, ICIconSize - y);
}

static void ICDot(CGFloat x, CGFloat y) {
  NSPoint centre = ICAt(x, y);
  [[NSBezierPath bezierPathWithOvalInRect:NSMakeRect(centre.x - ICIconDot, centre.y - ICIconDot, 2 * ICIconDot, 2 * ICIconDot)] fill];
}

// A line through `value` sampled across x from `from` to `to`, its value 0 at
// y `low` and 1 at y `high`.
static void ICPlot(NSBezierPath *line, CGFloat from, CGFloat to, CGFloat low, CGFloat high, double (^value)(double t)) {
  enum { steps = 48 };
  for (NSUInteger i = 0; i <= steps; ++i) {
    double t = (double)i / steps;
    NSPoint point = ICAt(from + (to - from) * t, low + (high - low) * value(t));
    if (i) [line lineToPoint:point];
    else [line moveToPoint:point];
  }
}

static void ICDrawSpeed(ICSpeedIcon icon) {
  NSBezierPath *line = [NSBezierPath bezierPath];
  line.lineWidth = ICIconLine;
  line.lineCapStyle = NSLineCapStyleRound;
  switch (icon) {
  case ICSpeedIconLinear:
    [line moveToPoint:ICAt(1, 19.5)];
    [line lineToPoint:ICAt(10, 2.5)];
    [line lineToPoint:ICAt(19, 19.5)];
    [line stroke];
    ICDot(10, 2.5);
    return;
  case ICSpeedIconEaseIn:
    [line moveToPoint:ICAt(1, 19.5)];
    [line curveToPoint:ICAt(18, 2.4) controlPoint1:ICAt(5, 10) controlPoint2:ICAt(11, 2.4)];
    [line stroke];
    ICDot(18, 2.4);
    return;
  case ICSpeedIconEaseOut:
    [line moveToPoint:ICAt(2, 17.4)];
    [line curveToPoint:ICAt(19, 0.6) controlPoint1:ICAt(11, 17.4) controlPoint2:ICAt(15.5, 9)];
    [line stroke];
    ICDot(2, 17.4);
    return;
  case ICSpeedIconEaseBoth:
    [line moveToPoint:ICAt(1.5, 13.5)];
    [line curveToPoint:ICAt(10, 6.4) controlPoint1:ICAt(3, 8.4) controlPoint2:ICAt(6, 6.4)];
    [line curveToPoint:ICAt(18.5, 13.5) controlPoint1:ICAt(14, 6.4) controlPoint2:ICAt(17, 8.4)];
    [line stroke];
    ICDot(10, 6.4);
    return;
  case ICSpeedIconHold:
    [line moveToPoint:ICAt(2, 9.9)];
    [line lineToPoint:ICAt(19, 9.9)];
    [line stroke];
    ICDot(2, 9.9);
    return;
  case ICSpeedIconSlowStart:
    [line moveToPoint:ICAt(1, 17.4)];
    [line curveToPoint:ICAt(18, 2.4) controlPoint1:ICAt(9, 17.4) controlPoint2:ICAt(14, 11)];
    [line stroke];
    ICDot(18, 2.4);
    return;
  case ICSpeedIconQuick:
  case ICSpeedIconMedium:
  case ICSpeedIconSlow: {
    CGFloat start = icon == ICSpeedIconQuick ? 12 : icon == ICSpeedIconMedium ? 8 : 3;
    [line moveToPoint:ICAt(1, 17.4)];
    [line lineToPoint:ICAt(start, 17.4)];
    [line curveToPoint:ICAt(18, 2.4) controlPoint1:ICAt(start + (18 - start) * 0.5, 17.4) controlPoint2:ICAt(start + (18 - start) * 0.5, 2.4)];
    [line stroke];
    ICDot(18, 2.4);
    return;
  }
  case ICSpeedIconCut:
    [line moveToPoint:ICAt(1, 17.4)];
    [line lineToPoint:ICAt(18, 17.4)];
    [line lineToPoint:ICAt(18, 2.4)];
    [line stroke];
    ICDot(18, 2.4);
    return;
  case ICSpeedIconSpring:
    ICPlot(line, 1, 18, 18.5, 6, ^double(double t) {
      return 1 - exp(-4.5 * t) * cos(3 * M_PI * t) * (1 - t * t);
    });
    [line stroke];
    ICDot(18, 6);
    return;
  case ICSpeedIconBounce:
    ICPlot(line, 1, 18, 18.5, 3.5, ^double(double t) {
      // Falls to the value, then two rebounds, each a third as high.
      if (t < 0.5) return pow(t / 0.5, 2);
      double u = t < 0.8 ? (t - 0.5) / 0.3 : (t - 0.8) / 0.2, height = t < 0.8 ? 0.3 : 0.1;
      return 1 - height * 4 * u * (1 - u);
    });
    [line stroke];
    ICDot(18, 3.5);
    return;
  case ICSpeedIconWave:
    ICPlot(line, 2, 19, 9.9, 5.9, ^double(double t) {
      return sin(4 * M_PI * t) * sin(M_PI * t);
    });
    [line stroke];
    ICDot(2, 9.9);
    return;
  case ICSpeedIconWiggle:
    [line moveToPoint:ICAt(2, 9.9)];
    for (NSInteger i = 1; i <= 8; ++i) [line lineToPoint:ICAt(2 + 17 * i / 8.0, i == 8 ? 9.9 : i % 2 ? 6.9 : 12.9)];
    [line stroke];
    ICDot(2, 9.9);
    return;
  case ICSpeedIconHandheld:
    ICPlot(line, 2, 19, 9.9, 5.9, ^double(double t) {
      return (0.6 * sin(5 * M_PI * t + 0.4) + 0.4 * sin(11 * M_PI * t + 1.3)) * sin(M_PI * t);
    });
    [line stroke];
    ICDot(2, 9.9);
    return;
  }
}

// Drawn into bitmaps, at one and two pixels a point, so the image survives
// being copied to the process that shows the menu, and tinted there, as a
// copied template image is not.
NSAttributedString *ICMenuIconTitle(NSImage *icon, NSString *title) {
  NSImage *image = [[NSImage alloc] initWithSize:NSMakeSize(ICIconSize, ICIconSize)];
  NSRect box = NSMakeRect(0, 0, ICIconSize, ICIconSize);
  NSRect fitted = NSInsetRect(box, (ICIconSize - MIN(icon.size.width, ICIconSize)) / 2, (ICIconSize - MIN(icon.size.height, ICIconSize)) / 2);
  for (NSInteger scale = 1; scale <= 2; ++scale) {
    NSBitmapImageRep *rep = [[NSBitmapImageRep alloc] initWithBitmapDataPlanes:NULL
                                                                    pixelsWide:(NSInteger)ICIconSize * scale
                                                                    pixelsHigh:(NSInteger)ICIconSize * scale
                                                                 bitsPerSample:8
                                                               samplesPerPixel:4
                                                                      hasAlpha:YES
                                                                      isPlanar:NO
                                                                colorSpaceName:NSDeviceRGBColorSpace
                                                                   bytesPerRow:0
                                                                  bitsPerPixel:0];
    rep.size = box.size;
    [NSGraphicsContext saveGraphicsState];
    NSGraphicsContext.currentContext = [NSGraphicsContext graphicsContextWithBitmapImageRep:rep];
    [icon drawInRect:fitted];
    [[NSAppearance appearanceNamed:NSAppearanceNameDarkAqua] performAsCurrentDrawingAppearance:^{
      [NSColor.labelColor set];
    }];
    NSRectFillUsingOperation(box, NSCompositingOperationSourceAtop);
    [NSGraphicsContext restoreGraphicsState];
    [image addRepresentation:rep];
  }
  NSTextAttachment *attachment = [[NSTextAttachment alloc] init];
  attachment.image = image;
  // Centred on the menu font's capitals, as Final Cut Pro centres its icons.
  attachment.bounds = NSMakeRect(0, -5, ICIconSize, ICIconSize);
  NSMutableAttributedString *text = [[NSAttributedString attributedStringWithAttachment:attachment] mutableCopy];
  [text appendAttributedString:[[NSAttributedString alloc] initWithString:[@"\u2002" stringByAppendingString:title]
                                                               attributes:@{NSFontAttributeName : [NSFont menuFontOfSize:0]}]];
  return text;
}

NSImage *ICSpeedIconImage(ICSpeedIcon icon) {
  NSImage *image = [NSImage imageWithSize:NSMakeSize(ICIconSize, ICIconSize)
                                  flipped:NO
                           drawingHandler:^BOOL(NSRect __unused rect) {
                             [NSColor.blackColor set];
                             ICDrawSpeed(icon);
                             return YES;
                           }];
  image.template = YES;
  return image;
}
