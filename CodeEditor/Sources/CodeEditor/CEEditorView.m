/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

// The editor's set-up, theme and debounce follow Legacy's KKCodeEditorView,
// trimmed to one section of GLSL.

#import "CEEditorView_Private.h"

#import "CETheme.h"

static const CGFloat CEGutterWidth = 36, CEErrorHeight = 24, CETabHeight = 28;
static const NSTimeInterval CEPause = 0.4;

@implementation CEEditorView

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
  _exports = [NSMutableArray array];
  _exportTitles = @[];
  _import = [self stripButtonTitled:@"" action:@selector(importClicked:)];
  _import.hidden = YES;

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
  _tabs.hidden = !_tabTitles.count && !_exportTitles.count && !_importTitle.length;
  CGFloat error = _errorBar.hidden ? 0 : CEErrorHeight, tabs = _tabs.hidden ? 0 : CETabHeight;
  NSRect bounds = self.bounds;
  CGFloat text = MAX(NSHeight(bounds) - error - tabs, 0);
  _tabs.frame = NSMakeRect(0, NSHeight(bounds) - tabs, NSWidth(bounds), tabs);
  CGFloat right = NSWidth(bounds) - 6;
  NSMutableArray<NSButton *> *strip = [_exports mutableCopy];
  if (_importTitle.length) [strip addObject:_import];
  for (NSButton *button in strip.reverseObjectEnumerator) {
    [button sizeToFit];
    NSSize size = button.frame.size;
    button.frame = NSMakeRect(right - size.width, NSHeight(bounds) - tabs + (tabs - size.height) / 2, size.width, size.height);
    right -= size.width + 4;
  }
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

- (NSArray<NSButton *> *)exportButtons {
  return [_exports copy];
}

- (void)setExportTitles:(NSArray<NSString *> *)exportTitles {
  _exportTitles = [exportTitles copy];
  for (NSButton *button in _exports) [button removeFromSuperview];
  [_exports removeAllObjects];
  for (NSString *title in _exportTitles) [_exports addObject:[self stripButtonTitled:title action:@selector(exportClicked:)]];
  [self layOut];
}

// A small button in the tab strip, kept under the completion list.
- (NSButton *)stripButtonTitled:(NSString *)title action:(SEL)action {
  NSButton *button = [NSButton buttonWithTitle:title target:self action:action];
  button.bezelStyle = NSBezelStyleAccessoryBarAction;
  button.controlSize = NSControlSizeSmall;
  button.font = [NSFont systemFontOfSize:11];
  if (_list) [self addSubview:button positioned:NSWindowBelow relativeTo:_list];
  else [self addSubview:button];
  return button;
}

- (NSButton *)importButton {
  return _import;
}

- (void)setImportTitle:(NSString *)importTitle {
  _importTitle = [importTitle copy];
  _import.title = _importTitle ?: @"";
  _import.hidden = !_importTitle.length;
  [self layOut];
}

- (void)importClicked:(NSButton *)sender {
  if (self.onImport) self.onImport([self.pasteboard stringForType:NSPasteboardTypeString]);
}

- (void)exportClicked:(NSButton *)sender {
  NSUInteger index = [_exports indexOfObjectIdenticalTo:sender];
  NSString *text = index != NSNotFound && self.exportText ? self.exportText(index) : nil;
  if (!text.length) return;
  [self.pasteboard clearContents];
  [self.pasteboard setString:text forType:NSPasteboardTypeString];
  sender.title = @"Copied";
  [self layOut];
  __weak CEEditorView *weakSelf = self;
  dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
    CEEditorView *editor = weakSelf;
    if (!editor || index >= editor->_exportTitles.count || [editor->_exports indexOfObjectIdenticalTo:sender] != index) return;
    sender.title = editor->_exportTitles[index];
    [editor layOut];
  });
}

- (NSPasteboard *)pasteboard {
  return _text.pasteboard;
}

- (void)setPasteboard:(NSPasteboard *)pasteboard {
  _text.pasteboard = pasteboard;
}

- (void)setOnPaste:(BOOL (^)(NSString *))onPaste {
  _onPaste = [onPaste copy];
  _text.pasteHandler = _onPaste;
}

- (void)setTabTitles:(NSArray<NSString *> *)tabTitles {
  _tabTitles = [tabTitles copy];
  _tabs.titles = _tabTitles;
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

@end
