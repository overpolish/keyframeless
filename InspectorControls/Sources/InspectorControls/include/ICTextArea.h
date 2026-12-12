/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#pragma once

#import <AppKit/AppKit.h>

NS_ASSUME_NONNULL_BEGIN

// A multi-line text field for the inspector, a fixed number of lines tall
// since a host sizes an inspector view once, scrolling and fading past them
// (ICFadingScrollView). It is styled like the value fields: the host's caret
// and selection colours, and the edit shortcuts the host's menu never passes
// to an inspector. The consumer styles the text it shows, such as words set
// apart, and builds the menu a right-click opens.
@interface ICTextArea : NSView
- (instancetype)initWithVisibleLines:(CGFloat)lines;
@property(nonatomic, readonly) NSTextView *textView;
// The plain text, set without reporting.
@property(nonatomic, copy) NSString *string;
// Shows `text` as given, keeping the caret where it was; set without
// reporting. The consumer's styling, laid over the field's own font and
// colour.
- (void)showAttributedString:(NSAttributedString *)text;
// While the field is being typed in, a host refresh should leave it alone.
@property(nonatomic, readonly, getter=isEditing) BOOL editing;
// Each edit, with the text after it.
@property(nonatomic, copy, nullable) void (^onChange)(NSString *text);
// The menu a right-click opens, given the range it applies to: the
// selection when the click lands in it, else the word clicked. Nil opens none.
@property(nonatomic, copy, nullable) NSMenu *_Nullable (^menuProvider)(NSRange range);
@end

// The text attributes ICTextArea draws plain text in.
NSDictionary<NSAttributedStringKey, id> *ICTextAreaAttributes(void);

NS_ASSUME_NONNULL_END
