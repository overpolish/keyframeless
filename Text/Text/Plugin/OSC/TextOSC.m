/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#import "TextOSC.h"

#import "TextLayout.h"
#import "TextParameters.h"
#import "TextState.h"

enum { TextOSCPartText = 1 };

@implementation TextOSC {
  // Where Position stood when the drag began, as a fraction of the frame.
  CGPoint _pressPosition;
}

- (NSUInteger)boxes:(OSCBox *)boxes capacity:(NSUInteger)capacity atTime:(CMTime)time {
  TextState *state = [TextState stateFromAPIManager:self.apiManager atTime:time];
  if (!capacity || !state) return 0;
  CGRect box = TextLayoutBox(state.text, state.style, [self frameSize], state.position);
  if (CGRectIsNull(box)) return 0;
  boxes[0] = (OSCBox){box, TextOSCPartText};
  return 1;
}

- (BOOL)beginDragOfPart:(NSInteger)part atTime:(CMTime)time {
  TextState *state = part == TextOSCPartText ? [TextState stateFromAPIManager:self.apiManager atTime:time] : nil;
  if (!state) return NO;
  @synchronized(self) {
    _pressPosition = state.position;
  }
  return YES;
}

- (BOOL)dragPart:(NSInteger)part by:(CGPoint)delta frame:(CGSize)frame atTime:(CMTime)time {
  CGPoint position;
  @synchronized(self) {
    position = _pressPosition;
  }
  position.x += delta.x / frame.width;
  position.y += delta.y / frame.height;
  id<FxParameterSettingAPI_v5> set = [self.apiManager apiForProtocol:@protocol(FxParameterSettingAPI_v5)];
  return [set setXValue:position.x YValue:position.y toParameter:TextParameterPosition atTime:time];
}

- (NSString *)undoNameForPart:(NSInteger)part {
  return @"Move Text";
}

@end
