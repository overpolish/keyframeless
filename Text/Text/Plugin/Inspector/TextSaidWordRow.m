/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#import "TextSaidWordRow.h"

#import "TextLookJSON.h"
#import "TextMarkup.h"
#import "TextParameters.h"

@implementation TextSaidWordRow {
  __weak id<PROAPIAccessing> _apiManager;
  __weak KFInspectorClock *_clock;
  // Said Word's keyframe times, in seconds, as last read during one of the
  // row's own edits. The refresh tick never asks the host for keyframes: Final
  // Cut Pro answers keyframe calls on its main thread, which may be waiting on
  // this view, and the two would hang each other (docs/host/inspector.md).
  NSArray<NSNumber *> *_keyframeTimes;
}

- (instancetype)initWithAPIManager:(id<PROAPIAccessing>)apiManager clock:(KFInspectorClock *)clock {
  if (!(self = [super initWithLabel:@"Said Word"])) return nil;
  _apiManager = apiManager;
  _clock = clock;
  self.titles = @[ @"Auto" ];
  _keyframeTimes = @[];
  __weak TextSaidWordRow *weakSelf = self;
  self.onPick = ^(NSUInteger index) {
    [weakSelf pickWord:index];
  };
  self.onKeyframe = ^{
    [weakSelf toggleKeyframe];
  };
  return self;
}

static NSUInteger TextKeyframeCount(id<FxKeyframeAPI_v3> keys) {
  NSUInteger count = 0;
  return keys && ![keys keyframeCount:&count forParameter:TextParameterWord andChannel:0] ? count : 0;
}

static BOOL TextKeyframeAt(id<FxKeyframeAPI_v3> keys, CMTime time) {
  BOOL has = NO;
  return keys && ![keys parameter:TextParameterWord channel:0 hasKeyframe:&has atTime:time] && has;
}

static NSArray<NSNumber *> *TextKeyframeTimes(id<FxKeyframeAPI_v3> keys) {
  NSMutableArray<NSNumber *> *times = [NSMutableArray array];
  NSUInteger count = TextKeyframeCount(keys);
  for (NSUInteger i = 0; i < count; ++i) {
    FxKeyframe keyframe;
    FxInitKeyframe(keyframe, 1);
    if (![keys keyframe:&keyframe forParameter:TextParameterWord channel:0 andIndex:i])
      [times addObject:@(CMTimeGetSeconds(keyframe.time))];
  }
  return times;
}

// Each word holds until the next keyframe, as Said Word is read rounded down.
static BOOL TextAddKeyframe(id<FxKeyframeAPI_v3> keys, CMTime time) {
  FxKeyframe keyframe;
  FxInitKeyframe(keyframe, 1);
  keyframe.time = time;
  keyframe.segmentStyle = kFxKeyframeSegmentStyle_Constant;
  return keys && ![keys addKeyframe:&keyframe toParameter:TextParameterWord andChannel:0];
}

// Word `index` at the playhead, Auto being 0: a keyframe there once Said Word
// is keyframed, the whole clip's word until then. Auto takes the keyframes
// away, as 0 paces the words only when nothing is keyframed.
- (void)pickWord:(NSUInteger)index {
  id<PROAPIAccessing> manager = _apiManager;
  if (!manager) return;
  KFHostEdit(manager, self, @"Said Word", ^BOOL(CMTime time) {
    id<FxKeyframeAPI_v3> keys = [manager apiForProtocol:@protocol(FxKeyframeAPI_v3)];
    id<FxParameterSettingAPI_v5> set = [manager apiForProtocol:@protocol(FxParameterSettingAPI_v5)];
    BOOL keyed = TextKeyframeCount(keys) > 0;
    if (index == 0 && keyed) [keys removeAllKeyframesForParameter:TextParameterWord andChannel:0];
    else if (keyed && !TextKeyframeAt(keys, time) && !TextAddKeyframe(keys, time)) return NO;
    BOOL wrote = [set setIntValue:(int)index toParameter:TextParameterWord atTime:time];
    [self noteKeyframes:keys];
    return wrote;
  });
  [_clock refreshNow];
}

// A keyframe at the playhead holding the word said there, or none.
- (void)toggleKeyframe {
  id<PROAPIAccessing> manager = _apiManager;
  if (!manager) return;
  KFHostEdit(manager, self, @"Said Word Keyframe", ^BOOL(CMTime time) {
    id<FxKeyframeAPI_v3> keys = [manager apiForProtocol:@protocol(FxKeyframeAPI_v3)];
    if (!keys) return NO;
    NSUInteger count = TextKeyframeCount(keys);
    for (NSUInteger i = 0; i < count; ++i) {
      FxKeyframe keyframe;
      FxInitKeyframe(keyframe, 1);
      if (![keys keyframe:&keyframe forParameter:TextParameterWord channel:0 andIndex:i] &&
          CMTimeCompare(keyframe.time, time) == 0) {
        BOOL removed = ![keys removeKeyframeAtIndex:i fromParameter:TextParameterWord andChannel:0];
        [self noteKeyframes:keys];
        return removed;
      }
    }
    id<FxParameterRetrievalAPI_v6> get = [manager apiForProtocol:@protocol(FxParameterRetrievalAPI_v6)];
    id<FxParameterSettingAPI_v5> set = [manager apiForProtocol:@protocol(FxParameterSettingAPI_v5)];
    int word = 0;
    [get getIntValue:&word fromParameter:TextParameterWord atTime:time];
    BOOL added = TextAddKeyframe(keys, time) && [set setIntValue:word toParameter:TextParameterWord atTime:time];
    [self noteKeyframes:keys];
    return added;
  });
  [_clock refreshNow];
}

- (void)noteKeyframes:(id<FxKeyframeAPI_v3>)keys {
  _keyframeTimes = TextKeyframeTimes(keys);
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
  int word = 0;
  if (![get getIntValue:&word fromParameter:TextParameterWord atTime:time]) return;
  // 0 is Auto, pacing the words, where nothing is keyframed; below 1 no word
  // is said yet, and past the last the marks have cleared.
  self.selectedIndex = word == 0 && !_keyframeTimes.count ? 0 : word >= 1 && word <= (int)words.count ? word : -1;
  BOOL onKeyframe = NO;
  for (NSNumber *keyTime in _keyframeTimes)
    if (fabs(keyTime.doubleValue - CMTimeGetSeconds(time)) < 1e-4) onKeyframe = YES;
  self.keyframeButton.keyed = onKeyframe;
}

- (NSView *)inspectorRefreshView {
  return self;
}

@end
