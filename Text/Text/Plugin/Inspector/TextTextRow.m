/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#import "TextTextRow.h"

@import InspectorControls;

#import "TextLookJSON.h"
#import "TextMarkup.h"
#import "TextParameters.h"

static const CGFloat TextRowVisibleLines = 3, TextRowVerticalInset = 3;

@implementation TextTextRow {
  __weak id<PROAPIAccessing> _apiManager;
  __weak KFInspectorClock *_clock;
  ICTextArea *_area;
  TextMarkup *_markup;
  TextLook *_look;
  // The word count Said Word's slider was last fitted to.
  NSUInteger _fittedWords;
  // Whether Said Word was last set enabled, once it has been set at all.
  BOOL _saidWordShown, _saidWordEnabled;
}

- (instancetype)initWithAPIManager:(id<PROAPIAccessing>)apiManager clock:(KFInspectorClock *)clock {
  ICTextArea *area = [[ICTextArea alloc] initWithVisibleLines:TextRowVisibleLines];
  CGFloat height = NSHeight(area.frame) + 2 * TextRowVerticalInset;
  if (!(self = [super initWithFrame:NSMakeRect(0, 0, 320, height)])) return nil;
  _apiManager = apiManager;
  _clock = clock;
  _markup = [TextMarkup markupWithString:@""];
  _look = [TextLook plain];
  _fittedWords = NSNotFound;
  self.autoresizingMask = NSViewWidthSizable;
  NSTextField *label = [NSTextField labelWithString:@"Text"];
  label.font = ICInspectorTokens.labelFont;
  label.textColor = ICInspectorTokens.labelColor;
  label.frame = NSMakeRect(ICInspectorLabelInset, height - TextRowVerticalInset - ICInspectorTextHeight - 2, 80,
                           ICInspectorTextHeight);
  label.autoresizingMask = NSViewMinYMargin;
  [self addSubview:label];
  _area = area;
  __weak TextTextRow *weakSelf = self;
  _area.onChange = ^(NSString *text) {
    [weakSelf typed:text];
  };
  _area.menuProvider = ^NSMenu *(NSRange range) {
    return [weakSelf menuForRange:range];
  };
  [self addSubview:_area];
  [self layOut];
  return self;
}

- (void)setFrameSize:(NSSize)size {
  [super setFrameSize:size];
  [self layOut];
}

- (void)layOut {
  CGFloat x = ICInspectorLabelColumnWidth(NSWidth(self.bounds), 180);
  _area.frame = NSMakeRect(x, TextRowVerticalInset, MAX(NSWidth(self.bounds) - ICInspectorTrailingInset - x, 0),
                           NSHeight(_area.frame));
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
  NSString *text = nil, *look = nil;
  if (![get getStringParameterValue:&text fromParameter:TextParameterString]) return;
  [get getStringParameterValue:&look fromParameter:TextParameterLook];
  [self fitSaidWordTo:[TextMarkup markupWithString:text ?: @""].wordCount];
  TextLook *read = [TextLook lookWithJSONString:look];
  BOOL wordByWord = read.words.reveal;
  [get getBoolValue:&wordByWord fromParameter:TextParameterWordByWord atTime:action.currentTime];
  [self enableSaidWord:[read lookRevealingWords:wordByWord].followsSpeech];
  BOOL changed = ![text ?: @"" isEqualToString:_markup.string] || (read.accent != nil) != (_look.accent != nil) ||
                 read.accent.coloured != _look.accent.coloured;
  _look = read;
  if (_area.editing || !changed) return;
  _markup = [TextMarkup markupWithString:text ?: @""];
  [self show];
}

// Said Word's slider runs from 0 to one past the last word, which clears the
// marks. The row sees every change to the text while the inspector shows it,
// typed, undone, applied from the Creator or imported, and the slider only
// matters then. Only the slider's range changes: the parameter's own limit
// stays high so no keyframed value is clamped when words are taken out.
- (void)fitSaidWordTo:(NSUInteger)words {
  if (words == _fittedWords) return;
  id<FxDynamicParameterAPI_v3> dynamic = [_apiManager apiForProtocol:@protocol(FxDynamicParameterAPI_v3)];
  if (dynamic && ![dynamic setParameter:TextParameterWord
                             intMinimum:0
                                maximum:TextSaidWordMaximum
                          sliderMinimum:0
                          sliderMaximum:(int)words + 1])
    _fittedWords = words;
}

// Said Word is dimmed while the clip's look ignores which word is said: Word
// by Word off and nothing in the template marking the said word.
- (void)enableSaidWord:(BOOL)follows {
  if (_saidWordShown && _saidWordEnabled == follows) return;
  id<FxParameterSettingAPI_v5> set = [_apiManager apiForProtocol:@protocol(FxParameterSettingAPI_v5)];
  if (![set setParameterFlags:follows ? kFxParameterFlag_DEFAULT : kFxParameterFlag_DISABLED toParameter:TextParameterWord])
    return;
  _saidWordShown = YES;
  _saidWordEnabled = follows;
}

- (NSView *)inspectorRefreshView {
  return self;
}

// Accented words show in the accent's colour where it has one, else the
// host's accent, so they stand out in the field whatever the template.
- (void)show {
  NSMutableAttributedString *shown = [[NSMutableAttributedString alloc] initWithString:_markup.plainText];
  TextAccent *accent = _look.accent;
  NSColor *colour = accent.coloured ? [NSColor colorWithSRGBRed:accent.colour.red
                                                          green:accent.colour.green
                                                           blue:accent.colour.blue
                                                          alpha:1]
                                    : ICInspectorTokens.accentMatchingHost;
  NSFont *bold = [NSFont systemFontOfSize:12 weight:NSFontWeightSemibold];
  for (NSValue *range in _markup.accentRanges)
    [shown addAttributes:@{NSForegroundColorAttributeName : colour, NSFontAttributeName : bold} range:range.rangeValue];
  [_area showAttributedString:shown];
}

- (BOOL)writeMarkup:(TextMarkup *)markup undoName:(NSString *)undoName {
  id<PROAPIAccessing> manager = _apiManager;
  NSString *string = markup.string;
  BOOL written = manager && KFHostEdit(manager, self, undoName, ^BOOL(CMTime time) {
    id<FxParameterSettingAPI_v5> set = [manager apiForProtocol:@protocol(FxParameterSettingAPI_v5)];
    return [set setStringParameterValue:string toParameter:TextParameterString];
  });
  if (written) _markup = markup;
  return written;
}

- (void)typed:(NSString *)text {
  TextMarkup *edited = [_markup markupFollowingEditTo:text];
  BOOL accentsMoved = ![edited.accentRanges isEqualToArray:_markup.accentRanges];
  if ([self writeMarkup:edited undoName:@"Typing"] && accentsMoved) [self show];
}

- (NSMenu *)menuForRange:(NSRange)range {
  NSMenu *menu = [[NSMenu alloc] initWithTitle:@""];
  BOOL canAccent = _look.accent != nil;
  BOOL removing = [_markup isAccentedThroughRange:range];
  NSMenuItem *accent = [menu addItemWithTitle:removing ? @"Remove Accent" : @"Accent"
                                       action:canAccent ? @selector(toggleAccent:) : nil
                                keyEquivalent:@""];
  accent.target = self;
  accent.representedObject = [NSValue valueWithRange:range];
  if (!canAccent) accent.toolTip = @"This template sets no words apart.";
  NSMenuItem *clear = [menu addItemWithTitle:@"Clear Accents"
                                      action:_markup.accentRanges.count ? @selector(clearAccents:) : nil
                               keyEquivalent:@""];
  clear.target = self;
  return menu;
}

- (void)toggleAccent:(NSMenuItem *)item {
  if ([self writeMarkup:[_markup markupTogglingAccentInRange:[item.representedObject rangeValue]] undoName:@"Accent"])
    [self show];
}

- (void)clearAccents:(id)sender {
  if ([self writeMarkup:[_markup markupWithoutAccents] undoName:@"Clear Accents"]) [self show];
}

@end
