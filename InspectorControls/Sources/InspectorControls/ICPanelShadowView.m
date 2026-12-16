/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#import "ICPanelShadowView.h"

#import <QuartzCore/QuartzCore.h>

@implementation ICPanelShadowView

- (instancetype)initWithFrame:(NSRect)frame {
  if (!(self = [super initWithFrame:frame])) return nil;
  self.wantsLayer = YES;
  self.clipsToBounds = NO;
  // Set through the view, which AppKit keeps its layer in step with; a shadow
  // set on the layer alone is reset. The layer's path gives it the panel's
  // shape without anything drawn to cast it.
  NSShadow *shadow = [[NSShadow alloc] init];
  shadow.shadowColor = [NSColor colorWithWhite:0 alpha:0.5];
  shadow.shadowBlurRadius = 8;
  shadow.shadowOffset = NSMakeSize(0, -4);
  self.shadow = shadow;
  CAShapeLayer *cutout = [CAShapeLayer layer];
  cutout.fillRule = kCAFillRuleEvenOdd;
  self.layer.mask = cutout;
  return self;
}

- (void)shadePanel:(NSRect)panel cornerRadius:(CGFloat)radius {
  CGPathRef shape = CGPathCreateWithRoundedRect(panel, radius, radius, NULL);
  self.layer.shadowPath = shape;
  CGMutablePathRef cut = CGPathCreateMutable();
  CGPathAddRect(cut, NULL, self.bounds);
  CGPathAddPath(cut, NULL, shape);
  CAShapeLayer *cutout = (CAShapeLayer *)self.layer.mask;
  cutout.frame = self.bounds;
  cutout.path = cut;
  CGPathRelease(cut);
  CGPathRelease(shape);
}

@end
