/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#pragma once

#import "ICCard.h"

NS_ASSUME_NONNULL_BEGIN

// How cards fill a row `width` points wide: as many columns as fit at their
// narrowest with the gap between them, widened to span the width, each card
// `pitch` apart.
typedef struct {
  NSUInteger columns;
  CGFloat pitch;
} ICCardColumns;

ICCardColumns ICCardColumnsForWidth(CGFloat width);
// Card `index`'s frame in a grid that runs down from its top. Column edges
// are rounded one by one, so the last column ends exactly at the width on
// whole points.
NSRect ICCardFrame(NSUInteger index, ICCardColumns columns);
// How tall a grid showing `rows` rows is; a half row shows there is more.
CGFloat ICCardGridHeight(CGFloat rows);

// A grid of cards that scrolls down, its edges fading where there is more
// (ICFadingScrollView). A host sizes an inspector view once, so the grid's
// height is fixed by the rows it shows; its columns follow its width. Cards
// the consumer filters out drop from the grid, and when cards exist but
// none show, an empty state stands in its place.
@interface ICCardGrid : NSView
- (instancetype)initWithVisibleRows:(CGFloat)rows;
@property(nonatomic, copy) NSArray<ICCard *> *cards;
// Which cards show; all of them when nil.
@property(nonatomic, copy, nullable) BOOL (^isShown)(ICCard *card);
// What the empty state says.
@property(nonatomic, copy) NSString *emptyMessage;
@property(nonatomic, readonly, copy) NSArray<ICCard *> *shownCards;
// Applies isShown again, lays the shown cards out and scrolls to the top.
- (void)reload;
@end

NS_ASSUME_NONNULL_END
