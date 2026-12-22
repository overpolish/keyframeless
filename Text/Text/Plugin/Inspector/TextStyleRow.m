/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#import "TextStyleRow_Private.h"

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
  NSInteger _number;
  // The look as last shown, Style slots applied, to show it again only when it
  // changes.
  NSString *_lookJSON;
  // Whether the slots have followed the look since this row was made.
  BOOL _followed;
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
    else [row step:part == ICKeyframePartNext toKeyframeOf:TextStyleControlKey(layerIndex, parameter.name)];
  };
  _stylePanel.onKeyposeChoice = ^(NSUInteger layerIndex, SSParameter *parameter, double seconds, NSString *undoName,
                                   KFPose *_Nullable (^change)(KFPose *)) {
    [weakSelf changeKeyposeOf:parameter ofLayer:layerIndex at:seconds named:undoName change:change];
  };
  _stylePanel.onDeleteKeypose = ^(NSUInteger layerIndex, SSParameter *parameter, double seconds) {
    [weakSelf deleteKeyposeOf:parameter ofLayer:layerIndex at:seconds];
  };
  _stylePanel.onMoveKeypose = ^(NSUInteger layerIndex, SSParameter *parameter, double from, double to) {
    [weakSelf moveKeyposeOf:parameter ofLayer:layerIndex from:from to:to];
  };
  _stylePanel.onSeek = ^(double seconds) {
    [weakSelf seekTo:seconds];
  };
  _stylePanel.onPreferredSize = ^(NSSize size, BOOL animated) {
    [weakSelf.panel setBodySize:size animated:animated];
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
// elsewhere, in the Creator or another panel, are kept; Size is set in Text's
// Size parameter. A keyframed control is set in its slot at the playhead
// instead, which the host keys there.
- (void)write:(simd_float4)value toParameter:(SSParameter *)parameter ofLayer:(NSUInteger)layerIndex {
  id<PROAPIAccessing> manager = _apiManager;
  if (!manager) return;
  KFHostEdit(manager, self, [self nameOf:parameter layer:layerIndex], ^BOOL(CMTime time) {
    id<FxParameterRetrievalAPI_v6> get = [manager apiForProtocol:@protocol(FxParameterRetrievalAPI_v6)];
    id<FxParameterSettingAPI_v5> set = [manager apiForProtocol:@protocol(FxParameterSettingAPI_v5)];
    KFSlotControl *control = TextStyleSlotControl(self.stylePanel.look, layerIndex, parameter);
    if (KFSlotHolding(manager, control.key)) return KFSlotKey(manager, time, control, TextStyleSlotValues(control, value)) != 0;
    if (layerIndex == TextStyleTextGroup) return [set setFloatValue:value.x toParameter:TextParameterSize atTime:time];
    NSString *json = nil;
    if (![get getStringParameterValue:&json fromParameter:TextParameterLook]) return NO;
    TextLook *look = [TextLook lookWithJSONString:json];
    if (layerIndex >= look.layers.count) return NO;
    [look.layers[layerIndex] setValue:value forParameter:parameter];
    return [set setStringParameterValue:look.JSONString toParameter:TextParameterLook];
  });
  [_clock refreshNow];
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
    [self later:^(id<PROAPIAccessing> manager, CMTime __unused time) {
      id<FxParameterRetrievalAPI_v6> reader = [manager apiForProtocol:@protocol(FxParameterRetrievalAPI_v6)];
      NSString *look = nil;
      if ([reader getStringParameterValue:&look fromParameter:TextParameterLook])
        TextStyleSlotsFollowLook(manager, [TextLook lookWithJSONString:look]);
    }];
  }
  [self releaseEmptySlots];
  // The look is read only while the panel shows it.
  if (!self.panel.showing) return;
  NSString *json = nil;
  if (![get getStringParameterValue:&json fromParameter:TextParameterLook]) return;
  // Keyframed controls show their slots' values at the playhead.
  double size = 0;
  if ([get getFloatValue:&size fromParameter:TextParameterSize atTime:action.currentTime])
    [_stylePanel showTextSize:TextStyleSlotsSize(_apiManager, action.currentTime, size)];
  TextLook *look = [TextLook lookWithJSONString:json];
  TextStyleSlotsApply(_apiManager, action.currentTime, look);
  id<FxTimingAPI_v4> timing = [_apiManager apiForProtocol:@protocol(FxTimingAPI_v4)];
  CMTime start = kCMTimeInvalid, duration = kCMTimeInvalid;
  [timing startTimeForEffect:&start];
  [timing durationTimeForEffect:&duration];
  if (CMTIME_IS_NUMERIC(start) && CMTIME_IS_NUMERIC(duration))
    [_stylePanel showClipFrom:CMTimeGetSeconds(start) to:CMTimeGetSeconds(start) + CMTimeGetSeconds(duration)];
  [_stylePanel showKeyframes:KFSlotsKeyposes(_apiManager)
                          at:CMTimeGetSeconds(action.currentTime)
                       frame:KFSlotsFrame(_apiManager)];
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

@end
