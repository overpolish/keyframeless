/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#pragma once

#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

// A clip's text with the words set in the template's accent, written inline
// in the Text parameter so the choice survives edits made anywhere, FCPXML
// from Steno included: `The *quick* fox` accents "quick". A backslash keeps
// the next character literal, so `\*` is an asterisk and `\\` a backslash;
// an asterisk left unclosed is literal too. Accents are held as whole words:
// a span that reaches into part of a word takes the whole word.
@interface TextMarkup : NSObject
+ (instancetype)markupWithString:(NSString *)string;
- (instancetype)initWithPlainText:(NSString *)plainText accentRanges:(NSArray<NSValue *> *)accentRanges;
// The text as drawn and edited, without the markup.
@property(nonatomic, readonly, copy) NSString *plainText;
// The accented words' ranges in `plainText`, in order, one per run of
// accented words.
@property(nonatomic, readonly, copy) NSArray<NSValue *> *accentRanges;
// The text with its markup, as the Text parameter holds it.
@property(nonatomic, readonly, copy) NSString *string;
// How many words `plainText` has, split as the layout splits them, and the
// words themselves, without the punctuation the layout gives them.
@property(nonatomic, readonly) NSUInteger wordCount;
@property(nonatomic, readonly, copy) NSArray<NSString *> *words;
- (BOOL)isAccentedAtIndex:(NSUInteger)index;
// Whether every word `range` touches is accented, so toggling would make
// them plain: the word at or just before `range` when it is empty.
- (BOOL)isAccentedThroughRange:(NSRange)range;
// The same choice carried to `plainText`, read as one change between the two
// texts' common start and common end: a word the change replaces part of
// reaches over what took its place; a word typed beside an accented one joins
// it only where nothing parts the two; a word the change removes whole is
// gone.
- (TextMarkup *)markupFollowingEditTo:(NSString *)plainText;
// The words `range` touches accented, or plain again when all of them
// already are.
- (TextMarkup *)markupTogglingAccentInRange:(NSRange)range;
// Every accent removed.
- (TextMarkup *)markupWithoutAccents;
@end

NS_ASSUME_NONNULL_END
