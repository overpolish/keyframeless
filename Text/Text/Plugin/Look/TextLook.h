/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#pragma once

#import <Foundation/Foundation.h>

#import "TextLayer.h"
#import "TextMotion.h"
#import "TextStyle.h"

NS_ASSUME_NONNULL_BEGIN

// How a title looks beyond its font, colour and layout: whether it is set in
// capitals, the stack of layers drawn for it back to front (TextLayer.h), and
// how it moves. A clip keeps its look whole in one hidden parameter, so it
// renders the same wherever its template went.
@interface TextLook : NSObject
- (instancetype)initWithAllCaps:(BOOL)allCaps
                         layers:(NSArray<TextLayer *> *)layers
                         motion:(TextMotion *)motion NS_DESIGNATED_INITIALIZER;
- (instancetype)init NS_UNAVAILABLE;
// The face alone, standing still.
+ (instancetype)plain;
@property(nonatomic, readonly) BOOL allCaps;
// Copies, so the look stays as it was made.
@property(nonatomic, readonly, copy) NSArray<TextLayer *> *layers;
@property(nonatomic, readonly) TextMotion *motion;
// The outline the stack's shadows and glows are cast around: the widest
// outline layer's width, in ems, 0 without one.
@property(nonatomic, readonly) CGFloat outlineWidth;
// How far past the type's own bounds any layer reaches, in ems, so a render
// covers it.
@property(nonatomic, readonly) CGFloat reach;
@end

// The most layers a look holds, so a template cannot make a render endless.
static const NSUInteger TextLookLayerLimit = 16;

NS_ASSUME_NONNULL_END
