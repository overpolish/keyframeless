/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#import "TextAlignmentRow.h"

#import "TextParameters.h"

// The groups in the row's order, and the parameter each one sets.
static const UInt32 TextAlignmentParameters[] = {TextParameterAlignment, TextParameterAnchor};

static ICChoice *Choice(NSString *symbol, NSString *label) {
  return [[ICChoice alloc] initWithSymbolName:symbol label:label];
}

@implementation TextAlignmentRow {
  __weak id<PROAPIAccessing> _apiManager;
  __weak KFInspectorClock *_clock;
}

- (instancetype)initWithAPIManager:(id<PROAPIAccessing>)apiManager clock:(KFInspectorClock *)clock {
  // Option order matches TextAlignment and TextAnchor, so an index is a value.
  NSArray *groups = @[
    @[
      Choice(@"text.alignleft", @"Align Left"), Choice(@"text.aligncenter", @"Align Center"),
      Choice(@"text.alignright", @"Align Right")
    ],
    @[
      Choice(@"align.vertical.top", @"Anchor Top"), Choice(@"align.vertical.center", @"Anchor Middle"),
      Choice(@"align.vertical.bottom", @"Anchor Bottom")
    ],
  ];
  if (!(self = [super initWithLabel:@"Alignment" groups:groups])) return nil;
  _apiManager = apiManager;
  _clock = clock;
  self.enabled = NO;
  __weak TextAlignmentRow *weakSelf = self;
  self.onChoice = ^(NSUInteger group, NSInteger index) {
    [weakSelf write:index group:group];
  };
  return self;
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
  CMTime time = [action currentTime];
  BOOL read = get != nil;
  for (NSUInteger group = 0; group < 2; ++group) {
    int value = 0;
    if (![get getIntValue:&value fromParameter:TextAlignmentParameters[group] atTime:time]) {
      read = NO;
      continue;
    }
    [self selectIndex:value inGroup:group];
  }
  self.enabled = read;
}

- (NSView *)inspectorRefreshView {
  return self;
}

- (void)write:(NSInteger)index group:(NSUInteger)group {
  id<PROAPIAccessing> manager = _apiManager;
  UInt32 parameter = TextAlignmentParameters[group];
  BOOL written = manager && KFHostEdit(manager, self, @"Change Alignment", ^BOOL(CMTime time) {
    id<FxParameterSettingAPI_v5> set = [manager apiForProtocol:@protocol(FxParameterSettingAPI_v5)];
    return [set setIntValue:(int)index toParameter:parameter atTime:time];
  });
  // A refused write leaves the stored choice on show rather than the pick.
  if (!written) [_clock refreshNow];
}

@end
