/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#import "TextScene_Private.h"

#import "TextChain.h"
#import "TextLookJSON.h"

// How far the whole text may be enlarged before glyph inputs drawn at rest,
// read enlarged through its pose, would soften visibly.
static const CGFloat TextRestInputScaleLimit = 1.25;

// Whether the whole text's pose only moves, turns and evenly scales it, and by
// no more than TextRestInputScaleLimit, so its glyph inputs can be drawn at
// rest and read through the pose. Turning about an axis squashes the text
// unevenly, which distances measured at rest would not follow.
static BOOL TextPoseKeepsInputsAtRest(CGAffineTransform pose) {
  CGFloat scale = hypot(pose.a, pose.b), slack = 1e-6 * scale;
  return scale > 0 && scale <= TextRestInputScaleLimit && fabs(pose.a - pose.d) <= slack && fabs(pose.b + pose.c) <= slack;
}

// A pose as a transform of frame space about `centre`: offsets are in ems
// and run down the picture, rotation runs clockwise on it. A flat transform
// has no perspective, so turning about an axis narrows the piece across it by
// the turn's cosine, edge on at 90 degrees, as a card seen from afar does.
CGAffineTransform TextPoseTransform(TextPose pose, CGPoint centre, CGFloat em) {
  CGAffineTransform transform =
      CGAffineTransformMakeTranslation(centre.x + pose.offsetX * em, centre.y - pose.offsetY * em);
  transform = CGAffineTransformRotate(transform, -pose.rotate * M_PI / 180);
  transform = CGAffineTransformScale(transform, pose.scale * cos(pose.rotateY * M_PI / 180),
                                     pose.scale * cos(pose.rotateX * M_PI / 180));
  return CGAffineTransformTranslate(transform, -centre.x, -centre.y);
}

CGPoint TextCentre(CGRect rect) {
  return CGPointMake(CGRectGetMidX(rect), CGRectGetMidY(rect));
}

// The longest a word plays as it is said: its Word by Word phase or, with
// none, the in phase, while words come on as they are said, and each layer's
// Word by Word tracks or, with none, its in tracks then.
static double TextWordPlayLength(TextLook *look, BOOL reveal) {
  TextMotion *motion = look.motion;
  double longest = reveal ? (motion.words.isEmpty ? motion.in.duration : motion.words.duration) : 0;
  for (TextLayer *layer in look.layers) {
    TextLayerMotion *layerMotion = layer.motion;
    longest = MAX(longest, layerMotion.words.count ? layerMotion.wordsDuration : reveal ? layerMotion.inDuration : 0);
  }
  return longest;
}

// How many characters each word has, for the words' character spread.
static NSMutableData *TextCharactersPerWord(NSArray<TextCharacter *> *characters, NSUInteger words) {
  NSMutableData *counts = [NSMutableData dataWithLength:MAX(words, (NSUInteger)1) * sizeof(NSUInteger)];
  NSUInteger *count = counts.mutableBytes;
  for (TextCharacter *character in characters)
    if (character.word < words) ++count[character.word];
  return counts;
}

// The step between word `word`'s characters across `spread`, at its own
// pace; 0 for a word of one character, past the last word or with none spread.
static double TextCharacterStep(const NSUInteger *_Nullable counts, NSUInteger words, NSUInteger word, double spread) {
  NSUInteger characters = counts && word < words ? counts[word] : 0;
  return characters > 1 ? spread / (double)(characters - 1) : 0;
}

@implementation TextScene

+ (instancetype)sceneWithState:(TextState *)state frame:(CGSize)frame {
  TextLayout *layout = [state layoutForFrame:frame];
  return layout ? [[self alloc] initWithState:state layout:layout] : nil;
}

- (instancetype)initWithState:(TextState *)state layout:(TextLayout *)layout {
  if (!(self = [super init])) return nil;
  _state = state;
  _layout = layout;
  _em = state.style.size;
  TextTiming timing = state.timing;
  TextLook *look = state.look;
  TextMotion *motion = look.motion;
  TextWords *settings = look.words;
  // Words that come on as they are said each play the Word by Word phase, or
  // with none the in phase, themselves, so the whole text plays none of it.
  BOOL reveal = settings.reveal && timing.play.in && timing.duration > 0;
  _revealsWords = reveal;
  BOOL ownWords = !motion.words.isEmpty;
  TextPose whole = [motion wholePoseAt:timing.elapsed
                              duration:timing.duration
                                  play:(TextMotionPlay){timing.play.in && !reveal, timing.play.out}];
  _holdWeight = TextHoldWeight(timing.elapsed, timing.duration, timing.play, look.inDuration, look.outDuration);
  whole = TextPoseCombined(whole, [motion wholeHoldPoseAt:timing.elapsed weight:_holdWeight]);
  _wholeTransform = TextPoseTransform(whole, TextCentre(layout.box), _em);
  _wholeOpacity = whole.opacity;
  // Pen strokes are placed in frame space with the whole pose (TextStrokes.h),
  // so inputs holding them take the pose too.
  BOOL rest = TextPoseKeepsInputsAtRest(_wholeTransform) && !TextLookReadsStrokes(look);
  _inputTransform = rest ? CGAffineTransformIdentity : _wholeTransform;
  _inputsToFrame = rest ? _wholeTransform : CGAffineTransformIdentity;
  _inputOpacity = rest ? 1 : whole.opacity;
  NSArray<TextWord *> *words = layout.words;
  NSUInteger count = words.count;
  _words = words;
  // The words are said when the clip's word timings say, or else one after
  // another over the clip up to where its out motion starts.
  TextWordTimes *times = state.wordTimes;
  double span = timing.duration - (timing.play.out ? look.outDuration : 0);
  if (span <= 0) span = timing.duration;
  TextSaid said = times ? [times saidAt:timing.elapsed count:count] : TextSaidAt(timing.elapsed, count, span);
  _said = look.followsSpeech ? said : (TextSaid){NSNotFound, 0};
  NSUInteger visible = timing.duration > 0 ? settings.visible : 0;
  _transforms = [NSMutableData dataWithLength:MAX(count, (NSUInteger)1) * sizeof(CGAffineTransform)];
  _alphas = [NSMutableData dataWithLength:MAX(count, (NSUInteger)1) * sizeof(CGFloat)];
  _inputAlphas = [NSMutableData dataWithLength:MAX(count, (NSUInteger)1) * sizeof(CGFloat)];
  _saids = [NSMutableData dataWithLength:MAX(count, (NSUInteger)1) * sizeof(double)];
  double *saids = _saids.mutableBytes;
  // A still has every word said long before, so what follows them has arrived.
  for (NSUInteger i = 0; i < count; ++i)
    saids[i] = timing.duration <= 0 ? -1e6 : times ? [times startOfWord:i] : TextWordSaidAt(i, count, span);
  // A word plays at its own pace where it fits before the next word is said,
  // and faster where it does not, never slower; the last, with none after
  // it, always fits. Where characters are spread across words, a word rests
  // before the next for one of the next word's character steps, at most half
  // the gap, so the next word's first character keeps that word's rhythm
  // rather than the burst before it; with no step to borrow, it rests for one
  // of its own. Every part of a word keeps the same pace, so they stay
  // together; the paces run from the last word back, each resting by the next.
  if (motion.hasCharacterMotion && timing.duration > 0) _characters = layout.characters;
  TextCharacterTracks *spreading = reveal ? (motion.words.isEmpty ? motion.in.character : motion.words.character) : nil;
  double spread = spreading.isEmpty ? 0 : spreading.spread;
  NSMutableData *perWord = spread > 0 ? TextCharactersPerWord(_characters, count) : nil;
  const NSUInteger *characterCounts = perWord.bytes;
  _paces = [NSMutableData dataWithLength:MAX(count, (NSUInteger)1) * sizeof(double)];
  double *paces = _paces.mutableBytes, length = TextWordPlayLength(look, reveal);
  for (NSUInteger i = count; i-- > 0;) {
    double gap = i + 1 < count ? saids[i + 1] - saids[i] : INFINITY;
    paces[i] = 1;
    if (!isfinite(gap) || length <= 0) continue;
    gap = MAX(gap, 1e-6);
    double own = TextCharacterStep(characterCounts, count, i, spread), next = TextCharacterStep(characterCounts, count, i + 1, spread);
    if (next > 0) {
      double rest = MIN(next / paces[i + 1], gap / 2);
      paces[i] = MAX(1, length / (gap - rest));
    } else {
      paces[i] = MAX(1, (length + own) / gap);
    }
  }
  CGAffineTransform *transforms = _transforms.mutableBytes;
  CGFloat *alphas = _alphas.mutableBytes, *inputAlphas = _inputAlphas.mutableBytes;
  CGRect glyphs = CGRectNull;
  for (NSUInteger i = 0; i < count; ++i) {
    TextPose pose;
    if (reveal) {
      double since = [self sinceSaidOfWord:i];
      pose = ownWords ? [motion wordByWordPoseAt:since] : [motion wordInPoseAt:since];
      TextMotionPlay outOnly = {NO, timing.play.out};
      pose = TextPoseCombined(pose, [motion wordPoseAt:timing.elapsed duration:timing.duration play:outOnly]);
    } else {
      pose = [motion wordPoseAt:timing.elapsed duration:timing.duration play:timing.play];
    }
    // Showing only the latest words, each goes off as the word `visible`
    // after it is said.
    if (visible && i + visible < count) {
      double later = times ? [times startOfWord:i + visible] : TextWordSaidAt(i + visible, count, span);
      pose = TextPoseCombined(pose, [motion wordOutPoseAt:timing.elapsed - later]);
    }
    pose = TextPoseCombined(pose, [motion holdPoseOfWord:i at:timing.elapsed weight:_holdWeight]);
    transforms[i] = TextPoseTransform(pose, TextCentre(words[i].bounds), _em);
    alphas[i] = pose.opacity * whole.opacity;
    inputAlphas[i] = pose.opacity * _inputOpacity;
    if (inputAlphas[i] > 0) glyphs = CGRectUnion(glyphs, CGRectApplyAffineTransform(words[i].bounds, transforms[i]));
  }
  if (motion.hasCharacterMotion && timing.duration > 0) glyphs = [self poseCharactersRevealing:reveal];
  _inputGlyphBounds = CGRectIsNull(glyphs) ? glyphs : CGRectApplyAffineTransform(glyphs, _inputTransform);
  return self;
}

- (double)sinceSaidOfWord:(NSUInteger)index {
  return [self sinceSaidOfWord:index before:0];
}

- (double)sinceSaidOfWord:(NSUInteger)index before:(double)seconds {
  if (index >= _words.count) return 0;
  double since = self.state.timing.elapsed - seconds - ((const double *)_saids.bytes)[index];
  return since * ((const double *)_paces.bytes)[index];
}

// Picking words leaves the rest at no opacity, which the layout skips, along
// with the spaces between them; drawing shapes puts every word that shows at
// full strength.
- (void)drawGlyphs:(TextGlyphs)which words:(TextWordPick)pick shape:(BOOL)shape inContext:(CGContextRef)context {
  NSUInteger said = self.said.word;
  NSUInteger only = pick == TextWordPickSaid ? said : pick == TextWordPickPrevious && said != NSNotFound && said > 0 ? said - 1 : NSNotFound;
  if (pick != TextWordPickAll && only == NSNotFound) return;
  [self drawGlyphs:which only:pick == TextWordPickAll ? NSNotFound : only shape:shape inContext:context];
}

- (void)drawGlyphsOfWord:(NSUInteger)index inContext:(CGContextRef)context {
  if (index < _words.count) [self drawGlyphs:TextGlyphsAll only:index shape:YES inContext:context];
}

- (void)drawGlyphsOfCharacter:(NSUInteger)index inContext:(CGContextRef)context {
  if (index >= _characters.count) return;
  NSMutableData *picked = [NSMutableData dataWithLength:_characters.count * sizeof(CGFloat)];
  CGFloat *alphas = picked.mutableBytes;
  alphas[index] = ((const CGFloat *)_characterAlphas.bytes)[index] > 0 ? 1 : 0;
  CGContextSaveGState(context);
  CGContextConcatCTM(context, _inputTransform);
  [self.layout drawGlyphs:TextGlyphsAll
                inContext:context
               characters:_characters
               transforms:_characterTransforms.bytes
                   alphas:alphas
                    alpha:0];
  CGContextRestoreGState(context);
}

// Every word, or word `only` alone with the spaces left out.
- (void)drawGlyphs:(TextGlyphs)which only:(NSUInteger)only shape:(BOOL)shape inContext:(CGContextRef)context {
  NSUInteger count = _words.count;
  NSMutableData *picked = [_inputAlphas mutableCopy];
  CGFloat *alphas = picked.mutableBytes;
  for (NSUInteger i = 0; i < count; ++i) {
    if (only != NSNotFound && i != only) alphas[i] = 0;
    else if (shape && alphas[i] > 0) alphas[i] = 1;
  }
  CGFloat between = only != NSNotFound ? 0 : shape ? (_inputOpacity > 0 ? 1 : 0) : _inputOpacity;
  CGContextSaveGState(context);
  CGContextConcatCTM(context, _inputTransform);
  if (_characterTransforms) {
    NSMutableData *pickedCharacters = [_characterAlphas mutableCopy];
    CGFloat *characterAlphas = pickedCharacters.mutableBytes;
    for (NSUInteger i = 0; i < _characters.count; ++i) {
      if (only != NSNotFound && _characters[i].word != only) characterAlphas[i] = 0;
      else if (shape && characterAlphas[i] > 0) characterAlphas[i] = 1;
    }
    [self.layout drawGlyphs:which
                  inContext:context
                 characters:_characters
                 transforms:_characterTransforms.bytes
                     alphas:characterAlphas
                      alpha:between];
  } else {
    [self.layout drawGlyphs:which inContext:context transforms:_transforms.bytes alphas:alphas alpha:between];
  }
  CGContextRestoreGState(context);
}

- (NSData *)inputKey {
  TextState *state = self.state;
  TextStyle *style = state.style;
  TextPlacement placement = state.placement;
  NSMutableData *key = [NSMutableData data];
  void (^text)(NSString *) = ^(NSString *string) {
    NSData *bytes = [string ?: @"" dataUsingEncoding:NSUTF8StringEncoding];
    NSUInteger length = bytes.length;
    [key appendBytes:&length length:sizeof length];
    [key appendData:bytes];
  };
  text(state.markup.string);
  text(style.fontName);
  text(state.look.JSONString);
  const double numbers[] = {style.size, style.lineSpacing, style.tracking, placement.position.x, placement.position.y,
                            placement.width, placement.alignment, placement.anchor,
                            _inputTransform.a, _inputTransform.b, _inputTransform.c, _inputTransform.d,
                            _inputTransform.tx, _inputTransform.ty, _inputOpacity, (double)_said.word};
  [key appendBytes:numbers length:sizeof numbers];
  [key appendData:_transforms];
  [key appendData:_inputAlphas];
  if (_characterTransforms) {
    [key appendData:_characterTransforms];
    [key appendData:_characterAlphas];
  }
  return key;
}

- (BOOL)wordsShowWhole {
  const CGFloat *alphas = _inputAlphas.bytes;
  NSUInteger count = _inputAlphas.length / sizeof(CGFloat);
  for (NSUInteger i = 0; i < count; ++i)
    if (alphas[i] != 1) return NO;
  const CGFloat *characterAlphas = _characterAlphas.bytes;
  for (NSUInteger i = 0; i < _characters.count; ++i)
    if (characterAlphas[i] != 1) return NO;
  return YES;
}

- (NSArray<TextCharacter *> *)characters {
  return _characters;
}

- (CGAffineTransform)transformOfCharacter:(NSUInteger)character word:(NSUInteger)word {
  if (!_characterTransforms || character == NSNotFound || character >= _characters.count) return [self transformOfWord:word];
  return ((const CGAffineTransform *)_characterTransforms.bytes)[character];
}

- (CGAffineTransform)transformOfWord:(NSUInteger)index {
  if (index == NSNotFound || (index + 1) * sizeof(CGAffineTransform) > _transforms.length) return CGAffineTransformIdentity;
  return ((const CGAffineTransform *)_transforms.bytes)[index];
}

@end
