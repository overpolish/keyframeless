/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#import "ICTextArea.h"

#import "ICFadingScrollView.h"
#import "ICValueFieldEditor.h"
#import "InspectorTokens.h"

static const CGFloat ICTextAreaInset = 4;

static NSFont *ICTextAreaFont(void) {
  return [NSFont systemFontOfSize:12];
}

NSDictionary<NSAttributedStringKey, id> *ICTextAreaAttributes(void) {
  return @{NSFontAttributeName : ICTextAreaFont(), NSForegroundColorAttributeName : ICInspectorTokens.valueColor};
}

@class ICTextArea;

// The field's text view: it hands right-clicks and edit shortcuts to the
// area, and tells it when typing starts and stops.
@interface ICTextAreaView : NSTextView
@property(nonatomic, weak) ICTextArea *area;
@end

@interface ICTextArea () <NSTextViewDelegate>
- (NSMenu *)menuForTextView:(NSTextView *)textView event:(NSEvent *)event;
@property(nonatomic, readwrite, getter=isEditing) BOOL editing;
@end

@implementation ICTextAreaView

- (NSMenu *)menuForEvent:(NSEvent *)event {
  return [self.area menuForTextView:self event:event];
}

- (BOOL)performKeyEquivalent:(NSEvent *)event {
  if (self.window.firstResponder == self && ICHandleEditMenuKeyEquivalent(self, event)) return YES;
  return [super performKeyEquivalent:event];
}

- (BOOL)becomeFirstResponder {
  if (![super becomeFirstResponder]) return NO;
  self.area.editing = YES;
  return YES;
}

- (BOOL)resignFirstResponder {
  if (![super resignFirstResponder]) return NO;
  self.area.editing = NO;
  return YES;
}

@end

@implementation ICTextArea {
  ICFadingScrollView *_scroll;
  BOOL _showing;
}

- (instancetype)initWithVisibleLines:(CGFloat)lines {
  CGFloat line = ceil(ICTextAreaFont().ascender - ICTextAreaFont().descender + ICTextAreaFont().leading);
  NSRect frame = NSMakeRect(0, 0, 200, ceil(lines * line) + 2 * ICTextAreaInset);
  if (!(self = [super initWithFrame:frame])) return nil;
  self.wantsLayer = YES;
  self.layer.cornerRadius = 4;
  self.layer.backgroundColor = [NSColor colorWithWhite:0.11 alpha:1].CGColor;
  _scroll = [[ICFadingScrollView alloc] initWithFrame:self.bounds];
  _scroll.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable;
  ICTextAreaView *text = [[ICTextAreaView alloc] initWithFrame:self.bounds];
  text.area = self;
  text.delegate = self;
  text.drawsBackground = NO;
  text.richText = NO;
  text.font = ICTextAreaFont();
  text.textColor = ICInspectorTokens.valueColor;
  text.typingAttributes = ICTextAreaAttributes();
  text.textContainerInset = NSMakeSize(ICTextAreaInset - 4, ICTextAreaInset);
  text.automaticQuoteSubstitutionEnabled = NO;
  text.automaticDashSubstitutionEnabled = NO;
  text.automaticTextReplacementEnabled = NO;
  text.verticallyResizable = YES;
  text.autoresizingMask = NSViewWidthSizable;
  text.textContainer.widthTracksTextView = YES;
  text.focusRingType = NSFocusRingTypeNone;
  ICStyleFieldEditorAccent(text);
  _textView = text;
  _scroll.documentView = text;
  [self addSubview:_scroll];
  return self;
}

- (NSString *)string {
  return _textView.string;
}

- (void)setString:(NSString *)string {
  [self showAttributedString:[[NSAttributedString alloc] initWithString:string attributes:ICTextAreaAttributes()]];
}

- (void)showAttributedString:(NSAttributedString *)text {
  NSRange selection = _textView.selectedRange;
  _showing = YES;
  NSMutableAttributedString *shown = [[NSMutableAttributedString alloc] initWithString:text.string
                                                                            attributes:ICTextAreaAttributes()];
  [text enumerateAttributesInRange:NSMakeRange(0, text.length)
                           options:0
                        usingBlock:^(NSDictionary<NSAttributedStringKey, id> *attributes, NSRange range,
                                     BOOL *__unused stop) {
                          [shown addAttributes:attributes range:range];
                        }];
  [_textView.textStorage setAttributedString:shown];
  _textView.selectedRange = NSMakeRange(MIN(selection.location, shown.length), 0);
  _showing = NO;
}

- (void)textDidChange:(NSNotification *)notification {
  if (_showing) return;
  if (self.onChange) self.onChange(_textView.string);
}

// A right-click applies to the selection when it lands in it, and otherwise
// to the word under it, which it selects so the menu's subject shows.
- (NSMenu *)menuForTextView:(NSTextView *)textView event:(NSEvent *)event {
  if (!self.menuProvider) return nil;
  NSPoint point = [textView convertPoint:event.locationInWindow fromView:nil];
  NSUInteger index = [textView characterIndexForInsertionAtPoint:point];
  NSRange selection = textView.selectedRange;
  if (!(selection.length && index >= selection.location && index <= NSMaxRange(selection))) {
    selection = [textView selectionRangeForProposedRange:NSMakeRange(MIN(index, textView.string.length), 0)
                                             granularity:NSSelectByWord];
    textView.selectedRange = selection;
  }
  return self.menuProvider(selection);
}

@end
