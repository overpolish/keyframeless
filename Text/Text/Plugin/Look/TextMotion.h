/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#pragma once

#import <CoreGraphics/CoreGraphics.h>
#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

// How text comes on, holds and goes off, as data: tracks over the properties
// of a pose, for the whole text and for each word. The in phase runs from the
// clip's start, on the whole text and on every word at once; the out phase is
// timed to finish at the clip's end. Where words come on as they are said,
// each plays the Word by Word phase instead of the in phase as it is said,
// or the in phase where there is no Word by Word phase. These
// tracks are keyframes. The hold phase keeps the text moving in between with
// waves, which ease in once the in phase is over and out before the out
// phase starts.
// Times are in seconds; offsets are in ems of the type, positive across and
// down; rotation is in degrees, clockwise. `rotateX` and `rotateY` turn a
// piece about its horizontal and vertical axes as a card flips, its top or
// right edge going away at positive turns.

// Where a piece of text is drawn and how solid, at one moment.
typedef struct {
  CGFloat opacity;
  CGFloat scale;
  CGFloat offsetX, offsetY;
  CGFloat rotate;
  CGFloat rotateX, rotateY;
} TextPose;

static const TextPose TextPoseRest = {1, 1, 0, 0, 0, 0, 0};

static inline BOOL TextPoseIsRest(TextPose pose) {
  return pose.opacity == 1 && pose.scale == 1 && pose.offsetX == 0 && pose.offsetY == 0 && pose.rotate == 0 &&
         pose.rotateX == 0 && pose.rotateY == 0;
}

// `pose` with `other` applied as well: opacities and scales multiply,
// offsets and rotations add.
static inline TextPose TextPoseCombined(TextPose pose, TextPose other) {
  return (TextPose){pose.opacity * other.opacity, pose.scale * other.scale,     pose.offsetX + other.offsetX,
                    pose.offsetY + other.offsetY, pose.rotate + other.rotate,   pose.rotateX + other.rotateX,
                    pose.rotateY + other.rotateY};
}

// Which phases play: a clip can turn either off.
typedef struct {
  BOOL in, out;
} TextMotionPlay;

typedef NS_ENUM(NSInteger, TextWaveShape) {
  TextWaveNone,
  TextWaveSine,
  TextWaveTriangle,
  // Wandering smoothly, about once a period, differently for each word.
  TextWaveNoise,
};

// A value that keeps moving while the text holds: swinging between
// -amplitude and amplitude once a `period`, in seconds, each word `stagger`
// seconds behind the one before.
typedef struct {
  TextWaveShape shape;
  CGFloat amplitude;
  double period, stagger;
} TextWave;

// The wave's value `time` seconds into the clip, for word `word`; the whole
// text and a layer are word 0.
CGFloat TextWaveAt(TextWave wave, double time, NSUInteger word);

// How long the hold phase takes to ease in and out, in seconds.
static const double TextHoldEase = 0.4;

// How strongly the hold phase plays `elapsed` seconds into a clip `duration`
// long whose in phase lasts `inLength` and out phase `outLength`: 0 until the
// in phase is over, rising to 1 over TextHoldEase, and back to 0 by the time
// the out phase starts. A phase a clip turns off takes no time; a still,
// with no duration, holds no motion.
CGFloat TextHoldWeight(double elapsed, double duration, TextMotionPlay play, double inLength, double outLength);

typedef NS_ENUM(NSInteger, TextMotionProperty) {
  TextMotionOpacity,
  TextMotionScale,
  TextMotionOffsetX,
  TextMotionOffsetY,
  TextMotionRotate,
  TextMotionRotateX,
  TextMotionRotateY,
};

typedef NS_ENUM(NSInteger, TextEasing) {
  TextEasingLinear,
  TextEasingIn,
  TextEasingOut,
  TextEasingInOut,
  // Past the keyframe's value and back, by the keyframe's overshoot.
  TextEasingBackOut,
};

// How far along `progress`, 0 to 1, has come once eased.
CGFloat TextEased(TextEasing easing, CGFloat overshoot, CGFloat progress);

// A value at a time, eased into from the keyframe before.
@interface TextKeyframe : NSObject
- (instancetype)initWithTime:(double)time value:(CGFloat)value easing:(TextEasing)easing overshoot:(CGFloat)overshoot;
@property(nonatomic, readonly) double time;
@property(nonatomic, readonly) CGFloat value;
@property(nonatomic, readonly) TextEasing easing;
@property(nonatomic, readonly) CGFloat overshoot;
@end

// One property's keyframes in time order, or in the hold phase its wave.
// Before the first keyframe it holds the first's value, and after the last
// the last's. A pose track moves `property`; a layer's track (TextLayerMotion)
// moves the factor on its control `valueName` instead.
@interface TextMotionTrack : NSObject
- (instancetype)initWithProperty:(TextMotionProperty)property keyframes:(NSArray<TextKeyframe *> *)keyframes;
- (instancetype)initWithProperty:(TextMotionProperty)property wave:(TextWave)wave;
- (instancetype)initWithValue:(NSString *)valueName keyframes:(NSArray<TextKeyframe *> *)keyframes;
- (instancetype)initWithValue:(NSString *)valueName wave:(TextWave)wave;
@property(nonatomic, readonly) TextMotionProperty property;
@property(nonatomic, readonly, copy, nullable) NSString *valueName;
@property(nonatomic, readonly, copy) NSArray<TextKeyframe *> *keyframes;
// TextWaveNone for a keyframed track.
@property(nonatomic, readonly) TextWave wave;
// How long its keyframes run; 0 for a wave.
@property(nonatomic, readonly) double duration;
- (CGFloat)valueAtTime:(double)time;
@end

// Which character of a word, or of the text, starts first.
typedef NS_ENUM(NSInteger, TextCharacterOrder) {
  TextCharacterForward,
  TextCharacterBackward,
  // From the middle out to both ends.
  TextCharacterFromMiddle,
  // In an order that looks random but is the same every frame.
  TextCharacterRandom,
};

// How each character moves in one phase: a character is what a reader sees as
// one, a letter with its accents or an emoji, and a ligature moves as one.
// Characters take the `cycle`'s sets of tracks in turn, the first character
// the first set, the next the next, starting again after the last, so 'WORD'
// can come in from four sides; each starts up to `spread` seconds after the
// first, at its place in `order`.
@interface TextCharacterTracks : NSObject
- (instancetype)initWithCycle:(NSArray<NSArray<TextMotionTrack *> *> *)cycle
                       spread:(double)spread
                        order:(TextCharacterOrder)order;
+ (instancetype)none;
@property(nonatomic, readonly, copy) NSArray<NSArray<TextMotionTrack *> *> *cycle;
@property(nonatomic, readonly) double spread;
@property(nonatomic, readonly) TextCharacterOrder order;
@property(nonatomic, readonly) BOOL isEmpty;
// The longest track and the spread.
@property(nonatomic, readonly) double duration;
- (NSArray<TextMotionTrack *> *)tracksOfCharacter:(NSUInteger)index;
// How long after the first character `index` of `count` starts.
- (double)startOfCharacter:(NSUInteger)index count:(NSUInteger)count;
@end

// The tracks for the whole text, each word and each character in one phase.
@interface TextMotionPhase : NSObject
- (instancetype)initWithWhole:(NSArray<TextMotionTrack *> *)whole
                         word:(NSArray<TextMotionTrack *> *)word
                    character:(TextCharacterTracks *)character;
@property(nonatomic, readonly, copy) NSArray<TextMotionTrack *> *whole;
@property(nonatomic, readonly, copy) NSArray<TextMotionTrack *> *word;
@property(nonatomic, readonly) TextCharacterTracks *character;
@property(nonatomic, readonly) BOOL isEmpty;
// How long the phase runs: its longest track.
@property(nonatomic, readonly) double duration;
@end

@interface TextMotion : NSObject
- (instancetype)initWithIn:(TextMotionPhase *)in
                     words:(TextMotionPhase *)words
                      hold:(TextMotionPhase *)hold
                       out:(TextMotionPhase *)out;
// No movement at all.
+ (instancetype)still;
@property(nonatomic, readonly) TextMotionPhase *in;
// Word and character tracks only: each word's own as it is said, and its
// characters'.
@property(nonatomic, readonly) TextMotionPhase *words;
// Wave tracks only.
@property(nonatomic, readonly) TextMotionPhase *hold;
@property(nonatomic, readonly) TextMotionPhase *out;
// The whole text's pose `elapsed` seconds into a clip `duration` long.
- (TextPose)wholePoseAt:(double)elapsed duration:(double)duration play:(TextMotionPlay)play;
// Each word's own pose, on top of the whole text's: every word moves
// together, each about its own middle.
- (TextPose)wordPoseAt:(double)elapsed duration:(double)duration play:(TextMotionPlay)play;
// A word's in or out phase `since` seconds after it starts, for words that
// come on as they are said or go off as later ones are (TextSpeech.h). A
// word comes on by the word tracks, or by the whole text's where there are
// none, so any in phase can play word by word; with neither it comes on at
// once, and with no word tracks it goes off at once.
- (TextPose)wordInPoseAt:(double)since;
- (TextPose)wordOutPoseAt:(double)since;
// A word's Word by Word phase `since` seconds after it is said: hidden until
// then, whatever its tracks.
- (TextPose)wordByWordPoseAt:(double)since;
// The hold phase's pose `elapsed` seconds into the clip at `weight`
// (TextHoldWeight), for the whole text and for word `word`: waves of opacity
// and scale swing about 1 and multiply, those of offsets and turns add.
- (TextPose)wholeHoldPoseAt:(double)elapsed weight:(CGFloat)weight;
- (TextPose)holdPoseOfWord:(NSUInteger)word at:(double)elapsed weight:(CGFloat)weight;
@end

// Each character's own pose, on top of its word's, about its own middle.
@interface TextMotion (Characters)
// Whether any phase moves characters.
@property(nonatomic, readonly) BOOL hasCharacterMotion;
// Character `index` of the text's `count` in the in and out phases, the in
// phase's spread from the clip's start and the out phase's finishing as the
// clip does.
- (TextPose)characterPoseOf:(NSUInteger)index
                      count:(NSUInteger)count
                         at:(double)elapsed
                   duration:(double)duration
                       play:(TextMotionPlay)play;
// Character `index` of its word's `count` coming on with its word, `since`
// seconds after the word is said: the Word by Word phase's character tracks,
// or with no Word by Word phase the in phase's, spread across the word.
- (TextPose)characterByWordPoseOf:(NSUInteger)index count:(NSUInteger)count since:(double)since;
// The hold phase's character waves on character `index` of the text's
// `count`, each wave behind the character before by its place in the spread.
- (TextPose)holdPoseOfCharacter:(NSUInteger)index count:(NSUInteger)count at:(double)elapsed weight:(CGFloat)weight;
@end

NS_ASSUME_NONNULL_END
