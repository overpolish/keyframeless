/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#import "TextSaidWordRow.h"

#import "TextLookJSON.h"
#import "TextMarkup.h"
#import "TextParameters.h"
#import "TextSaidWordValue.h"

@implementation TextSaidWordRow {
  __weak id<PROAPIAccessing> _apiManager;
  __weak KFInspectorClock *_clock;
  BOOL _named;
}

- (instancetype)initWithAPIManager:(id<PROAPIAccessing>)apiManager clock:(KFInspectorClock *)clock {
  if (!(self = [super initWithLabel:@"Said Word"])) return nil;
  _apiManager = apiManager;
  _clock = clock;
  self.titles = @[ @"Auto" ];
  __weak TextSaidWordRow *weakSelf = self;
  self.onPick = ^(NSUInteger index) {
    [weakSelf pickWord:index];
  };
  return self;
}

// The host keyframes the value at the playhead or sets the whole clip's, as
// for any parameter. No keyframe call is made: Final Cut Pro answers those on
// its main thread and can hang on them (docs/host/inspector.md).
- (void)pickWord:(NSUInteger)index {
  id<PROAPIAccessing> manager = _apiManager;
  if (!manager) return;
  KFHostEdit(manager, self, @"Said Word", ^BOOL(CMTime time) {
    id<FxParameterSettingAPI_v5> set = [manager apiForProtocol:@protocol(FxParameterSettingAPI_v5)];
    return [set setCustomParameterValue:[TextSaidWordValue valueWithWord:(int)index]
                            toParameter:TextParameterSaidWord
                                 atTime:time];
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

// The keyframed custom parameters register without names, so their rows
// draw their own labels with the host's keyframe controls beside them, and
// the template publishes them unnamed for the same reason. Video Animation
// lists them by name, so they are named once there is a host action to do it
// in.
- (void)nameParameters {
  if (_named) return;
  _named = YES;
  id<FxDynamicParameterAPI_v3> dynamic = [_apiManager apiForProtocol:@protocol(FxDynamicParameterAPI_v3)];
  [dynamic setParameter:TextParameterSaidWord name:@"Said Word"];
}

- (void)refreshInspectorValuesInAction:(id<FxCustomParameterActionAPI_v4>)action {
  [self nameParameters];
  id<FxParameterRetrievalAPI_v6> get = [_apiManager apiForProtocol:@protocol(FxParameterRetrievalAPI_v6)];
  CMTime time = action.currentTime;
  NSString *text = nil, *look = nil;
  if (![get getStringParameterValue:&text fromParameter:TextParameterString]) return;
  NSArray<NSString *> *words = [TextMarkup markupWithString:text ?: @""].words;
  self.titles = [@[ @"Auto" ] arrayByAddingObjectsFromArray:words];
  // Dimmed while the look ignores which word is said: Word by Word off and
  // nothing in the template marking the said word.
  [get getStringParameterValue:&look fromParameter:TextParameterLook];
  TextLook *read = [TextLook lookWithJSONString:look];
  BOOL wordByWord = read.words.reveal;
  [get getBoolValue:&wordByWord fromParameter:TextParameterWordByWord atTime:time];
  BOOL follows = [read lookRevealingWords:wordByWord].followsSpeech;
  if (follows != self.enabled) self.enabled = follows;
  NSObject<NSSecureCoding, NSCopying> *value = nil;
  if (![get getCustomParameterValue:&value fromParameter:TextParameterSaidWord atTime:time] ||
      ![value isKindOfClass:TextSaidWordValue.class])
    return;
  // Below 1 no word is said yet, and past the last the marks have cleared.
  int word = ((TextSaidWordValue *)value).word;
  self.selectedIndex = word >= 0 && word <= (int)words.count ? word : -1;
}

- (NSView *)inspectorRefreshView {
  return self;
}

@end
