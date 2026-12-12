/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#pragma once

#import <AppKit/AppKit.h>

NS_ASSUME_NONNULL_BEGIN

// One choice in a card grid: a picture on a rounded card with its title
// beneath, and a ring in the host's accent inside the card's edge when
// selected. The card fills its frame, so it lines up with what sits beside
// the grid. The consumer draws the picture and decides what a pick does.
@interface ICCard : NSView
- (instancetype)initWithTitle:(NSString *)title;
@property(nonatomic, readonly, copy) NSString *title;
// What the card stands for, for the consumer to find again.
@property(nonatomic, strong, nullable) id representedObject;
// Draws the picture for the card's face, `points` big at `scale` pixels a
// point. Asked again only when the size or scale changes.
@property(nonatomic, copy, nullable) NSImage *_Nullable (^imageProvider)(NSSize points, CGFloat scale);
@property(nonatomic, getter=isSelected) BOOL selected;
@property(nonatomic, copy, nullable) void (^onPick)(ICCard *card);
// The card's context menu, shown on a right-click or Control-click; no menu
// when nil or when it returns nil. A host-facing item should defer its host
// work to the main run loop, as context menu items are delivered while the
// menu is still tracking.
@property(nonatomic, copy, nullable) NSMenu *_Nullable (^menuProvider)(ICCard *card);
// The face's rect: everything above the title line.
@property(nonatomic, readonly) NSRect face;
@end

NS_ASSUME_NONNULL_END
