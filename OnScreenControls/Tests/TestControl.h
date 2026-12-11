/* SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0 */
// The host double and test control the OnScreenControls suites share.
#pragma once
#import "OSCControl_Private.h"

#import <assert.h>
#import <math.h>
#import <stdio.h>

// A host double: one object answering the on-screen control and undo APIs.
// The frame is 100 x 50 pixels and the canvas shows it at twice that size,
// offset by (10, 20), so frame and canvas pixels never coincide by accident.
// `mirrored` flips the canvas left to right, as a host flip of the layer would.
@interface MockHost : NSObject <PROAPIAccessing>
@property(nonatomic) BOOL mirrored;
@property(nonatomic) NSCursor *shownCursor;
@property(nonatomic) NSInteger openGroups, closedGroups;
@property(nonatomic) NSMutableArray<NSString *> *groupNames;
@end

// One box from (40, 20) to (80, 50) in frame pixels, part 1, recording drags.
// With the 6 point margin, 3 frame pixels here, its outline runs from (37, 17)
// to (83, 53). `clock` times presses; `selecting` makes drags write nothing
// and name no undo group; `claimKeys` claims every key, recording each;
// `captures` takes presses anywhere on the canvas.
@interface BoxControl : OSCControl
@property(nonatomic) CGRect rect;
@property(nonatomic) OSCHandles handles;
@property(nonatomic) NSInteger begun, outsidePresses;
@property(nonatomic) NSMutableArray<NSValue *> *drags;
@property(nonatomic) NSTimeInterval clock;
@property(nonatomic) BOOL selecting, claimKeys, captures;
@property(nonatomic) NSMutableArray<NSNumber *> *keys;
@property(nonatomic) OSCDrag begunDrag;
- (OSCDrag)dragAt:(NSUInteger)index;
@end

static const CMTime Now = {0, 1, kCMTimeFlags_Valid, 0};

// Canvas position of a frame point under the mock's unmirrored mapping.
static inline CGPoint Canvas(CGFloat x, CGFloat y) {
  return CGPointMake(x * 2 + 10, y * 2 + 20);
}

static inline NSInteger HitTest(BoxControl *control, CGPoint canvas) {
  NSInteger target = -1;
  [control hitTestOSCAtMousePositionX:canvas.x mousePositionY:canvas.y activePart:&target atTime:Now];
  return target;
}

static inline BOOL Near(CGFloat a, CGFloat b) {
  return fabs(a - b) < 1e-9;
}
