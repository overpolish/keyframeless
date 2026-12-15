/* SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0 */
// Characters moving on their own: what a character is, each taking its set
// of the cycle, word by word as its word is said, and smeared each its own
// way.
#import "SceneSupport.h"
#import "TextLookJSON.h"
#import "TextMotionBlur.h"
#import "TextSpeech.h"

static TextState *CharacterState(NSString *text, NSDictionary *look, TextTiming timing) {
  return MakeState(text, MakeStyle(@"Helvetica Neue", 108), At(Centre), [TextLook lookWithJSONObject:look], timing);
}

// Where character `index`'s middle lands in the scene, the whole text's pose
// included.
static CGPoint CharacterMiddle(TextScene *scene, NSUInteger index) {
  TextCharacter *character = scene.layout.characters[index];
  CGAffineTransform placed = CGAffineTransformConcat([scene transformOfCharacter:index word:character.word], scene.wholeTransform);
  return CGPointApplyAffineTransform(CGPointMake(CGRectGetMidX(character.bounds), CGRectGetMidY(character.bounds)), placed);
}

static NSArray *From(NSString *property, double value) {
  return @[ @{@"property" : property, @"keyframes" : @[ @{@"atMs" : @0, @"value" : @(value)}, @{@"atMs" : @400, @"value" : @0} ]} ];
}

// A character is what a reader sees as one: the spaces between words are
// none, an accent stays with its letter, and each runs along its line in
// reading order within its word's box.
static void testCharactersAreWhatReadersSee(void) {
  TextLayout *layout = [CharacterState(@"WORD e\u0301t", @{}, TextTimingStill) layoutForFrame:Frame.size];
  NSArray<TextCharacter *> *characters = layout.characters;
  assert(characters.count == 6 && characters[4].word == 1 && characters[5].word == 1 && characters[3].word == 0);
  assert(NSEqualRanges(characters[4].range, NSMakeRange(5, 2)));
  for (NSUInteger i = 1; i < 4; ++i) assert(CGRectGetMinX(characters[i].bounds) > CGRectGetMinX(characters[i - 1].bounds));
  CGRect word = layout.words[0].bounds;
  assert(CGRectGetMinX(characters[0].bounds) >= CGRectGetMinX(word) - 1 && CGRectGetMaxX(characters[3].bounds) <= CGRectGetMaxX(word) + 1);
}

// Radial brings 'WORD' in from four sides, W from the left, O from above, R
// from the right and D from below, and a fifth character from the left
// again; once in, every character is where it rests, and a still never moves
// them.
static void testCharactersComeFromTheirSides(void) {
  NSDictionary *look = @{
    @"motion" : @{@"in" : @{@"character" : @{
      @"cycle" : @[ From(@"offsetX", -1), From(@"offsetY", -1), From(@"offsetX", 1), From(@"offsetY", 1) ]
    }}}
  };
  TextScene *rest = [TextScene sceneWithState:CharacterState(@"WORDS", @{}, TextTimingStill) frame:Frame.size];
  TextScene *arriving = [TextScene sceneWithState:CharacterState(@"WORDS", look, (TextTiming){0, 4, {YES, YES}, 0}) frame:Frame.size];
  CGPoint delta[5];
  for (NSUInteger i = 0; i < 5; ++i) {
    CGPoint at = CharacterMiddle(arriving, i), home = CharacterMiddle(rest, i);
    delta[i] = CGPointMake(at.x - home.x, at.y - home.y);
  }
  // An em is 108 pixels; offsets run across and down, and frame space up.
  assert(Near(delta[0].x, -108, 1) && Near(delta[0].y, 0, 1) && Near(delta[1].y, 108, 1) && Near(delta[1].x, 0, 1));
  assert(Near(delta[2].x, 108, 1) && Near(delta[3].y, -108, 1) && Near(delta[4].x, -108, 1));
  TextScene *landed = [TextScene sceneWithState:CharacterState(@"WORDS", look, (TextTiming){1, 4, {YES, YES}, 0}) frame:Frame.size];
  for (NSUInteger i = 0; i < 5; ++i) {
    CGPoint at = CharacterMiddle(landed, i), home = CharacterMiddle(rest, i);
    assert(Near(at.x, home.x, 0.5) && Near(at.y, home.y, 0.5));
  }
  TextScene *still = [TextScene sceneWithState:CharacterState(@"WORDS", look, TextTimingStill) frame:Frame.size];
  assert(!still.characters && arriving.characters.count == 5);
}

// Word by Word spreads a word's characters from when the word is said: the
// second word's first character is on its way just after it is said while
// its last has not started, and the first word's have all arrived.
static void testCharactersComeWithTheirWord(void) {
  NSDictionary *look = @{
    @"words" : @{@"reveal" : @YES},
    @"motion" : @{@"words" : @{@"character" : @{@"cycle" : @[ From(@"offsetY", -1) ], @"spreadMs" : @300}}}
  };
  double second = TextWordSaidAt(1, 2, 4) + 0.1;
  TextScene *rest = [TextScene sceneWithState:CharacterState(@"one two", @{}, TextTimingStill) frame:Frame.size];
  TextScene *scene = [TextScene sceneWithState:CharacterState(@"one two", look, (TextTiming){second, 4, {YES, YES}, 0}) frame:Frame.size];
  CGFloat (^lift)(NSUInteger) = ^CGFloat(NSUInteger i) {
    return CharacterMiddle(scene, i).y - CharacterMiddle(rest, i).y;
  };
  assert(Near(lift(0), 0, 0.5) && Near(lift(2), 0, 0.5));
  assert(lift(3) > 10 && lift(3) < 100 && Near(lift(5), 108, 1));
}

// A sped-up word rests before the next for one of the next word's character
// steps, at most half the gap: 'world', said a third of a second before
// 'hello', types its five letters in the first half and rests for the
// second, so 'hello''s 'h' starts its own rhythm rather than ending the
// burst; and 'hello', the last word, fits and types at its own pace.
static void testCharactersKeepTheirStepIntoTheNextWord(void) {
  double (^count)(double) = ^double(double t) {
    return t < 1.95 ? 1 : t < 2.2833 ? 2 : 3;
  };
  NSDictionary *look = @{
    @"words" : @{@"reveal" : @YES},
    @"motion" : @{@"in" : @{@"character" : @{
      @"cycle" : @[ @[ @{@"property" : @"offsetY", @"keyframes" : @[ @{@"atMs" : @0, @"value" : @1}, @{@"atMs" : @1, @"value" : @0} ]} ] ],
      @"spreadMs" : @1200
    }}}
  };
  TextScene *rest = [TextScene sceneWithState:CharacterState(@"text world hello", @{}, TextTimingStill) frame:Frame.size];
  BOOL (^started)(NSUInteger, double) = ^BOOL(NSUInteger character, double elapsed) {
    TextState *state = [[TextState alloc] initWithText:@"text world hello"
                                                 style:MakeStyle(@"Helvetica Neue", 108)
                                             placement:At(Centre)
                                                  look:[TextLook lookWithJSONObject:look]
                                                timing:(TextTiming){elapsed, 5, {YES, YES}, 0}
                                             wordTimes:TextWordTimesCounted(count, 5, elapsed, 3, 0)];
    TextScene *scene = [TextScene sceneWithState:state frame:Frame.size];
    return fabs(CharacterMiddle(scene, character).y - CharacterMiddle(rest, character).y) < 1;
  };
  // 'world' is characters 4 to 8; its 'd' is due half the gap after 1.95.
  assert(!started(8, 2.1) && started(8, 2.13) && started(7, 2.1) && !started(9, 2.27));
  // 'hello' is characters 9 to 13, 0.3 seconds apart at its own pace.
  assert(started(9, 2.29) && !started(10, 2.5) && started(10, 2.6));
}

// Characters moving apart within a word that holds still each smear their
// own way: the smear reaches as far as blending whole renders does and
// softens more edges than the sharp frame has, as it would not if pixels
// followed their word.
static void testMovingCharactersSmearApart(void) {
  NSMutableDictionary *look = [@{@"motion" : @{@"in" : @{@"character" : @{
    @"cycle" : @[ From(@"offsetX", -1), From(@"offsetX", 1) ], @"spreadMs" : @200
  }}}} mutableCopy];
  float *(^render)(NSString *, double) = ^float *(NSString *blur, double exposure) {
    look[@"motionBlur"] = blur;
    RSMetal *metal = TestMetal();
    MTLTextureDescriptor *descriptor = [MTLTextureDescriptor texture2DDescriptorWithPixelFormat:MTLPixelFormatRGBA32Float
                                                                                         width:1920
                                                                                        height:1080
                                                                                     mipmapped:NO];
    descriptor.usage = MTLTextureUsageRenderTarget;
    descriptor.storageMode = MTLStorageModeShared;
    id<MTLTexture> output = [metal.device newTextureWithDescriptor:descriptor];
    assert(TextRenderExposed(CharacterState(@"WORD", look, (TextTiming){0.15, 4, {YES, YES}, exposure}), Frame.size, Frame, Frame,
                             metal, output, nil, NULL));
    float *pixels = malloc(1920 * 1080 * 4 * sizeof(float));
    [output getBytes:pixels bytesPerRow:1920 * 4 * sizeof(float) fromRegion:MTLRegionMake2D(0, 0, 1920, 1080) mipmapLevel:0];
    return pixels;
  };
  float *smeared = render(@"smear", 1.0 / 30), *blended = render(@"blend", 1.0 / 30), *sharp = render(@"smear", 0);
  Ink (^bounds)(float *) = ^Ink(float *pixels) {
    uint8_t *coverage = malloc(1920 * 1080);
    for (size_t i = 0; i < 1920 * 1080; ++i) coverage[i] = (uint8_t)lroundf(fminf(fmaxf(pixels[4 * i + 3], 0), 1) * 255);
    Ink ink = InkBounds(coverage, 1920, 1080);
    free(coverage);
    return ink;
  };
  size_t (^soft)(float *) = ^size_t(float *pixels) {
    size_t count = 0;
    for (size_t i = 0; i < 1920 * 1080; ++i) count += pixels[4 * i + 3] > 0.05f && pixels[4 * i + 3] < 0.9f;
    return count;
  };
  Ink smear = bounds(smeared), blend = bounds(blended);
  assert(labs((long)smear.left - (long)blend.left) <= 3 && labs((long)smear.right - (long)blend.right) <= 3);
  assert(soft(smeared) > 2 * soft(sharp));
  free(smeared);
  free(blended);
  free(sharp);
}

int main(void) {
  @autoreleasepool {
    testCharactersAreWhatReadersSee();
    testCharactersComeFromTheirSides();
    testCharactersComeWithTheirWord();
    testCharactersKeepTheirStepIntoTheNextWord();
    testMovingCharactersSmearApart();
    puts("CharacterTests passed");
  }
  return 0;
}
