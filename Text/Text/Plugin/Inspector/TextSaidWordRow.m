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
  // Edits run here, off the main thread: a keyframe call waits for Final Cut
  // Pro's main thread, which may be waiting on this view's main thread to
  // answer an accessibility query, and blocking the main thread then hangs
  // both (docs/host/inspector.md).
  dispatch_queue_t _hostQueue;
  // Edits queued and not yet done, during which the tick leaves the lit pill
  // as picked rather than showing the value before the edit.
  NSUInteger _pendingEdits;
}

- (instancetype)initWithAPIManager:(id<PROAPIAccessing>)apiManager clock:(KFInspectorClock *)clock {
  if (!(self = [super initWithLabel:@"Said Word"])) return nil;
  _apiManager = apiManager;
  _clock = clock;
  self.titles = @[ @"Auto" ];
  _keyframeTimes = @[];
  _hostQueue = dispatch_queue_create("com.keyframeless.Text.said-word", DISPATCH_QUEUE_SERIAL);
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

// Runs `edit` on the host queue, in one host action and undo group named
// `name`, then takes the keyframe times it leaves back to the main thread.
- (void)edit:(NSString *)name with:(BOOL (^)(id<PROAPIAccessing> manager, id<FxKeyframeAPI_v3> keys, CMTime time))edit {
  id<PROAPIAccessing> manager = _apiManager;
  if (!manager) return;
  ++_pendingEdits;
  __weak TextSaidWordRow *weakSelf = self;
  dispatch_async(_hostQueue, ^{
    __block NSArray<NSNumber *> *times = nil;
    KFHostEdit(manager, weakSelf, name, ^BOOL(CMTime time) {
      id<FxKeyframeAPI_v3> keys = [manager apiForProtocol:@protocol(FxKeyframeAPI_v3)];
      BOOL done = edit(manager, keys, time);
      times = TextKeyframeTimes(keys);
      return done;
    });
    dispatch_async(dispatch_get_main_queue(), ^{
      TextSaidWordRow *row = weakSelf;
      if (!row) return;
      if (times) row->_keyframeTimes = times;
      --row->_pendingEdits;
      [row->_clock refreshNow];
    });
  });
}

// Word `index` at the playhead, Auto being 0: a keyframe there once Said Word
// is keyframed, the whole clip's word until then. Auto takes the keyframes
// away, as 0 paces the words only when nothing is keyframed.
- (void)pickWord:(NSUInteger)index {
  [self edit:@"Said Word"
        with:^BOOL(id<PROAPIAccessing> manager, id<FxKeyframeAPI_v3> keys, CMTime time) {
          id<FxParameterSettingAPI_v5> set = [manager apiForProtocol:@protocol(FxParameterSettingAPI_v5)];
          BOOL keyed = TextKeyframeCount(keys) > 0;
          if (index == 0 && keyed) [keys removeAllKeyframesForParameter:TextParameterWord andChannel:0];
          else if (keyed && !TextKeyframeAt(keys, time) && !TextAddKeyframe(keys, time)) return NO;
          return [set setIntValue:(int)index toParameter:TextParameterWord atTime:time];
        }];
}

// A keyframe at the playhead holding the word said there, or none.
- (void)toggleKeyframe {
  [self edit:@"Said Word Keyframe"
        with:^BOOL(id<PROAPIAccessing> manager, id<FxKeyframeAPI_v3> keys, CMTime time) {
          if (!keys) return NO;
          NSUInteger count = TextKeyframeCount(keys);
          for (NSUInteger i = 0; i < count; ++i) {
            FxKeyframe keyframe;
            FxInitKeyframe(keyframe, 1);
            if (![keys keyframe:&keyframe forParameter:TextParameterWord channel:0 andIndex:i] &&
                CMTimeCompare(keyframe.time, time) == 0)
              return ![keys removeKeyframeAtIndex:i fromParameter:TextParameterWord andChannel:0];
          }
          id<FxParameterRetrievalAPI_v6> get = [manager apiForProtocol:@protocol(FxParameterRetrievalAPI_v6)];
          id<FxParameterSettingAPI_v5> set = [manager apiForProtocol:@protocol(FxParameterSettingAPI_v5)];
          int word = 0;
          [get getIntValue:&word fromParameter:TextParameterWord atTime:time];
          return TextAddKeyframe(keys, time) && [set setIntValue:word toParameter:TextParameterWord atTime:time];
        }];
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
  if (_pendingEdits || ![get getIntValue:&word fromParameter:TextParameterWord atTime:time]) return;
  // 0 is Auto, pacing the words, where nothing is keyframed; below 1 no word
  // is said yet, and past the last the marks have cleared.
  self.selectedIndex = word == 0 && !_keyframeTimes.count ? 0 : word >= 1 && word <= (int)words.count ? word : -1;
  BOOL onKeyframe = NO;
  for (NSNumber *keyTime in _keyframeTimes)
    if (fabs(keyTime.doubleValue - CMTimeGetSeconds(time)) < 1e-4) onKeyframe = YES;
  self.keyframeButton.keyed = onKeyframe;
}

- (BOOL)isEditing {
  return _pendingEdits > 0;
}

- (NSView *)inspectorRefreshView {
  return self;
}

@end
