/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#pragma once

#import <AppKit/AppKit.h>

#import "OSCControl.h"
#import "OSCShaderTypes.h"

NS_ASSUME_NONNULL_BEGIN

// The host reports one integer for what the pointer is over, so a box's part
// and the handle on it share it: the part times OSCHandleSlots plus the
// handle. OSCPartNone stays 0.
enum { OSCHandleSlots = 16, OSCMaximumHandles = OSCMaximumBoxes * 8 };

// Everywhere outside the boxes while the control captures presses: a target
// no box's part or handle can produce.
enum { OSCTargetOutside = (OSCMaximumBoxes + 1) * OSCHandleSlots };

static inline NSInteger OSCTarget(NSInteger part, OSCHandle handle) {
  return part * OSCHandleSlots + handle;
}
static inline NSInteger OSCTargetPart(NSInteger target) {
  return target / OSCHandleSlots;
}
static inline OSCHandle OSCTargetHandle(NSInteger target) {
  return (OSCHandle)(target % OSCHandleSlots);
}

// A handle where it lands on the canvas: a capsule along `axis`, and the
// direction it moves on screen, which picks its resize cursor.
typedef struct {
  NSInteger target;
  NSUInteger box;
  CGPoint centre;
  CGPoint axis;
  CGFloat length, thickness;
  CGPoint outward;
} OSCPlacedHandle;

// The subclass's boxes at one time, laid out on the canvas: each grown by the
// margin in frame space, with its corners on the canvas (bottom-left,
// bottom-right, top-right, top-left) and its handles.
typedef struct {
  CGSize frame;
  OSCBox boxes[OSCMaximumBoxes];
  CGPoint corners[OSCMaximumBoxes][4];
  NSUInteger boxCount;
  OSCPlacedHandle handles[OSCMaximumHandles];
  NSUInteger handleCount;
} OSCLayout;

@class RSMetal;
@protocol MTLTexture;

// Pointer and key state. Control callbacks arrive on several threads, so it
// is atomic. Targets are part and handle together (OSCTarget).
@interface OSCControl ()
@property(atomic) NSInteger hoveredTarget;
@property(atomic) NSInteger draggedTarget;
@property(atomic) CGPoint pressPoint;
@property(atomic) NSInteger pressClickCount;
@property(atomic) NSTimeInterval lastPressTime;
@property(atomic) CGPoint lastPressCanvas;
@property(atomic) NSInteger lastPressTarget;
@property(atomic) BOOL claimingKeys;
- (CGFloat)screenScale;
// The clock presses are timed by, in seconds; tests replace it.
- (NSTimeInterval)pressClock;
@end

@interface OSCControl (Drawing)
// A mark's filled shape on the canvas, `scale` canvas pixels to a point.
- (void)fillOfMark:(OSCMark)mark frame:(CGSize)frame scale:(CGFloat)scale into:(OSCFillShape *)fill;
// Draws the boxes, handles and marks at `time` into the control's texture.
- (void)drawIntoTexture:(id<MTLTexture>)texture metal:(RSMetal *)metal atTime:(CMTime)time;
@end

@interface OSCControl (Layout)
- (void)layout:(OSCLayout *)layout atTime:(CMTime)time;
// The topmost box or handle under a canvas point: each box's handles before
// its body, the last box listed first.
- (NSInteger)targetAtCanvas:(CGPoint)canvas atTime:(CMTime)time;
- (NSCursor *)cursorForTarget:(NSInteger)target pressed:(BOOL)pressed atTime:(CMTime)time;
@end

NS_ASSUME_NONNULL_END
