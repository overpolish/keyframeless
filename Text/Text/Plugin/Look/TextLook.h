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

// How a look follows the words as they are said (TextSpeech.h): whether each
// word comes on as it is said, how many of the latest said words show (0 for
// every one), and the said word's own colour when `coloured`.
@interface TextWords : NSObject <NSCopying>
- (instancetype)initWithReveal:(BOOL)reveal visible:(NSUInteger)visible coloured:(BOOL)coloured colour:(TextColour)colour;
// Every word showing, none set apart.
+ (instancetype)none;
@property(nonatomic, readonly) BOOL reveal;
@property(nonatomic, readonly) NSUInteger visible;
@property(nonatomic, readonly) BOOL coloured;
@property(nonatomic, readonly) TextColour colour;
@end

// The most words a look keeps showing at once, short of every one.
static const NSUInteger TextWordsVisibleLimit = 12;

// How the words fall into lines: wrapped to the box as written; stacked a
// couple to a line with each accented run on a line of its own; or wrapped
// with each line starting a step further along, `step` ems at a time.
typedef NS_ENUM(NSInteger, TextArrangement) {
  TextArrangementLines,
  TextArrangementStack,
  TextArrangementStaircase,
};

// How words that move are motion blurred: blended from whole renders at
// moments across the frame's exposure, which is right for any motion; smeared
// from one render along the way each word moved, which costs about a frame
// and suits words that slide, rise or scale but not ones that turn in depth or
// overlap; or not at all. What a layer moves by itself blurs itself whichever
// is chosen, except off.
typedef NS_ENUM(NSInteger, TextMotionBlur) {
  TextMotionBlurBlend,
  TextMotionBlurSmear,
  TextMotionBlurOff,
};

// How a title looks beyond its font, colour and layout: whether it is set in
// capitals, its accent and arrangement, how it follows the words being said,
// the stack of layers drawn for it back
// to front (TextLayer.h), and how it moves. A clip keeps its look whole in
// one hidden parameter, so it renders the same wherever its template went.
@interface TextLook : NSObject
- (instancetype)initWithAllCaps:(BOOL)allCaps
                         accent:(nullable TextAccent *)accent
                    arrangement:(TextArrangement)arrangement
                           step:(CGFloat)step
                          words:(TextWords *)words
                         layers:(NSArray<TextLayer *> *)layers
                         motion:(TextMotion *)motion
                     motionBlur:(TextMotionBlur)motionBlur NS_DESIGNATED_INITIALIZER;
- (instancetype)init NS_UNAVAILABLE;
// The face alone, standing still.
+ (instancetype)plain;
// This look with `layers` in place of its own.
- (instancetype)lookWithLayers:(NSArray<TextLayer *> *)layers;
// This look with its words coming on as they are said, or not: a clip's Word
// by Word switch in place of the template's choice.
- (instancetype)lookRevealingWords:(BOOL)reveal;
@property(nonatomic, readonly) BOOL allCaps;
// Nil when the look sets no words apart, so a clip's choice of words shows
// nothing and the Creator offers no accent.
@property(nonatomic, readonly, nullable) TextAccent *accent;
@property(nonatomic, readonly) TextArrangement arrangement;
// A staircase's step, in ems.
@property(nonatomic, readonly) CGFloat step;
@property(nonatomic, readonly) TextWords *words;
// Whether anything in the look depends on which word is being said: the
// words settings or a layer whose shader reads the said word.
@property(nonatomic, readonly) BOOL followsSpeech;
// Copies, so the look stays as it was made.
@property(nonatomic, readonly, copy) NSArray<TextLayer *> *layers;
@property(nonatomic, readonly) TextMotion *motion;
@property(nonatomic, readonly) TextMotionBlur motionBlur;
// The outline the stack's shadows and glows are cast around: the widest
// outline layer's width, in ems, 0 without one.
@property(nonatomic, readonly) CGFloat outlineWidth;
// How far past the text's box the stack's padded shapes reach, in ems: the
// largest value of a control its shader marks `pads`, as a background's
// Padding is; 0 without one. Soft effects such as shadows and glows are left
// out, as they fade rather than end at an edge.
@property(nonatomic, readonly) CGFloat boxPadding;
// How long the stack's layers take to play in, in seconds: the largest value
// of a control its shader marks `intro`, as Pen's Write Time is; 0 without
// one. Previews play at least this long before they hold.
@property(nonatomic, readonly) double introDuration;
// How long the in and out phases run, in seconds: the longest of the
// motion's tracks and the layers' (TextLayerMotion.h).
@property(nonatomic, readonly) double inDuration, outDuration;
// Whether the motion or a layer has Word by Word tracks. Without any, words
// that come on as they are said play the in phase each instead, so any look
// can go word by word.
@property(nonatomic, readonly) BOOL hasWordByWordMotion;
@end

// The most layers a look holds, so a template cannot make a render endless.
static const NSUInteger TextLookLayerLimit = 16;

NS_ASSUME_NONNULL_END
