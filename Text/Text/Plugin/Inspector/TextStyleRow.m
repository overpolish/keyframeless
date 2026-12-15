/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#import "TextStyleRow.h"

#import "TextLookJSON.h"
#import "TextParameters.h"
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
  // The Look parameter as last shown, to read the look again only when it
  // changes.
  NSString *_lookJSON;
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
// elsewhere, in the Creator or another panel, are kept.
- (void)write:(simd_float4)value toParameter:(SSParameter *)parameter ofLayer:(NSUInteger)layerIndex {
  id<PROAPIAccessing> manager = _apiManager;
  if (!manager) return;
  NSString *title = layerIndex < _stylePanel.look.layers.count ? _stylePanel.look.layers[layerIndex].title : @"Style";
  KFHostEdit(manager, self, [NSString stringWithFormat:@"%@ %@", title, parameter.label], ^BOOL(CMTime __unused time) {
    id<FxParameterRetrievalAPI_v6> get = [manager apiForProtocol:@protocol(FxParameterRetrievalAPI_v6)];
    id<FxParameterSettingAPI_v5> set = [manager apiForProtocol:@protocol(FxParameterSettingAPI_v5)];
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
  if ([get getIntValue:&number fromParameter:TextParameterTemplate atTime:action.currentTime] && number != _number) {
    _number = number;
    [self showTemplateName];
    _stylePanel.selectedGroup = TextRememberedTab(number);
  }
  // The look is read only while the panel shows it.
  if (!self.panel.showing) return;
  NSString *json = nil;
  if (![get getStringParameterValue:&json fromParameter:TextParameterLook] || [json isEqualToString:_lookJSON]) return;
  _lookJSON = json;
  [_stylePanel showLook:[TextLook lookWithJSONString:json]];
}

- (NSView *)inspectorRefreshView {
  return self;
}

@end
