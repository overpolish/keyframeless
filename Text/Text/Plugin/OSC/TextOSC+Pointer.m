/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#import "TextOSC_Private.h"

#import "TextParameters.h"

@implementation TextOSC (Pointer)

- (void)hitTestOSCAtMousePositionX:(double)x
                    mousePositionY:(double)y
                        activePart:(NSInteger *)activePart
                            atTime:(CMTime)time {
  CGSize frame;
  CGRect box = [self boxAtTime:time frame:&frame];
  BOOL inside = !CGRectIsNull(box) && CGRectContainsPoint(box, [self frameFromCanvas:CGPointMake(x, y) frame:frame]);
  *activePart = inside ? TextOSCPartBox : TextOSCPartNone;
}

// The host draws only when a callback asks for it (docs/host/on-screen-controls.md),
// so every change to what the box shows forces an update.
- (void)setHovered:(BOOL)hovered forceUpdate:(BOOL *)forceUpdate {
  if (self.hovered == hovered) return;
  self.hovered = hovered;
  *forceUpdate = YES;
}

- (void)mouseDownAtPositionX:(double)x
                   positionY:(double)y
                  activePart:(NSInteger)activePart
                   modifiers:(FxModifierKeys)modifiers
                 forceUpdate:(BOOL *)forceUpdate
                      atTime:(CMTime)time {
  NSString *text = nil;
  CGPoint position;
  CGSize frame = [self frameSize];
  if (activePart != TextOSCPartBox || frame.width <= 0 || frame.height <= 0 ||
      ![self readText:&text position:&position atTime:time])
    return;
  self.pressPoint = [self frameFromCanvas:CGPointMake(x, y) frame:frame];
  self.pressPosition = position;
  self.dragging = YES;
  self.hovered = NO;
  [[self oscAPI] setCursor:NSCursor.closedHandCursor];
  *forceUpdate = YES;
}

// Each drag tick opens and closes its own undo group: FxPlug scopes a group to
// the calling thread, and control callbacks arrive on different threads
// (docs/host/on-screen-controls.md).
- (void)mouseDraggedAtPositionX:(double)x
                      positionY:(double)y
                     activePart:(NSInteger)activePart
                      modifiers:(FxModifierKeys)modifiers
                    forceUpdate:(BOOL *)forceUpdate
                         atTime:(CMTime)time {
  CGSize frame = [self frameSize];
  if (!self.dragging || frame.width <= 0 || frame.height <= 0) return;
  CGPoint point = [self frameFromCanvas:CGPointMake(x, y) frame:frame], press = self.pressPoint;
  CGPoint position = self.pressPosition;
  position.x += (point.x - press.x) / frame.width;
  position.y += (point.y - press.y) / frame.height;
  id<FxParameterSettingAPI_v5> set = [self.apiManager apiForProtocol:@protocol(FxParameterSettingAPI_v5)];
  id<FxUndoAPI> undo = [self.apiManager apiForProtocol:@protocol(FxUndoAPI)];
  BOOL grouped = [undo startUndoGroup:@"Move Text"];
  BOOL wrote = [set setXValue:position.x YValue:position.y toParameter:TextParameterPosition atTime:time];
  if (grouped) [undo endUndoGroup];
  if (wrote) *forceUpdate = YES;
}

- (void)mouseUpAtPositionX:(double)x
                 positionY:(double)y
                activePart:(NSInteger)activePart
                 modifiers:(FxModifierKeys)modifiers
               forceUpdate:(BOOL *)forceUpdate
                    atTime:(CMTime)time {
  if (!self.dragging) return;
  self.dragging = NO;
  BOOL over = activePart == TextOSCPartBox;
  self.hovered = over;
  [[self oscAPI] setCursor:over ? NSCursor.openHandCursor : NSCursor.arrowCursor];
  *forceUpdate = YES;
}

- (void)mouseMovedAtPositionX:(double)x
                    positionY:(double)y
                   activePart:(NSInteger)activePart
                    modifiers:(FxModifierKeys)modifiers
                  forceUpdate:(BOOL *)forceUpdate
                       atTime:(CMTime)time {
  BOOL over = activePart == TextOSCPartBox;
  [[self oscAPI] setCursor:over ? NSCursor.openHandCursor : NSCursor.arrowCursor];
  [self setHovered:over forceUpdate:forceUpdate];
}

- (void)mouseExitedAtPositionX:(double)x
                     positionY:(double)y
                     modifiers:(FxModifierKeys)modifiers
                   forceUpdate:(BOOL *)forceUpdate
                        atTime:(CMTime)time {
  [[self oscAPI] setCursor:NSCursor.arrowCursor];
  [self setHovered:NO forceUpdate:forceUpdate];
}

// Keys stay the host's for now.
- (void)keyDownAtPositionX:(double)x
                 positionY:(double)y
                keyPressed:(unsigned short)asciiKey
                 modifiers:(FxModifierKeys)modifiers
               forceUpdate:(BOOL *)forceUpdate
                 didHandle:(BOOL *)didHandle
                    atTime:(CMTime)time {
  *didHandle = NO;
}

- (void)keyUpAtPositionX:(double)x
               positionY:(double)y
              keyPressed:(unsigned short)asciiKey
               modifiers:(FxModifierKeys)modifiers
             forceUpdate:(BOOL *)forceUpdate
               didHandle:(BOOL *)didHandle
                  atTime:(CMTime)time {
  *didHandle = NO;
}

@end
