/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#pragma once

#import "TextLayout.h"

NS_ASSUME_NONNULL_BEGIN

// What editing in place needs from a layout beyond its lines.
@interface TextLine ()
@property(nonatomic, readonly) CTLineRef line;
- (instancetype)initWithLine:(CTLineRef)line
                    baseline:(CGPoint)baseline
                        text:(NSString *)text
                   capHeight:(CGFloat)capHeight
                       slack:(CGFloat)slack;
// The same line set from another baseline.
- (TextLine *)lineAtBaseline:(CGPoint)baseline text:(NSString *)text;
@end

@interface TextCharacter ()
- (instancetype)initWithRange:(NSRange)range bounds:(CGRect)bounds word:(NSUInteger)word;
@end

@interface TextLayout ()
@property(nonatomic, readonly, copy) NSString *text;
@property(nonatomic, readonly, nullable) TextAccentSpans *accents;
@property(nonatomic, readonly) TextAlignment alignment;
// From one baseline to the next.
@property(nonatomic, readonly) CGFloat lineAdvance;
// How far past a line's end a selected line break shows.
@property(nonatomic, readonly) CGFloat breakWidth;
@end

NS_ASSUME_NONNULL_END
