/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#import "TextOSC_Private.h"

#import <os/log.h>

#import "TextLookJSON.h"
#import "TextParameters.h"

// Diagnostics for point drags in the host, while dragging is being checked:
// `log stream --predicate 'subsystem == "com.keyframeless.Text"'`.
static os_log_t TextPointLog(void) {
  static os_log_t log;
  static dispatch_once_t once;
  dispatch_once(&once, ^{ log = os_log_create("com.keyframeless.Text", "points"); });
  return log;
}

// A point a layer declares: which layer, which control, and where it sits.
typedef struct {
  NSUInteger layer;
  __unsafe_unretained SSParameter *parameter;
  CGPoint frame;
} TextPoint;

// Every declared point in stack order, at most `capacity`.
static NSUInteger TextPoints(TextState *state, TextLayout *layout, TextPoint *points, NSUInteger capacity) {
  NSUInteger count = 0;
  NSArray<TextLayer *> *layers = state.look.layers;
  CGFloat em = state.style.size;
  for (NSUInteger i = 0; i < layers.count && count < capacity; ++i)
    for (SSParameter *parameter in layers[i].parameters) {
      if (parameter.kind != SSParameterPoint || count == capacity) continue;
      simd_float4 value = [layers[i] valueForParameter:parameter];
      points[count++] = (TextPoint){i, parameter,
                                    CGPointMake(CGRectGetMidX(layout.box) + value.x * em, CGRectGetMidY(layout.box) + value.y * em)};
    }
  return count;
}

@implementation TextOSC (Points)

// Each point is a disc, as a box's corners are.
- (NSUInteger)pointBoxes:(OSCBox *)boxes capacity:(NSUInteger)capacity state:(TextState *)state layout:(TextLayout *)layout {
  TextPoint points[OSCMaximumBoxes];
  NSUInteger count = TextPoints(state, layout, points, MIN(capacity, (NSUInteger)OSCMaximumBoxes));
  for (NSUInteger i = 0; i < count; ++i)
    boxes[i] = (OSCBox){CGRectMake(points[i].frame.x, points[i].frame.y, 0, 0), TextOSCPartFirstPoint + (NSInteger)i,
                        OSCHandlesPoint};
  return count;
}

- (BOOL)beginPointDrag:(OSCDrag)drag state:(TextState *)state layout:(TextLayout *)layout {
  TextPoint points[OSCMaximumBoxes];
  NSUInteger index = (NSUInteger)(drag.part - TextOSCPartFirstPoint);
  BOOL begun = index < TextPoints(state, layout, points, OSCMaximumBoxes);
  os_log(TextPointLog(), "begin part %ld index %lu begun %d", (long)drag.part, (unsigned long)index, begun);
  return begun;
}

// The point moves with the pointer, its value kept in ems so it follows the
// text when Position or Size change later. The look is re-read each tick and
// written whole, as it lives in one hidden parameter.
- (BOOL)continuePointDrag:(OSCDrag)drag atTime:(CMTime)time {
  TextState *state = [TextState stateFromAPIManager:self.apiManager atTime:time];
  TextLayout *layout = [state layoutForFrame:drag.frame];
  TextPoint points[OSCMaximumBoxes];
  NSUInteger index = (NSUInteger)(drag.part - TextOSCPartFirstPoint);
  if (!layout || index >= TextPoints(state, layout, points, OSCMaximumBoxes)) {
    os_log(TextPointLog(), "continue found no point %lu (state %d layout %d)", (unsigned long)index, state != nil, layout != nil);
    return NO;
  }
  CGFloat em = state.style.size;
  if (em <= 0) return NO;
  NSMutableArray<TextLayer *> *layers = [NSMutableArray array];
  for (TextLayer *layer in state.look.layers) [layers addObject:[layer copy]];
  [layers[points[index].layer] setValue:(simd_float4){(float)((drag.point.x - CGRectGetMidX(layout.box)) / em),
                                                      (float)((drag.point.y - CGRectGetMidY(layout.box)) / em), 0, 0}
                           forParameter:points[index].parameter];
  id<FxParameterSettingAPI_v5> set = [self.apiManager apiForProtocol:@protocol(FxParameterSettingAPI_v5)];
  NSString *look = [state.look lookWithLayers:layers].JSONString;
  BOOL wrote = set && [set setStringParameterValue:look toParameter:TextParameterLook];
  NSString *reread = nil;
  [[self.apiManager apiForProtocol:@protocol(FxParameterRetrievalAPI_v6)] getStringParameterValue:&reread
                                                                                    fromParameter:TextParameterLook];
  os_log(TextPointLog(), "continue point %lu to (%.1f, %.1f) set %d wrote %d kept %d", (unsigned long)index, drag.point.x,
         drag.point.y, set != nil, wrote, [reread isEqualToString:look]);
  return wrote;
}

@end
