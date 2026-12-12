/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#import "TextOSC_Private.h"

#import "TextLookJSON.h"
#import "TextParameters.h"

// A point's handle is a small square, a fixed share of the type size so it
// scales with the text it belongs to.
static const CGFloat TextPointHandleEms = 0.14, TextPointHandleMinimum = 10;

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

- (NSUInteger)pointBoxes:(OSCBox *)boxes capacity:(NSUInteger)capacity state:(TextState *)state layout:(TextLayout *)layout {
  TextPoint points[OSCMaximumBoxes];
  NSUInteger count = TextPoints(state, layout, points, MIN(capacity, (NSUInteger)OSCMaximumBoxes));
  CGFloat size = MAX(state.style.size * TextPointHandleEms, TextPointHandleMinimum);
  for (NSUInteger i = 0; i < count; ++i)
    boxes[i] = (OSCBox){CGRectMake(points[i].frame.x - size / 2, points[i].frame.y - size / 2, size, size),
                        TextOSCPartFirstPoint + (NSInteger)i, OSCHandlesNone};
  return count;
}

- (BOOL)beginPointDrag:(OSCDrag)drag state:(TextState *)state layout:(TextLayout *)layout {
  TextPoint points[OSCMaximumBoxes];
  NSUInteger index = (NSUInteger)(drag.part - TextOSCPartFirstPoint);
  return index < TextPoints(state, layout, points, OSCMaximumBoxes);
}

// The point moves with the pointer, its value kept in ems so it follows the
// text when Position or Size change later. The look is re-read each tick and
// written whole, as it lives in one hidden parameter.
- (BOOL)continuePointDrag:(OSCDrag)drag atTime:(CMTime)time {
  TextState *state = [TextState stateFromAPIManager:self.apiManager atTime:time];
  TextLayout *layout = [state layoutForFrame:drag.frame];
  TextPoint points[OSCMaximumBoxes];
  NSUInteger index = (NSUInteger)(drag.part - TextOSCPartFirstPoint);
  if (!layout || index >= TextPoints(state, layout, points, OSCMaximumBoxes)) return NO;
  CGFloat em = state.style.size;
  if (em <= 0) return NO;
  NSMutableArray<TextLayer *> *layers = [NSMutableArray array];
  for (TextLayer *layer in state.look.layers) [layers addObject:[layer copy]];
  [layers[points[index].layer] setValue:(simd_float4){(float)((drag.point.x - CGRectGetMidX(layout.box)) / em),
                                                      (float)((drag.point.y - CGRectGetMidY(layout.box)) / em), 0, 0}
                           forParameter:points[index].parameter];
  id<FxParameterSettingAPI_v5> set = [self.apiManager apiForProtocol:@protocol(FxParameterSettingAPI_v5)];
  return set && [set setStringParameterValue:[state.look lookWithLayers:layers].JSONString toParameter:TextParameterLook];
}

@end
