/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

// The editor's set-up, theme and debounce follow Legacy's KKCodeEditorView,
// trimmed to one section of GLSL.

#import "CEEditorView.h"

#import "CECompletionListView.h"
#import "CEGrammar.h"
#import "CEGutterView.h"
#import "CETabBar.h"
#import "CETextView.h"
#import "CETheme.h"

static const CGFloat CEGutterWidth = 36, CEErrorHeight = 24, CETabHeight = 28;
static const NSTimeInterval CEPause = 0.4;
static const NSUInteger CECompletionLimit = 8;

@interface CEEditorView () <NSTextViewDelegate, NSTextStorageDelegate>
@end

@implementation CEEditorView {
  CETextView *_text;
  NSScrollView *_scroll;
  CEGutterView *_gutter;
  NSView *_errorBar;
  NSTextField *_errorLabel;
  CECompletionListView *_list;
  CETabBar *_tabs;
  CEGrammar *_grammar;
  NSTimer *_pause;
  NSRange _word;
}

- (instancetype)initWithFrame:(NSRect)frame {
  if (!(self = [super initWithFrame:frame])) return nil;
  self.appearance = [NSAppearance appearanceNamed:NSAppearanceNameDarkAqua];
  self.wantsLayer = YES;
  self.layer.backgroundColor = CEBackground().CGColor;
  self.layer.borderColor = CEBorder().CGColor;
  self.layer.borderWidth = 1;
  self.layer.cornerRadius = 6;
  self.layer.masksToBounds = YES;
  _grammar = [[CEGrammar alloc] init];
  _completions = @[];
  _names = [NSSet set];
  _word = NSMakeRange(NSNotFound, 0);

  _scroll = [[NSScrollView alloc] initWithFrame:NSZeroRect];
  _scroll.hasVerticalScroller = _scroll.hasHorizontalScroller = YES;
  _scroll.drawsBackground = NO;
  _text = [[CETextView alloc] initWithFrame:NSZeroRect];
  _text.delegate = self;
  _text.textStorage.delegate = self;
  _text.font = [NSFont monospacedSystemFontOfSize:12 weight:NSFontWeightRegular];
  _text.richText = NO;
  _text.drawsBackground = NO;
  _text.automaticQuoteSubstitutionEnabled = _text.automaticDashSubstitutionEnabled = NO;
  _text.automaticTextReplacementEnabled = _text.automaticSpellingCorrectionEnabled = NO;
  _text.continuousSpellCheckingEnabled = NO;
  _text.allowsUndo = YES;
  // Lines run on past the edge rather than wrapping.
  _text.horizontallyResizable = _text.verticallyResizable = YES;
  _text.maxSize = NSMakeSize(CGFLOAT_MAX, CGFLOAT_MAX);
  _text.textContainer.widthTracksTextView = NO;
  _text.textContainer.size = NSMakeSize(CGFLOAT_MAX, CGFLOAT_MAX);
  _text.textContainerInset = NSMakeSize(6, 6);
  _text.textColor = CEText();
  _text.typingAttributes = @{NSForegroundColorAttributeName : CEText(), NSFontAttributeName : _text.font};
  _text.insertionPointColor = CECaret();
  _text.selectedTextAttributes = @{NSBackgroundColorAttributeName : CESelection()};
  __weak CEEditorView *weakSelf = self;
  _text.keyHandler = ^BOOL(NSEvent *event) {
    return [weakSelf handleListKey:event];
  };
  _scroll.documentView = _text;
  _scroll.contentView.postsBoundsChangedNotifications = YES;
  [NSNotificationCenter.defaultCenter addObserver:self
                                         selector:@selector(scrolled:)
                                             name:NSViewBoundsDidChangeNotification
                                           object:_scroll.contentView];
  [self addSubview:_scroll];
  _gutter = [[CEGutterView alloc] initWithFrame:NSZeroRect];
  _gutter.textView = _text;
  [self addSubview:_gutter];

  _errorBar = [[NSView alloc] initWithFrame:NSZeroRect];
  _errorBar.wantsLayer = YES;
  _errorBar.layer.backgroundColor = CEColour(0x2d1214).CGColor;
  _errorBar.hidden = YES;
  _errorLabel = [NSTextField labelWithString:@""];
  _errorLabel.font = [NSFont monospacedSystemFontOfSize:11 weight:NSFontWeightMedium];
  _errorLabel.textColor = CEError();
  _errorLabel.lineBreakMode = NSLineBreakByTruncatingTail;
  _errorLabel.selectable = YES;
  [_errorBar addSubview:_errorLabel];
  [self addSubview:_errorBar];

  _tabs = [[CETabBar alloc] initWithFrame:NSZeroRect];
  _tabs.hidden = YES;
  _tabs.onSelect = ^(NSUInteger index) {
    [weakSelf selectTab:index];
  };
  [self addSubview:_tabs];
  _tabTitles = @[];

  _list = [[CECompletionListView alloc] initWithFrame:NSZeroRect];
  _list.hidden = YES;
  _list.onAccept = ^(CECompletion *completion) {
    [weakSelf accept:completion];
  };
  [self addSubview:_list];
  [self layOut];
  return self;
}

- (void)dealloc {
  [NSNotificationCenter.defaultCenter removeObserver:self];
  [_pause invalidate];
}

- (void)setFrameSize:(NSSize)size {
  [super setFrameSize:size];
  [self layOut];
}

- (void)layOut {
  CGFloat error = _errorBar.hidden ? 0 : CEErrorHeight, tabs = _tabs.hidden ? 0 : CETabHeight;
  NSRect bounds = self.bounds;
  CGFloat text = MAX(NSHeight(bounds) - error - tabs, 0);
  _tabs.frame = NSMakeRect(0, NSHeight(bounds) - tabs, NSWidth(bounds), tabs);
  _errorBar.frame = NSMakeRect(0, 0, NSWidth(bounds), error);
  _errorLabel.frame = NSMakeRect(8, 4, MAX(NSWidth(bounds) - 16, 0), 16);
  _gutter.frame = NSMakeRect(0, error, CEGutterWidth, text);
  _scroll.frame = NSMakeRect(CEGutterWidth, error, MAX(NSWidth(bounds) - CEGutterWidth, 0), text);
  // The text view is at least as big as what shows, so short code starts at
  // the left edge rather than wherever an empty view's frame left it.
  _text.minSize = _scroll.contentSize;
  [_text sizeToFit];
  _gutter.needsDisplay = YES;
}

- (void)setTabTitles:(NSArray<NSString *> *)tabTitles {
  _tabTitles = [tabTitles copy];
  _tabs.titles = _tabTitles;
  _tabs.hidden = !_tabTitles.count;
  if (_selectedTab >= _tabTitles.count) _selectedTab = 0;
  _tabs.selected = _selectedTab;
  [self layOut];
}

- (void)setSelectedTab:(NSUInteger)selectedTab {
  _selectedTab = selectedTab;
  _tabs.selected = selectedTab;
}

- (void)selectTab:(NSUInteger)index {
  if (index >= self.tabTitles.count) return;
  // An edit waiting for typing to pause belongs to the section it was made in.
  if (_pause.valid) {
    [_pause invalidate];
    _pause = nil;
    if (self.onChange) self.onChange(self.text);
  }
  self.selectedTab = index;
  if (self.onSelectTab) self.onSelectTab(index);
}

- (NSTextView *)textView {
  return _text;
}

- (NSString *)text {
  return _text.string;
}

- (void)setText:(NSString *)text {
  [_pause invalidate];
  _pause = nil;
  _text.string = text ?: @"";
  [_text.undoManager removeAllActions];
  _text.selectedRange = NSMakeRange(0, 0);
  [_scroll.contentView scrollToPoint:NSZeroPoint];
  [_scroll reflectScrolledClipView:_scroll.contentView];
  [self hideList];
}

- (void)setNames:(NSSet<NSString *> *)names {
  _names = [names copy];
  _grammar.names = _names;
  [_grammar colourStorage:_text.textStorage errorLine:_errorLine];
}

- (void)setDirectiveKinds:(NSSet<NSString *> *)directiveKinds {
  _directiveKinds = [directiveKinds copy];
  _grammar.directiveKinds = _directiveKinds;
  [_grammar colourStorage:_text.textStorage errorLine:_errorLine];
}

- (void)showError:(NSString *)message line:(NSInteger)line {
  _errorMessage = [message copy];
  _errorLine = message ? MAX(line, 0) : 0;
  // The line is named too, since it may be scrolled out of sight.
  _errorLabel.stringValue = !message ? @"" : _errorLine ? [NSString stringWithFormat:@"Line %ld: %@", (long)_errorLine, message] : message;
  _errorLabel.toolTip = message;
  _errorBar.hidden = !message;
  _gutter.errorLine = _errorLine;
  [_grammar colourStorage:_text.textStorage errorLine:_errorLine];
  [self layOut];
}

- (void)scrolled:(NSNotification *)note {
  _gutter.needsDisplay = YES;
}

- (void)textStorage:(NSTextStorage *)storage
    didProcessEditing:(NSTextStorageEditActions)actions
                range:(NSRange)range
       changeInLength:(NSInteger)delta {
  if (!(actions & NSTextStorageEditedCharacters)) return;
  // Colouring changes attributes only, so it runs after this edit settles.
  dispatch_async(dispatch_get_main_queue(), ^{
    [self->_grammar colourStorage:storage errorLine:self->_errorLine];
    self->_gutter.needsDisplay = YES;
  });
}

- (void)textDidChange:(NSNotification *)notification {
  [_pause invalidate];
  __weak CEEditorView *weakSelf = self;
  _pause = [NSTimer scheduledTimerWithTimeInterval:CEPause
                                           repeats:NO
                                             block:^(NSTimer *__unused timer) {
                                               CEEditorView *editor = weakSelf;
                                               if (editor.onChange) editor.onChange(editor.text);
                                             }];
  [self updateList];
}

// The word at the caret: letters, digits and underscores, with a directive's
// leading `#`.
- (NSRange)wordAtCaret {
  NSString *string = _text.string;
  NSUInteger caret = _text.selectedRange.location, start = caret;
  if (_text.selectedRange.length || caret > string.length) return NSMakeRange(NSNotFound, 0);
  NSMutableCharacterSet *letters = [NSMutableCharacterSet alphanumericCharacterSet];
  [letters addCharactersInString:@"_"];
  while (start > 0 && [letters characterIsMember:[string characterAtIndex:start - 1]]) --start;
  if (start > 0 && [string characterAtIndex:start - 1] == '#') --start;
  return NSMakeRange(start, caret - start);
}

- (void)updateList {
  _word = [self wordAtCaret];
  NSString *prefix = _word.location == NSNotFound ? @"" : [_text.string substringWithRange:_word];
  NSArray<CECompletion *> *matches = CECompletionsMatching(self.completions, prefix, CECompletionLimit);
  if (!matches.count) {
    [self hideList];
    return;
  }
  _list.completions = matches;
  NSRange glyphs = [_text.layoutManager glyphRangeForCharacterRange:NSMakeRange(_word.location, 0) actualCharacterRange:NULL];
  NSRect caret = [_text.layoutManager boundingRectForGlyphRange:NSMakeRange(glyphs.location, 0) inTextContainer:_text.textContainer];
  NSPoint origin = [_text convertPoint:NSMakePoint(NSMinX(caret) + _text.textContainerInset.width,
                                                   NSMaxY(caret) + _text.textContainerInset.height + 2)
                                toView:self];
  NSSize size = _list.fittingSize;
  CGFloat x = MIN(MAX(origin.x, 4), MAX(NSWidth(self.bounds) - size.width - 4, 4));
  CGFloat y = origin.y - size.height;
  if (y < 4) y = origin.y + 20;
  _list.frame = NSMakeRect(x, y, size.width, size.height);
  _list.hidden = NO;
}

- (void)hideList {
  _list.hidden = YES;
  _list.completions = @[];
}

- (NSArray<CECompletion *> *)shownCompletions {
  return _list.hidden ? @[] : _list.completions;
}

- (BOOL)handleListKey:(NSEvent *)event {
  if (_list.hidden) return NO;
  NSUInteger count = _list.completions.count;
  switch (event.keyCode) {
  case 125: // down
    _list.selected = (_list.selected + 1) % count;
    return YES;
  case 126: // up
    _list.selected = (_list.selected + count - 1) % count;
    return YES;
  case 36: // return
  case 48: // tab
    [self accept:_list.completions[_list.selected]];
    return YES;
  case 53: // escape
    [self hideList];
    return YES;
  }
  return NO;
}

- (void)accept:(CECompletion *)completion {
  NSRange word = [self wordAtCaret];
  if (word.location != NSNotFound) [_text insertText:completion.insert replacementRange:word];
  [self hideList];
}

@end
