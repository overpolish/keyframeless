/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#import "TextStyleRow.h"

#import "TextParameters.h"
#import "TextTemplate.h"

// Where the panel was left, its top-left corner in screen space, for every
// clip and every launch.
static NSString *const TextStylePanelPlace = @"StylePanelTopLeft";

static NSValue *TextRememberedPanelPlace(void) {
  NSArray *stored = [NSUserDefaults.standardUserDefaults arrayForKey:TextStylePanelPlace];
  if (stored.count != 2 || ![stored[0] isKindOfClass:NSNumber.class] || ![stored[1] isKindOfClass:NSNumber.class]) return nil;
  return [NSValue valueWithPoint:NSMakePoint([stored[0] doubleValue], [stored[1] doubleValue])];
}

@implementation TextStyleRow {
  __weak id<PROAPIAccessing> _apiManager;
  __weak KFInspectorClock *_clock;
  NSInteger _number;
}

- (instancetype)initWithAPIManager:(id<PROAPIAccessing>)apiManager clock:(KFInspectorClock *)clock {
  if (!(self = [super initWithLabel:@"Style" symbolName:@"paintpalette" panelSize:NSMakeSize(320, 420)])) return nil;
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
    [weakSelf showTemplateName];
  };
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

- (void)refreshInspectorValuesInAction:(id<FxCustomParameterActionAPI_v4>)action {
  id<FxParameterRetrievalAPI_v6> get = [_apiManager apiForProtocol:@protocol(FxParameterRetrievalAPI_v6)];
  int number = 0;
  if (![get getIntValue:&number fromParameter:TextParameterTemplate atTime:action.currentTime] || number == _number) return;
  _number = number;
  [self showTemplateName];
}

- (NSView *)inspectorRefreshView {
  return self;
}

@end
