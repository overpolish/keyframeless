/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#import "ICKeyframeButton.h"

#import "InspectorTokens.h"

// Half the diamond's width, about the 10 points the host's measures.
static const CGFloat ICKeyframeDiamondRadius = 5;

@implementation ICKeyframeButton

- (instancetype)initWithFrame:(NSRect)frame {
  if (!(self = [super initWithFrame:frame])) return nil;
  self.bordered = NO;
  self.title = @"";
  [self setButtonType:NSButtonTypeMomentaryChange];
  self.toolTip = @"Add or remove a keyframe";
  return self;
}

- (void)setKeyed:(BOOL)keyed {
  if (_keyed == keyed) return;
  _keyed = keyed;
  self.needsDisplay = YES;
}

- (void)drawRect:(NSRect)__unused dirtyRect {
  NSPoint centre = NSMakePoint(NSMidX(self.bounds), NSMidY(self.bounds));
  CGFloat r = ICKeyframeDiamondRadius;
  NSBezierPath *diamond = [NSBezierPath bezierPath];
  [diamond moveToPoint:NSMakePoint(centre.x, centre.y + r)];
  [diamond lineToPoint:NSMakePoint(centre.x + r, centre.y)];
  [diamond lineToPoint:NSMakePoint(centre.x, centre.y - r)];
  [diamond lineToPoint:NSMakePoint(centre.x - r, centre.y)];
  [diamond closePath];
  NSColor *colour = self.enabled ? ICInspectorTokens.decorationColor : ICInspectorTokens.disabledTextColor;
  [colour set];
  if (self.keyed) [diamond fill];
  diamond.lineWidth = 1;
  [diamond stroke];
}

@end
