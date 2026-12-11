/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#import "TextOSC.h"

#import "TextLayout.h"
#import "TextParameters.h"

enum { TextOSCPartText = 1 };

@implementation TextOSC {
  // Where Position stood when the drag began, as a fraction of the frame.
  CGPoint _pressPosition;
}

- (BOOL)readText:(NSString **)text position:(CGPoint *)position atTime:(CMTime)time {
  id<FxParameterRetrievalAPI_v6> get = [self.apiManager apiForProtocol:@protocol(FxParameterRetrievalAPI_v6)];
  double x = 0.5, y = 0.5;
  if (!get || ![get getStringParameterValue:text fromParameter:TextParameterString] ||
      ![get getXValue:&x YValue:&y fromParameter:TextParameterPosition atTime:time])
    return NO;
  *position = CGPointMake(x, y);
  return YES;
}

- (NSUInteger)boxes:(OSCBox *)boxes capacity:(NSUInteger)capacity atTime:(CMTime)time {
  NSString *text = nil;
  CGPoint position;
  CGSize frame = [self frameSize];
  if (!capacity || ![self readText:&text position:&position atTime:time]) return 0;
  CGRect box = TextLayoutBox(text ?: @"", frame, position);
  if (CGRectIsNull(box)) return 0;
  boxes[0] = (OSCBox){box, TextOSCPartText};
  return 1;
}

- (BOOL)beginDragOfPart:(NSInteger)part atTime:(CMTime)time {
  NSString *text = nil;
  CGPoint position;
  if (part != TextOSCPartText || ![self readText:&text position:&position atTime:time]) return NO;
  @synchronized(self) {
    _pressPosition = position;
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
