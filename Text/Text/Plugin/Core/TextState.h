/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#pragma once

#import <FxPlug/FxPlugSDK.h>

#import "TextLayout.h"
#import "TextLook.h"
#import "TextMarkup.h"
#import "TextSpeech.h"

NS_ASSUME_NONNULL_BEGIN

// Where a frame falls in its clip, in seconds, which of the look's motion
// phases the clip plays, and how long the frame's exposure ran up to
// `elapsed`: the time since the frame before, as a video frame is exposed,
// or 0 for a frame drawn sharp, as a still is.
typedef struct {
  double elapsed, duration;
  TextMotionPlay play;
  double exposure;
} TextTiming;

// A clip with no motion playing, as a still preview shows it.
static const TextTiming TextTimingStill = {0, 0, {NO, NO}, 0};

// Where a frame `elapsed` seconds into a clip `length` seconds long falls,
// with frames `frame` seconds apart, each exposed for that long. Final Cut
// Pro shows a clip's last frame one frame before its out point, so the clip
// is taken to end there and the out motion finishes on a frame that is
// shown; a frame of 0, or one no shorter than the clip, leaves the length as
// it is.
TextTiming TextTimingInClip(double elapsed, double length, double frame, TextMotionPlay play);

// Everything the render and the on-screen control need from the parameters at
// one time. The render runs where parameters cannot be read, so the plugin
// state carries it across as data.
@interface TextState : NSObject
// Reads the parameters at `time`; nil when the host cannot supply them.
+ (nullable instancetype)stateFromAPIManager:(id<PROAPIAccessing>)apiManager atTime:(CMTime)time;
+ (nullable instancetype)stateWithData:(NSData *)data;
// `text` is the Text parameter's value, accent markup included.
- (instancetype)initWithText:(NSString *)text
                       style:(TextStyle *)style
                   placement:(TextPlacement)placement
                        look:(TextLook *)look
                      timing:(TextTiming)timing;
// The same with when each word is said, from the Word parameter's keyframes.
- (instancetype)initWithText:(NSString *)text
                       style:(TextStyle *)style
                   placement:(TextPlacement)placement
                        look:(TextLook *)look
                      timing:(TextTiming)timing
                   wordTimes:(nullable TextWordTimes *)wordTimes;
// When each word is said, nil when no timings were given and the words are
// paced evenly instead.
@property(nonatomic, readonly, nullable) TextWordTimes *wordTimes;
// The text and the words it accents.
@property(nonatomic, readonly) TextMarkup *markup;
// The text without its markup, as typing edits it.
@property(nonatomic, readonly, copy) NSString *text;
// The text as drawn: in capitals when the look sets them, and with a stack's
// line breaks in place of the spaces they fall at. Every character keeps its
// place, so carets and accents still line up.
@property(nonatomic, readonly, copy) NSString *displayText;
// The display text laid out for `frame`, its accented words in the look's
// accent and its lines stepped when the look is a staircase.
- (nullable TextLayout *)layoutForFrame:(CGSize)frame;
@property(nonatomic, readonly) TextStyle *style;
@property(nonatomic, readonly) TextPlacement placement;
@property(nonatomic, readonly) TextLook *look;
@property(nonatomic, readonly) TextTiming timing;
@property(nonatomic, readonly) NSData *data;
// The same clip `elapsed` seconds in, drawn sharp, for motion blur's samples.
- (TextState *)stateAtElapsed:(double)elapsed;
@end

// `layout`'s box grown by the look's padding at `state`'s type size, so it
// holds a background drawn around the text: what the on-screen control
// surrounds and previews frame.
CGRect TextPaddedBox(TextState *state, TextLayout *layout);

// The padded box with every point the look's layers declare, such as a
// label's tip: as far from the text as its layers place anything.
CGRect TextReachedBox(TextState *state, TextLayout *layout);

NS_ASSUME_NONNULL_END
