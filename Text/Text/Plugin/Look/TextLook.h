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

// How the words a clip marks for its accent (TextMarkup.h) are set: in their
// own face, `scale` times the type size, and in their own colour when
// `coloured`, or the clip's Color otherwise.
@interface TextAccent : NSObject <NSCopying>
- (instancetype)initWithFontName:(NSString *)fontName scale:(CGFloat)scale coloured:(BOOL)coloured colour:(TextColour)colour;
@property(nonatomic, readonly, copy) NSString *fontName;
@property(nonatomic, readonly) CGFloat scale;
@property(nonatomic, readonly) BOOL coloured;
@property(nonatomic, readonly) TextColour colour;
@end

// How the words fall into lines: wrapped to the box as written; stacked a
// couple to a line with each accented run on a line of its own; or wrapped
// with each line starting a step further along, `step` ems at a time.
typedef NS_ENUM(NSInteger, TextArrangement) {
  TextArrangementLines,
  TextArrangementStack,
  TextArrangementStaircase,
};

// How a title looks beyond its font, colour and layout: whether it is set in
// capitals, its accent and arrangement, the stack of layers drawn for it back
// to front (TextLayer.h), and how it moves. A clip keeps its look whole in
// one hidden parameter, so it renders the same wherever its template went.
@interface TextLook : NSObject
- (instancetype)initWithAllCaps:(BOOL)allCaps
                         accent:(nullable TextAccent *)accent
                    arrangement:(TextArrangement)arrangement
                           step:(CGFloat)step
                         layers:(NSArray<TextLayer *> *)layers
                         motion:(TextMotion *)motion NS_DESIGNATED_INITIALIZER;
- (instancetype)init NS_UNAVAILABLE;
// The face alone, standing still.
+ (instancetype)plain;
@property(nonatomic, readonly) BOOL allCaps;
// Nil when the look sets no words apart, so a clip's choice of words shows
// nothing and the Creator offers no accent.
@property(nonatomic, readonly, nullable) TextAccent *accent;
@property(nonatomic, readonly) TextArrangement arrangement;
// A staircase's step, in ems.
@property(nonatomic, readonly) CGFloat step;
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
