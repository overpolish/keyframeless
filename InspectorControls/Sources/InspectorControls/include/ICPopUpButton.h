/* SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0 */
#pragma once
#import <AppKit/AppKit.h>

NS_ASSUME_NONNULL_BEGIN
// How far short of the pop-up's frame its chevron ends: it is drawn 8 pt wide
// from the suffix column's text inset.
static const CGFloat ICPopUpChevronWidth = 8;
static const CGFloat ICPopUpChevronEndInset = 16 - 2 - ICPopUpChevronWidth;
// Native popup interaction with inspector readout styling. The trailing 16 pt
// decoration column matches a standard inspector suffix; the title is right aligned.
// Populate/select items and use target/action through the normal NSPopUpButton API.
@interface ICPopUpButton : NSPopUpButton
// True through native menu tracking and delivery of its selection action.
@property(nonatomic, readonly, getter=isInteracting) BOOL interacting;
@property(nonatomic, copy, nullable) NSMenu * _Nullable (^contextMenuProvider)(void);
// The font the closed pop-up draws its title in: the inspector's 11 pt readout
// font, or the selected item's own face at that size when the item has an
// attributed title in one, as a font picker's items do.
@property(nonatomic, readonly) NSFont *readoutFont;
@end
NS_ASSUME_NONNULL_END
