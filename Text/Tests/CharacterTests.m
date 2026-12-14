/* SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0 */
// Characters moving on their own: what a character is, each taking its set
// of the cycle, word by word as its word is said, and blurred whole.
#import "SceneSupport.h"
#import "TextLookJSON.h"
#import "TextMotionBlur.h"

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

// A frame where characters move on their own blends rather than smears,
// as the smear moves pixels by word: a smearing look draws it as the same
// look blending does.
static void testMovingCharactersBlend(void) {
  NSMutableDictionary *look = [@{@"motion" : @{@"in" : @{@"character" : @{
    @"cycle" : @[ From(@"offsetX", -1), From(@"offsetX", 1) ], @"spreadMs" : @200
  }}}} mutableCopy];
  float *(^render)(NSString *) = ^float *(NSString *blur) {
    look[@"motionBlur"] = blur;
    RSMetal *metal = TestMetal();
    MTLTextureDescriptor *descriptor = [MTLTextureDescriptor texture2DDescriptorWithPixelFormat:MTLPixelFormatRGBA32Float
                                                                                         width:1920
                                                                                        height:1080
                                                                                     mipmapped:NO];
    descriptor.usage = MTLTextureUsageRenderTarget;
    descriptor.storageMode = MTLStorageModeShared;
    id<MTLTexture> output = [metal.device newTextureWithDescriptor:descriptor];
    assert(TextRenderExposed(CharacterState(@"WORD", look, (TextTiming){0.15, 4, {YES, YES}, 1.0 / 30}), Frame.size, Frame, Frame,
                             metal, output, nil, NULL));
    float *pixels = malloc(1920 * 1080 * 4 * sizeof(float));
    [output getBytes:pixels bytesPerRow:1920 * 4 * sizeof(float) fromRegion:MTLRegionMake2D(0, 0, 1920, 1080) mipmapLevel:0];
    return pixels;
  };
  float *smeared = render(@"smear"), *blended = render(@"blend");
  size_t inked = 0;
  for (size_t i = 0; i < 1920 * 1080; ++i) {
    assert(fabsf(smeared[4 * i + 3] - blended[4 * i + 3]) < 1e-4f);
    inked += blended[4 * i + 3] > 0.5f;
  }
  assert(inked > 1000);
  free(smeared);
  free(blended);
}

int main(void) {
  @autoreleasepool {
    testCharactersAreWhatReadersSee();
    testCharactersComeFromTheirSides();
    testCharactersComeWithTheirWord();
    testMovingCharactersBlend();
    puts("CharacterTests passed");
  }
  return 0;
}
