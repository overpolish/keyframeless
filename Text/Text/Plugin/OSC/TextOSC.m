/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#import "TextOSC.h"

#import "TextDrag.h"
#import "TextParameters.h"
#import "TextState.h"

enum { TextOSCPartText = 1 };

@implementation TextOSC {
  // The geometry and box when the drag began; drags are measured from them.
  TextGeometry _pressGeometry;
  CGRect _pressBox;
}

- (NSUInteger)boxes:(OSCBox *)boxes capacity:(NSUInteger)capacity atTime:(CMTime)time {
  TextState *state = [TextState stateFromAPIManager:self.apiManager atTime:time];
  if (!capacity || !state) return 0;
  TextLayout *layout = [TextLayout layoutWithText:state.text
                                            style:state.style
                                            frame:[self frameSize]
                                        placement:state.placement];
  if (!layout) return 0;
  CGRect box = layout.box;
  boxes[0] = (OSCBox){box, TextOSCPartText, OSCHandlesCorners | OSCHandlesLeftRight};
  return 1;
}

- (BOOL)beginDrag:(OSCDrag)drag atTime:(CMTime)time {
  TextState *state = drag.part == TextOSCPartText ? [TextState stateFromAPIManager:self.apiManager atTime:time] : nil;
  if (!state) return NO;
  TextLayout *layout = [TextLayout layoutWithText:state.text style:state.style frame:drag.frame placement:state.placement];
  if (!layout) return NO;
  CGRect box = layout.box;
  @synchronized(self) {
    _pressGeometry = (TextGeometry){state.style.size, state.style.lineSpacing, state.placement};
    _pressBox = box;
  }
  return YES;
}

// Writes only what the handle can change, so a drag adds no keyframes to the
// parameters it leaves alone.
- (BOOL)continueDrag:(OSCDrag)drag atTime:(CMTime)time {
  TextGeometry start;
  CGRect box;
  @synchronized(self) {
    start = _pressGeometry;
    box = _pressBox;
  }
  CGPoint delta = CGPointMake(drag.point.x - drag.press.x, drag.point.y - drag.press.y);
  BOOL fromCentre = (drag.modifiers & kFxModifierKey_OPTION) != 0;
  TextGeometry next = TextDragGeometry(start, box, drag.handle, delta, drag.frame, fromCentre);
  id<FxParameterSettingAPI_v5> set = [self.apiManager apiForProtocol:@protocol(FxParameterSettingAPI_v5)];
  if (!set) return NO;
  BOOL corner = OSCHandleIsCorner(drag.handle), side = drag.handle == OSCHandleLeft || drag.handle == OSCHandleRight;
  // Scaling or widening about the centre leaves Position alone only when
  // Position is the centre, along the axes the handle moves.
  CGPoint unit = TextAnchorUnit(start.placement);
  BOOL centred = unit.x == 0.5 && (side || unit.y == 0.5);
  BOOL wrote = YES;
  if (corner) wrote &= [set setFloatValue:next.size toParameter:TextParameterSize atTime:time];
  if (corner && start.lineSpacing != 0)
    wrote &= [set setFloatValue:next.lineSpacing toParameter:TextParameterLineSpacing atTime:time];
  if (side || (corner && start.placement.width > 0))
    wrote &= [set setFloatValue:next.placement.width toParameter:TextParameterWidth atTime:time];
  if (drag.handle == OSCHandleBody || !fromCentre || !centred)
    wrote &= [set setXValue:next.placement.position.x
                     YValue:next.placement.position.y
                toParameter:TextParameterPosition
                     atTime:time];
  return wrote;
}

- (NSString *)undoNameForDrag:(OSCDrag)drag {
  if (OSCHandleIsCorner(drag.handle)) return @"Scale Text";
  if (drag.handle == OSCHandleBody) return @"Move Text";
  return @"Change Text Width";
}

@end
