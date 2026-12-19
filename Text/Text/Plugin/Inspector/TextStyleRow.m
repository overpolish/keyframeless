/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#import "TextStyleRow.h"

#import "TextExposure.h"
#import "TextLookJSON.h"
#import "TextParameters.h"
#import "TextStyleSlots.h"
#import "TextStylePanel.h"
#import "TextTemplate.h"


// Where the panel was left, its top-left corner in screen space, for every
// clip and every launch.
static NSString *const TextStylePanelPlace = @"StylePanelTopLeft";
static const NSSize TextStylePanelSize = {320, 160};
// The tab last chosen for each template, by its number.
static NSString *const TextStylePanelTabs = @"StylePanelTabs";

static NSString *TextRememberedTab(NSInteger number) {
  NSDictionary *tabs = [NSUserDefaults.standardUserDefaults dictionaryForKey:TextStylePanelTabs];
  id title = tabs[[NSString stringWithFormat:@"%ld", (long)number]];
  return [title isKindOfClass:NSString.class] ? title : nil;
}

static void TextRememberTab(NSInteger number, NSString *title) {
  NSMutableDictionary *tabs = [[NSUserDefaults.standardUserDefaults dictionaryForKey:TextStylePanelTabs] mutableCopy] ?: [NSMutableDictionary dictionary];
  tabs[[NSString stringWithFormat:@"%ld", (long)number]] = title;
  [NSUserDefaults.standardUserDefaults setObject:tabs forKey:TextStylePanelTabs];
}

static NSValue *TextRememberedPanelPlace(void) {
  NSArray *stored = [NSUserDefaults.standardUserDefaults arrayForKey:TextStylePanelPlace];
  if (stored.count != 2 || ![stored[0] isKindOfClass:NSNumber.class] || ![stored[1] isKindOfClass:NSNumber.class]) return nil;
  return [NSValue valueWithPoint:NSMakePoint([stored[0] doubleValue], [stored[1] doubleValue])];
}

@implementation TextStyleRow {
  __weak id<PROAPIAccessing> _apiManager;
  __weak KFInspectorClock *_clock;
  NSInteger _number;
  // The look as last shown, Style slots applied, to show it again only when it
  // changes.
  NSString *_lookJSON;
  // Freeing slots whose keyframes were removed is under way, and whether the
  // slots have followed the look since this row was made.
  BOOL _releasing, _followed;
}

- (instancetype)initWithAPIManager:(id<PROAPIAccessing>)apiManager clock:(KFInspectorClock *)clock {
  if (!(self = [super initWithLabel:@"Style" symbolName:@"paintpalette" panelSize:TextStylePanelSize])) return nil;
  _apiManager = apiManager;
  _clock = clock;
  self.rememberedTopLeft = ^NSValue * {
    return TextRememberedPanelPlace();
  };
  self.onPanelMoved = ^(NSPoint topLeft) {
    [NSUserDefaults.standardUserDefaults setObject:@[ @(topLeft.x), @(topLeft.y) ] forKey:TextStylePanelPlace];
  };
  __weak TextStyleRow *weakSelf = self;
  self.onPanelOpen = ^(ICFloatingPanel *__unused panel) {
    TextStyleRow *row = weakSelf;
    [row showTemplateName];
    [row->_clock refreshNow];
  };
  _stylePanel = [[TextStylePanel alloc] initWithFrame:NSMakeRect(0, 0, TextStylePanelSize.width, TextStylePanelSize.height)];
  _stylePanel.onEdit = ^(NSUInteger layerIndex, SSParameter *parameter, simd_float4 value) {
    [weakSelf write:value toParameter:parameter ofLayer:layerIndex];
  };
  _stylePanel.onKeyframe = ^(NSUInteger layerIndex, SSParameter *parameter, ICKeyframePart part) {
    TextStyleRow *row = weakSelf;
    if (part == ICKeyframePartDiamond) [row keyframe:parameter ofLayer:layerIndex];
    else [row step:part == ICKeyframePartNext toKeyframeOf:TextStyleControlKey(layerIndex, parameter.name) tries:0];
  };
  _stylePanel.onPreferredHeight = ^(CGFloat height) {
    [weakSelf.panel setBodyHeight:height];
  };
  _stylePanel.onSelectGroup = ^(NSString *title) {
    TextStyleRow *row = weakSelf;
    if (row) TextRememberTab(row->_number, title);
  };
  self.panel.bodyView = _stylePanel;
  // Once clicked, the panel has the keyboard, so the host's shortcuts for
  // these go to it from here.
  void (^command)(FxCommand) = ^(FxCommand which) {
    TextStyleRow *row = weakSelf;
    id<PROAPIAccessing> manager = row ? row->_apiManager : nil;
    if (manager) KFPerformHostCommand(manager, row, which);
  };
  self.panel.onUndo = ^{
    command(kFxCommand_Undo);
  };
  self.panel.onRedo = ^{
    command(kFxCommand_Redo);
  };
  self.panel.onTogglePlayback = ^{
    command(kFxCommand_TogglePlayback);
  };
  return self;
}

// A style made in the Creator and not saved has no template to name.
- (void)showTemplateName {
  TextTemplate *textTemplate = _number > 0 ? [[TextTemplateLibrary shared] templateWithNumber:_number] : nil;
  self.panel.panelTitle = textTemplate.name ?: @"Style";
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

// The value is set in the look as it stands now, so edits made meanwhile
// elsewhere, in the Creator or another panel, are kept. A keyframed control is
// set in its slot at the playhead instead, which the host keys there.
- (void)write:(simd_float4)value toParameter:(SSParameter *)parameter ofLayer:(NSUInteger)layerIndex {
  id<PROAPIAccessing> manager = _apiManager;
  if (!manager) return;
  KFHostEdit(manager, self, [self nameOf:parameter layer:layerIndex], ^BOOL(CMTime time) {
    id<FxParameterRetrievalAPI_v6> get = [manager apiForProtocol:@protocol(FxParameterRetrievalAPI_v6)];
    id<FxParameterSettingAPI_v5> set = [manager apiForProtocol:@protocol(FxParameterSettingAPI_v5)];
    NSString *key = TextStyleControlKey(layerIndex, parameter.name);
    UInt32 slot = TextStyleSlotHolding(manager, time, key);
    if (slot)
      return [set setCustomParameterValue:[TextStyleSlotValue valueWithControl:key value:value] toParameter:slot atTime:time];
    NSString *json = nil;
    if (![get getStringParameterValue:&json fromParameter:TextParameterLook]) return NO;
    TextLook *look = [TextLook lookWithJSONString:json];
    if (layerIndex >= look.layers.count) return NO;
    [look.layers[layerIndex] setValue:value forParameter:parameter];
    return [set setStringParameterValue:look.JSONString toParameter:TextParameterLook];
  });
  [_clock refreshNow];
}

// A control's name as its slot and undo step show it: its layer's title and
// its own label.
- (NSString *)nameOf:(SSParameter *)parameter layer:(NSUInteger)layerIndex {
  NSString *title = layerIndex < _stylePanel.look.layers.count ? _stylePanel.look.layers[layerIndex].title : @"Style";
  return [NSString stringWithFormat:@"%@ %@", title, parameter.label];
}

// On a keyframe the diamond deletes it; otherwise it keys the control at the
// playhead with the value it shows there, claiming a slot if it has none.
- (void)keyframe:(SSParameter *)parameter ofLayer:(NSUInteger)layerIndex {
  id<PROAPIAccessing> manager = _apiManager;
  TextLook *shown = _stylePanel.look;
  if (!manager || layerIndex >= shown.layers.count) return;
  simd_float4 value = [shown.layers[layerIndex] valueForParameter:parameter];
  NSString *name = [self nameOf:parameter layer:layerIndex], *key = TextStyleControlKey(layerIndex, parameter.name);
  BOOL on = [self controlsFor:key].state == ICKeyframeStateOn;
  KFHostEdit(manager, self, [(on ? @"Delete Keyframe " : @"Keyframe ") stringByAppendingString:name], ^BOOL(CMTime time) {
    return on ? TextStyleSlotDeleteKeyframe(manager, time, key) : TextStyleSlotKeyframe(manager, time, key, name, value) != 0;
  });
  [_clock refreshNow];
}

- (ICKeyframeControls *)controlsFor:(NSString *)key {
  NSArray<ICKeyframeControls *> *all = _stylePanel.keyframeControls;
  NSUInteger index = 0;
  for (TextExposedGroup *group in TextExposedGroups(_stylePanel.look))
    for (SSParameter *parameter in group.parameters) {
      if ([TextStyleControlKey(group.layerIndex, parameter.name) isEqualToString:key]) return index < all.count ? all[index] : nil;
      ++index;
    }
  return nil;
}

// The host moves the playhead only to the clip's previous or next keyframe,
// of any parameter, so this steps that way until it reaches the control's
// nearest keyframe there, each step after the host has moved.
- (void)step:(BOOL)forward toKeyframeOf:(NSString *)key tries:(NSUInteger)tries {
  id<PROAPIAccessing> manager = _apiManager;
  __block BOOL arrived = YES;
  if (!manager || tries >= 64) return;
  KFInHostAction(manager, self, ^BOOL(CMTime time) {
    double now = CMTimeGetSeconds(time);
    for (NSNumber *at in TextStyleSlotsKeyframeTimes(manager, time)[key])
      if (forward ? at.doubleValue > now + 0.001 : at.doubleValue < now - 0.001) arrived = NO;
    return YES;
  });
  if (arrived) return;
  KFPerformHostCommand(manager, self, forward ? kFxCommand_NextKeyframe : kFxCommand_PreviousKeyframe);
  __weak TextStyleRow *weakSelf = self;
  // Stops once the playhead passes the control's last keyframe that way.
  dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 60 * NSEC_PER_MSEC), dispatch_get_main_queue(), ^{
    [weakSelf stepped:forward toKeyframeOf:key tries:tries + 1];
  });
}

// After a step, done once the playhead is on one of the control's keyframes.
- (void)stepped:(BOOL)forward toKeyframeOf:(NSString *)key tries:(NSUInteger)tries {
  id<PROAPIAccessing> manager = _apiManager;
  __block BOOL on = NO;
  if (!manager) return;
  KFInHostAction(manager, self, ^BOOL(CMTime time) {
    for (NSNumber *at in TextStyleSlotsKeyframeTimes(manager, time)[key])
      if (fabs(at.doubleValue - CMTimeGetSeconds(time)) < 0.001) on = YES;
    return YES;
  });
  if (on) [_clock refreshNow];
  else [self step:forward toKeyframeOf:key tries:tries];
}

- (void)refreshInspectorValuesInAction:(id<FxCustomParameterActionAPI_v4>)action {
  id<FxParameterRetrievalAPI_v6> get = [_apiManager apiForProtocol:@protocol(FxParameterRetrievalAPI_v6)];
  int number = 0;
  BOOL changed = [get getIntValue:&number fromParameter:TextParameterTemplate atTime:action.currentTime] && number != _number;
  if (changed) {
    _number = number;
    [self showTemplateName];
    _stylePanel.selectedGroup = TextRememberedTab(number);
  }
  // Slots follow the template, and are named again as a project opens.
  if (changed || !_followed) {
    _followed = YES;
    [self later:^(id<PROAPIAccessing> manager, CMTime time) {
      id<FxParameterRetrievalAPI_v6> reader = [manager apiForProtocol:@protocol(FxParameterRetrievalAPI_v6)];
      NSString *look = nil;
      if ([reader getStringParameterValue:&look fromParameter:TextParameterLook])
        TextStyleSlotsFollowLook(manager, time, [TextLook lookWithJSONString:look]);
    }];
  }
  [self releaseEmptySlots];
  // The look is read only while the panel shows it.
  if (!self.panel.showing) return;
  NSString *json = nil;
  if (![get getStringParameterValue:&json fromParameter:TextParameterLook]) return;
  // Keyframed controls show their slots' values at the playhead.
  TextLook *look = [TextLook lookWithJSONString:json];
  TextStyleSlotsApplyHeld(_apiManager, action.currentTime, look);
  [_stylePanel showKeyframeTimes:TextStyleSlotsKeyframeTimes(_apiManager, action.currentTime) at:CMTimeGetSeconds(action.currentTime)];
  NSString *shown = look.JSONString;
  if ([shown isEqualToString:_lookJSON]) return;
  _lookJSON = shown;
  [_stylePanel showLook:look];
}

// Writes found during a refresh run in an action of their own just after it,
// as a refresh may not write.
- (void)later:(void (^)(id<PROAPIAccessing> manager, CMTime time))body {
  __weak TextStyleRow *weakSelf = self;
  dispatch_async(dispatch_get_main_queue(), ^{
    TextStyleRow *row = weakSelf;
    id<PROAPIAccessing> manager = row ? row->_apiManager : nil;
    if (!manager) return;
    KFInHostAction(manager, row, ^BOOL(CMTime time) {
      body(manager, time);
      return YES;
    });
  });
}

// A claimed slot whose keyframes the user removed is freed. The slots' rows
// are zero points tall and may never refresh, so the Style row, always
// present, looks for them.
- (void)releaseEmptySlots {
  if (_releasing) return;
  NSMutableArray<NSNumber *> *empty = [NSMutableArray array];
  for (NSNumber *slot in TextStyleSlotsClaimed(_apiManager))
    if (TextStyleSlotLostKeyframes(_apiManager, slot.unsignedIntValue)) [empty addObject:slot];
  if (!empty.count) return;
  _releasing = YES;
  __weak TextStyleRow *weakSelf = self;
  [self later:^(id<PROAPIAccessing> manager, CMTime time) {
    for (NSNumber *slot in empty) TextStyleSlotRelease(manager, time, slot.unsignedIntValue);
    TextStyleRow *row = weakSelf;
    if (row) row->_releasing = NO;
  }];
}

@end
