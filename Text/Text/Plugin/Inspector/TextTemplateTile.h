/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#pragma once

#import <AppKit/AppKit.h>

#import "TextTemplate.h"

NS_ASSUME_NONNULL_BEGIN

// One template in the gallery: a sample word set in its style over a dark
// card, drawn by the render's own masks so the tile shows what applying it
// gives, with the template's name beneath and a ring in the host's accent
// around the card when it is the clip's template.
@interface TextTemplateTile : NSView
- (instancetype)initWithTemplate:(TextTemplate *)textTemplate;
@property(nonatomic, readonly) TextTemplate *textTemplate;
@property(nonatomic, getter=isSelected) BOOL selected;
@property(nonatomic, copy, nullable) void (^onPick)(TextTemplate *textTemplate);
@end

// A tile's narrowest width and its height with its name, in points; the
// gallery widens tiles to fill its rows. The card takes all but the name's
// line.
static const CGFloat TextTemplateTileNameHeight = 16;
static const NSSize TextTemplateTileSize = {96, 54 + TextTemplateTileNameHeight};

NS_ASSUME_NONNULL_END
