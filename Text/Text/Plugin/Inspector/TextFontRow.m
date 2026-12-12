/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#import "TextFontRow.h"

#import "TextParameters.h"
#import "TextTemplate.h"

@implementation TextFontRow {
  __weak id<PROAPIAccessing> _apiManager;
  __weak KFInspectorClock *_clock;
  NSArray<NSString *> *_families;
}

- (instancetype)initWithAPIManager:(id<PROAPIAccessing>)apiManager clock:(KFInspectorClock *)clock {
  if (!(self = [super initWithLabel:@"Font" catalog:ICFontCatalog.installed])) return nil;
  _apiManager = apiManager;
  _clock = clock;
  self.enabled = NO;
  __weak TextFontRow *weakSelf = self;
  self.onFontChange = ^(NSString *postScriptName) {
    [weakSelf writeFontName:postScriptName];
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
  if (self.interacting) return;
  id<FxParameterRetrievalAPI_v6> get = [_apiManager apiForProtocol:@protocol(FxParameterRetrievalAPI_v6)];
  NSString *name = nil;
  BOOL read = [get getStringParameterValue:&name fromParameter:TextParameterFontName];
  int number = 0;
  if ([get getIntValue:&number fromParameter:TextParameterTemplate atTime:action.currentTime])
    [self offerFontsOf:[self.templateLibrary templateWithNumber:number]];
  self.enabled = read;
  if (read) self.fontName = name.length ? name : TextDefaultFontName;
}

- (TextTemplateLibrary *)templateLibrary {
  return _templateLibrary ?: [TextTemplateLibrary shared];
}

// A template may limit the fonts it offers, such as to those that write well
// with a pen; the menus then list only those.
- (void)offerFontsOf:(TextTemplate *)textTemplate {
  NSArray<NSString *> *families = textTemplate.fontFamilies;
  if (families == _families || [families isEqualToArray:_families]) return;
  _families = [families copy];
  self.catalog = families ? [ICFontCatalog.installed catalogOfFamilies:families] : ICFontCatalog.installed;
}

- (NSView *)inspectorRefreshView {
  return self;
}

- (void)writeFontName:(NSString *)postScriptName {
  id<PROAPIAccessing> manager = _apiManager;
  BOOL written = manager && KFHostEdit(manager, self, @"Change Font", ^BOOL(CMTime time) {
    id<FxParameterSettingAPI_v5> set = [manager apiForProtocol:@protocol(FxParameterSettingAPI_v5)];
    return [set setStringParameterValue:postScriptName toParameter:TextParameterFontName];
  });
  // A refused write leaves the stored face on show rather than the pick.
  if (!written) [_clock refreshNow];
}

@end
