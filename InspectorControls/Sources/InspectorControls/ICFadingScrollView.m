/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#import "ICFadingScrollView.h"

#import <QuartzCore/QuartzCore.h>

ICEdgeFades ICEdgeFadesAt(CGFloat position, CGFloat maximum, CGFloat length) {
  if (maximum <= 0 || length <= 0) return (ICEdgeFades){0, 0};
  CGFloat offset = MAX(0, MIN(maximum, position));
  return (ICEdgeFades){MIN(length, offset), MIN(length, maximum - offset)};
}

@implementation ICFadingScrollView {
  CAGradientLayer *_mask;
}

- (instancetype)initWithFrame:(NSRect)frame {
  if (!(self = [super initWithFrame:frame])) return nil;
  self.hasVerticalScroller = YES;
  self.hasHorizontalScroller = NO;
  self.autohidesScrollers = YES;
  self.scrollerStyle = NSScrollerStyleOverlay;
  self.drawsBackground = NO;
  self.contentView.wantsLayer = YES;
  return self;
}

- (void)setHorizontal:(BOOL)horizontal {
  _horizontal = horizontal;
  self.hasVerticalScroller = !horizontal;
  self.hasHorizontalScroller = NO;
  self.verticalScrollElasticity = horizontal ? NSScrollElasticityNone : NSScrollElasticityAutomatic;
  [self updateMask];
}

- (ICEdgeFades)edgeFades {
  NSClipView *clip = self.contentView;
  if (self.horizontal) {
    CGFloat maximum = NSWidth(self.documentView.frame) - NSWidth(clip.bounds);
    return ICEdgeFadesAt(NSMinX(clip.bounds), maximum, ICScrollFadeLength);
  }
  CGFloat visible = NSHeight(clip.bounds), content = NSHeight(self.documentView.frame);
  CGFloat maximum = content - visible;
  // A flipped document scrolls down from 0; an unflipped one from the top of
  // its frame, so measure from the top either way.
  CGFloat fromTop = self.documentView.isFlipped ? NSMinY(clip.bounds) : maximum - NSMinY(clip.bounds);
  return ICEdgeFadesAt(fromTop, maximum, ICScrollFadeLength);
}

// Called whenever the clip view scrolls or the document changes size.
- (void)reflectScrolledClipView:(NSClipView *)clipView {
  [super reflectScrolledClipView:clipView];
  [self updateMask];
}

- (void)setFrameSize:(NSSize)size {
  [super setFrameSize:size];
  [self updateMask];
}

- (void)updateMask {
  NSClipView *clip = self.contentView;
  CALayer *layer = clip.layer;
  if (!layer) return;
  ICEdgeFades fades = self.edgeFades;
  CGFloat height = self.horizontal ? NSWidth(clip.bounds) : NSHeight(clip.bounds);
  if ((fades.start <= 0 && fades.end <= 0) || height <= 0) {
    layer.mask = nil;
    return;
  }
  if (!_mask) {
    _mask = [CAGradientLayer layer];
    _mask.colors = @[ (id)NSColor.clearColor.CGColor, (id)NSColor.blackColor.CGColor, (id)NSColor.blackColor.CGColor,
                      (id)NSColor.clearColor.CGColor ];
  }
  [CATransaction begin];
  [CATransaction setDisableActions:YES];
  // A clip view's layer moves its bounds origin as it scrolls, so the mask
  // follows the layer's bounds rather than sitting at its zero.
  _mask.frame = layer.bounds;
  // The gradient runs top to bottom in the clip view's own orientation, or
  // left to right.
  BOOL topFirst = layer.geometryFlipped || clip.isFlipped;
  _mask.startPoint = self.horizontal ? CGPointMake(0, 0.5) : CGPointMake(0.5, topFirst ? 0 : 1);
  _mask.endPoint = self.horizontal ? CGPointMake(1, 0.5) : CGPointMake(0.5, topFirst ? 1 : 0);
  _mask.locations = @[ @0, @(fades.start / height), @(1 - fades.end / height), @1 ];
  layer.mask = _mask;
  [CATransaction commit];
}

@end
