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

@implementation TextPointPress

- (instancetype)initWithLook:(TextLook *)look layer:(NSUInteger)layer parameter:(SSParameter *)parameter centre:(CGPoint)centre em:(CGFloat)em {
  if ((self = [super init])) {
    _look = look;
    _layer = layer;
    _parameter = parameter;
    _centre = centre;
    _em = em;
  }
  return self;
}

@end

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

// Reading the clip again mid-drag gives no usable state in Final Cut Pro, so
// the press keeps what the drag needs, as the box's own drags do: the look,
// which point, and the box's centre and type size it is measured from.
- (BOOL)beginPointDrag:(OSCDrag)drag state:(TextState *)state layout:(TextLayout *)layout {
  TextPoint points[OSCMaximumBoxes];
  NSUInteger index = (NSUInteger)(drag.part - TextOSCPartFirstPoint);
  BOOL begun = index < TextPoints(state, layout, points, OSCMaximumBoxes) && state.style.size > 0;
  if (begun)
    self.pointPress = [[TextPointPress alloc] initWithLook:state.look
                                                     layer:points[index].layer
                                                 parameter:points[index].parameter
                                                    centre:CGPointMake(CGRectGetMidX(layout.box), CGRectGetMidY(layout.box))
                                                        em:state.style.size];
  os_log(TextPointLog(), "begin part %ld index %lu begun %d", (long)drag.part, (unsigned long)index, begun);
  return begun;
}

// The point moves with the pointer, its value kept in ems so it follows the
// text when Position or Size change later. The look lives whole in one hidden
// parameter, so it is written whole.
- (BOOL)continuePointDrag:(OSCDrag)drag atTime:(CMTime)time {
  TextPointPress *press = self.pointPress;
  if (!press) return NO;
  NSMutableArray<TextLayer *> *layers = [NSMutableArray array];
  for (TextLayer *layer in press.look.layers) [layers addObject:[layer copy]];
  [layers[press.layer] setValue:(simd_float4){(float)((drag.point.x - press.centre.x) / press.em),
                                              (float)((drag.point.y - press.centre.y) / press.em), 0, 0}
                   forParameter:press.parameter];
  id<FxParameterSettingAPI_v5> set = [self.apiManager apiForProtocol:@protocol(FxParameterSettingAPI_v5)];
  BOOL wrote = set && [set setStringParameterValue:[press.look lookWithLayers:layers].JSONString toParameter:TextParameterLook];
  os_log(TextPointLog(), "continue to (%.1f, %.1f) set %d wrote %d", drag.point.x, drag.point.y, set != nil, wrote);
  return wrote;
}

@end
