/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#import "TextAnimateRow.h"

#import "TextParameters.h"

// Indexed like the row's switches.
static const UInt32 TextAnimateParameters[] = {TextParameterAnimateIn, TextParameterAnimateOut, TextParameterWordByWord};
static NSString *const TextAnimateNames[] = {@"Animate In", @"Animate Out", @"Word by Word"};
static const NSUInteger TextAnimateCount = sizeof(TextAnimateParameters) / sizeof(*TextAnimateParameters);

@implementation TextAnimateRow {
  __weak id<PROAPIAccessing> _apiManager;
  __weak KFInspectorClock *_clock;
}

- (instancetype)initWithAPIManager:(id<PROAPIAccessing>)apiManager clock:(KFInspectorClock *)clock {
  if (!(self = [super initWithLabel:@"Animate" titles:@[ @"In", @"Out", @"Word" ]])) return nil;
  _apiManager = apiManager;
  _clock = clock;
  __weak TextAnimateRow *weakSelf = self;
  self.onToggle = ^(NSUInteger index, BOOL on) {
    [weakSelf write:on toSwitch:index];
  };
  return self;
}

- (void)write:(BOOL)on toSwitch:(NSUInteger)index {
  id<PROAPIAccessing> manager = _apiManager;
  if (!manager || index >= TextAnimateCount) return;
  UInt32 parameter = TextAnimateParameters[index];
  KFHostEdit(manager, self, TextAnimateNames[index], ^BOOL(CMTime time) {
    id<FxParameterSettingAPI_v5> set = [manager apiForProtocol:@protocol(FxParameterSettingAPI_v5)];
    return [set setBoolValue:on toParameter:parameter atTime:time];
  });
  [_clock refreshNow];
}

// Registered only while on screen: the host keeps views it is not showing.
- (void)viewDidMoveToWindow {
  [super viewDidMoveToWindow];
  if (self.window) {
    [_clock addView:self];
    [_clock refreshNow];
  } else {
    [_clock removeView:self];
  }
}

- (void)refreshInspectorValuesInAction:(id<FxCustomParameterActionAPI_v4>)action {
  id<FxParameterRetrievalAPI_v6> get = [_apiManager apiForProtocol:@protocol(FxParameterRetrievalAPI_v6)];
  for (NSUInteger i = 0; i < TextAnimateCount; ++i) {
    BOOL on = NO;
    if ([get getBoolValue:&on fromParameter:TextAnimateParameters[i] atTime:action.currentTime] && on != [self isOnAtIndex:i])
      [self setOn:on atIndex:i];
  }
}

- (NSView *)inspectorRefreshView {
  return self;
}

@end
