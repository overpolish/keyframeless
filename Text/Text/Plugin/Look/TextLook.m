/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#import "TextLook.h"

@implementation TextLook

- (instancetype)initWithAllCaps:(BOOL)allCaps
                        outline:(TextOutlineLook)outline
                         shadow:(TextShadowLook)shadow
                           glow:(TextGlowLook)glow
                     background:(TextBackgroundLook)background
                         motion:(TextMotion *)motion {
  if ((self = [super init])) {
    _allCaps = allCaps;
    _outline = outline;
    _shadow = shadow;
    _glow = glow;
    _background = background;
    _motion = motion;
  }
  return self;
}

+ (instancetype)plain {
  return [[self alloc] initWithAllCaps:NO
                               outline:(TextOutlineLook){NO, {0, 0, 0, 1}, 0}
                                shadow:(TextShadowLook){NO, {0, 0, 0, 1}, 180, 0, 0}
                                  glow:(TextGlowLook){NO, {1, 1, 1, 1}, 0}
                            background:(TextBackgroundLook){NO, TextBackgroundBlock, {0, 0, 0, 1}, 0, 0}
                                motion:[TextMotion still]];
}

// A shadow's softness and a glow's radius are the full spread of their
// blurred edges, so neither reaches past them.
- (CGFloat)reach {
  CGFloat outline = self.outline.on ? self.outline.width : 0;
  CGFloat reach = outline;
  if (self.shadow.on) reach = MAX(reach, outline + self.shadow.distance + self.shadow.softness);
  if (self.glow.on) reach = MAX(reach, outline + self.glow.radius);
  if (self.background.on) reach = MAX(reach, self.background.padding);
  return reach;
}

@end
