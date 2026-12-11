/* SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0 */
#import "TestControl.h"

@implementation MockHost
- (instancetype)init {
  if ((self = [super init])) _groupNames = [NSMutableArray array];
  return self;
}
- (id)apiForProtocol:(Protocol *)protocol {
  return protocol == @protocol(FxOnScreenControlAPI_v4) || protocol == @protocol(FxUndoAPI) ? self : nil;
}
- (void)objectWidth:(NSUInteger *)width height:(NSUInteger *)height pixelAspectRatio:(double *)aspect {
  *width = 100;
  *height = 50;
  *aspect = 1;
}
- (double)backingScaleFactor {
  return 1;
}
- (void)convertPointFromSpace:(FxDrawingCoordinates)from
                        fromX:(double)x
                        fromY:(double)y
                      toSpace:(FxDrawingCoordinates)to
                          toX:(double *)toX
                          toY:(double *)toY {
  double sign = self.mirrored ? -1 : 1;
  if (from == kFxDrawingCoordinates_OBJECT && to == kFxDrawingCoordinates_CANVAS) {
    *toX = sign * x * 200 + 10;
    *toY = y * 100 + 20;
  } else {
    *toX = (x - 10) / (sign * 200);
    *toY = (y - 20) / 100;
  }
}
- (void)setCursor:(NSCursor *)cursor {
  self.shownCursor = cursor;
}
- (BOOL)startUndoGroup:(NSString *)name {
  [self.groupNames addObject:name];
  self.openGroups++;
  return YES;
}
- (BOOL)endUndoGroup {
  self.closedGroups++;
  return YES;
}
@end

@implementation BoxControl
- (instancetype)initWithAPIManager:(id<PROAPIAccessing>)apiManager {
  if ((self = [super initWithAPIManager:apiManager])) {
    _rect = CGRectMake(40, 20, 40, 30);
    _drags = [NSMutableArray array];
    _keys = [NSMutableArray array];
  }
  return self;
}
- (NSUInteger)boxes:(OSCBox *)boxes capacity:(NSUInteger)capacity atTime:(CMTime)time {
  boxes[0] = (OSCBox){self.rect, 1, self.handles};
  return 1;
}
- (BOOL)beginDrag:(OSCDrag)drag atTime:(CMTime)time {
  self.begun++;
  self.begunDrag = drag;
  return YES;
}
- (BOOL)continueDrag:(OSCDrag)drag atTime:(CMTime)time {
  [self.drags addObject:[NSValue valueWithBytes:&drag objCType:@encode(OSCDrag)]];
  return YES;
}
- (NSString *)undoNameForDrag:(OSCDrag)drag {
  if (self.selecting) return nil;
  return drag.handle == OSCHandleBody ? @"Move Box" : @"Resize Box";
}
- (BOOL)capturesPressesAtTime:(CMTime)time {
  return self.captures;
}
- (BOOL)pressedOutsideAtTime:(CMTime)time {
  self.outsidePresses++;
  return YES;
}
- (BOOL)keyDown:(unichar)key modifiers:(FxModifierKeys)modifiers atTime:(CMTime)time {
  [self.keys addObject:@(key)];
  return self.claimKeys;
}
- (NSTimeInterval)pressClock {
  return self.clock;
}
- (OSCDrag)dragAt:(NSUInteger)index {
  OSCDrag drag;
  [self.drags[index] getValue:&drag size:sizeof(drag)];
  return drag;
}
@end
