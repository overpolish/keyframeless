/* SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0 */
// The built-in layers as the GPU draws them: what each covers, their order
// and colours, tiles joining, boxes per block or line, motion moving the
// type, accents in their colour, and the preview matching the render.
#import "SceneSupport.h"
#import "TextLookJSON.h"

static TextScene *LookScene(NSString *text, NSString *lookJSON, TextTiming timing) {
  TextState *state = MakeState(text, MakeStyle(@"Helvetica Neue", 108), At(Centre),
                               [TextLook lookWithJSONString:lookJSON], timing);
  return [TextScene sceneWithState:state frame:Frame.size];
}

static Ink LookInk(NSString *text, NSString *lookJSON) {
  uint8_t *coverage = Paint(LookScene(text, lookJSON, TextTimingStill), Frame, Frame);
  Ink ink = InkBounds(coverage, 1920, 1080);
  free(coverage);
  return ink;
}

// A frame pixel the face covers fully, inside `box`.
static CGPoint SolidPixel(TextScene *scene, CGRect box) {
  uint8_t *coverage = Paint(scene, Frame, Frame);
  for (int y = (int)CGRectGetMinY(box); y < (int)CGRectGetMaxY(box); ++y)
    for (int x = (int)CGRectGetMinX(box); x < (int)CGRectGetMaxX(box); ++x)
      if (coverage[y * 1920 + x] == 255 && coverage[y * 1920 + x + 3] == 255 && coverage[(y + 3) * 1920 + x] == 255) {
        free(coverage);
        return CGPointMake(x + 1, y + 1);
      }
  assert(!"no solid pixel");
  return CGPointZero;
}

// The outline's line reaches its width past the face on every side.
static void testOutlineShowsOutsideTheFace(void) {
  Ink face = LookInk(@"Text", @"{}");
  Ink outlined = LookInk(@"Text", @"{\"layers\": [{\"shader\": \"outline\", \"values\": {\"uWidth\": 0.1}}, {\"shader\": \"face\"}]}");
  assert(Near((double)face.left - outlined.left, 10.8, 1.5) && Near((double)outlined.right - face.right, 10.8, 1.5));
  assert(Near((double)face.lowRow - outlined.lowRow, 10.8, 1.5) && Near((double)outlined.highRow - face.highRow, 10.8, 1.5));
}

// Layers draw back to front, each over what is below in its own colour: an
// outline put in front of the face covers it, a box shows past the type, and
// nothing is drawn past the box.
static void testLayersStackInOrder(void) {
  NSString *look = @"{\"layers\": [{\"shader\": \"background\", \"values\": {\"uColor\": \"#0000ff\", \"uPadding\": 0.3}},"
                    " {\"shader\": \"face\"}, {\"shader\": \"outline\", \"values\": {\"uColor\": \"#ff0000\", \"uWidth\": 0.05}}]}";
  TextScene *scene = LookScene(@"Text", look, TextTimingStill);
  CGPoint solid = SolidPixel(LookScene(@"Text", @"{}", TextTimingStill), scene.layout.box);
  float *pixels = Render(scene, Frame, Frame);
  simd_float4 onType = PixelAt(pixels, (int)solid.x, (int)solid.y);
  CGRect box = scene.layout.box;
  simd_float4 inBox = PixelAt(pixels, (int)CGRectGetMinX(box) - 10, (int)CGRectGetMidY(box));
  simd_float4 outside = PixelAt(pixels, (int)CGRectGetMinX(box) - 60, (int)CGRectGetMidY(box));
  assert(Near(onType.x, 1, 0.01) && Near(onType.y, 0, 0.01) && Near(onType.w, 1, 0.01));
  assert(Near(inBox.z, 1, 0.01) && Near(inBox.x, 0, 0.01) && outside.w == 0);
  free(pixels);
}

// A shadow falls its distance at its angle: straight down at 180, to the
// right at 90.
static void testShadowsFallAtTheirAngle(void) {
  Ink face = LookInk(@"Text", @"{}");
  Ink down = LookInk(@"Text", @"{\"layers\": [{\"shader\": \"shadow\", \"values\": {\"uAngle\": 180, \"uDistance\": 0.2, \"uSoftness\": 0}}]}");
  Ink right = LookInk(@"Text", @"{\"layers\": [{\"shader\": \"shadow\", \"values\": {\"uAngle\": 90, \"uDistance\": 0.2, \"uSoftness\": 0}}]}");
  double shift = 0.2 * 108;
  assert(Near((double)face.lowRow - down.lowRow, shift, 1.5) && Near((double)right.left - face.left, shift, 1.5));
}

// Soft layers drawn for two tiles match the same layers drawn whole.
static void testSoftTilesJoin(void) {
  NSString *look = @"{\"layers\": [{\"shader\": \"shadow\", \"values\": {\"uDistance\": 0.1, \"uSoftness\": 0.3}},"
                    " {\"shader\": \"glow\", \"values\": {\"uRadius\": 0.4}}, {\"shader\": \"face\"}]}";
  TextScene *scene = LookScene(@"Text", look, TextTimingStill);
  uint8_t *whole = Paint(scene, Frame, Frame);
  CGRect tiles[2] = {CGRectMake(-960, -540, 1920, 545), CGRectMake(-960, 5, 1920, 535)};
  for (int t = 0; t < 2; ++t) {
    uint8_t *part = Paint(scene, Frame, tiles[t]);
    size_t first = (size_t)(CGRectGetMinY(tiles[t]) + 540) * 1920;
    for (size_t i = 0; i < 1920 * (size_t)CGRectGetHeight(tiles[t]); ++i) assert(abs((int)part[i] - (int)whole[first + i]) <= 1);
    free(part);
  }
  free(whole);
}

// A block box covers the whole text with its padding; a box per line leaves
// the space beside a short line empty.
static void testBackgroundsByBlockOrLine(void) {
  NSString *text = @"A\nmuch longer line";
  TextScene *block = LookScene(text, @"{\"layers\": [{\"shader\": \"background\", \"values\": {\"uPadding\": 0.1, \"uRadius\": 0}}]}", TextTimingStill);
  TextScene *lines = LookScene(text, @"{\"layers\": [{\"shader\": \"background\", \"values\": {\"uPadding\": 0.1, \"uRadius\": 0, \"uPerLine\": true}}]}", TextTimingStill);
  uint8_t *blockCoverage = Paint(block, Frame, Frame), *lineCoverage = Paint(lines, Frame, Frame);
  CGRect firstLine = block.layout.lines[0].bounds;
  int besideX = (int)CGRectGetMaxX(block.layout.box) - 4, besideY = (int)CGRectGetMidY(firstLine);
  int inside = (int)CGRectGetMidX(firstLine);
  assert(blockCoverage[besideY * 1920 + besideX] == 158 && lineCoverage[besideY * 1920 + besideX] == 0);
  assert(lineCoverage[besideY * 1920 + inside] == 158);
  free(blockCoverage);
  free(lineCoverage);
}

// Motion moves and fades the type: at the clip's start a fading word is
// unseen, and part way it is lower than at rest.
static void testMotionMovesTheType(void) {
  NSString *rise = @"{\"motion\": {\"in\": {\"word\": [{\"property\": \"offsetY\", \"keyframes\":"
                    " [{\"atMs\": 0, \"value\": 0.5}, {\"atMs\": 200, \"value\": 0}]},"
                    " {\"property\": \"opacity\", \"keyframes\": [{\"atMs\": 0, \"value\": 0}, {\"atMs\": 100, \"value\": 1}]}]}}}";
  TextMotionPlay play = {YES, YES};
  uint8_t *start = Paint(LookScene(@"Text", rise, (TextTiming){0, 4, play, 0}), Frame, Frame);
  assert(InkBounds(start, 1920, 1080).empty);
  uint8_t *partWay = Paint(LookScene(@"Text", rise, (TextTiming){0.1, 4, play, 0}), Frame, Frame);
  uint8_t *rest = Paint(LookScene(@"Text", rise, (TextTiming){1, 4, play, 0}), Frame, Frame);
  Ink moving = InkBounds(partWay, 1920, 1080), still = InkBounds(rest, 1920, 1080);
  assert(Near((double)still.lowRow - moving.lowRow, 0.25 * 108, 2));
  free(start);
  free(partWay);
  free(rest);
}

// A word turned about its vertical axis narrows by the turn's cosine about
// its own centre: at 60 degrees it is half as wide, and its centre stays.
static void testTurnsNarrowTheWord(void) {
  NSString *turn = @"{\"motion\": {\"in\": {\"word\": [{\"property\": \"rotateY\", \"keyframes\":"
                    " [{\"atMs\": 0, \"value\": 60}, {\"atMs\": 1000, \"value\": 60}]}]}}}";
  TextMotionPlay play = {YES, NO};
  uint8_t *turned = Paint(LookScene(@"Wide", turn, (TextTiming){0.5, 4, play, 0}), Frame, Frame);
  uint8_t *flat = Paint(LookScene(@"Wide", @"{}", TextTimingStill), Frame, Frame);
  Ink turnedInk = InkBounds(turned, 1920, 1080), flatInk = InkBounds(flat, 1920, 1080);
  assert(Near(turnedInk.right - turnedInk.left, (flatInk.right - flatInk.left) / 2.0, 3));
  assert(Near((turnedInk.left + turnedInk.right) / 2.0, (flatInk.left + flatInk.right) / 2.0, 2));
  assert(turnedInk.lowRow == flatInk.lowRow && turnedInk.highRow == flatInk.highRow);
  free(turned);
  free(flat);
}

// Accented words take the accent's face, size and colour; without a colour
// they keep the face's.
static void testAccentsTakeTheirFaceAndColour(void) {
  NSString *coloured = @"{\"accent\": {\"font\": \"HelveticaNeue-Bold\", \"scale\": 2, \"color\": \"#ff0000\"}}";
  TextState *state = MakeState(@"small *BIG*", MakeStyle(@"Helvetica Neue", 80), At(Centre),
                               [TextLook lookWithJSONString:coloured], TextTimingStill);
  TextScene *scene = [TextScene sceneWithState:state frame:Frame.size];
  NSArray<TextWord *> *words = scene.layout.words;
  CGPoint plain = SolidPixel(scene, words[0].bounds), accent = SolidPixel(scene, words[1].bounds);
  float *pixels = Render(scene, Frame, Frame);
  simd_float4 plainColour = PixelAt(pixels, (int)plain.x, (int)plain.y), accentColour = PixelAt(pixels, (int)accent.x, (int)accent.y);
  assert(Near(plainColour.y, 1, 0.01) && Near(accentColour.x, 1, 0.01) && Near(accentColour.y, 0, 0.01));
  free(pixels);
  // Rows with ink across each word's columns.
  uint8_t *coverage = Paint(scene, Frame, Frame);
  int heights[2] = {0, 0};
  for (int w = 0; w < 2; ++w) {
    int low = 1080, high = -1;
    for (int y = 0; y < 1080; ++y)
      for (int x = (int)CGRectGetMinX(words[w].bounds); x < (int)CGRectGetMaxX(words[w].bounds); ++x)
        if (coverage[y * 1920 + x]) {
          low = MIN(low, y);
          high = MAX(high, y);
        }
    heights[w] = high - low;
  }
  free(coverage);
  assert(heights[1] > 1.7 * heights[0]);
  TextState *none = MakeState(@"small *BIG*", MakeStyle(@"Helvetica Neue", 80), At(Centre), [TextLook plain], TextTimingStill);
  assert(CGRectGetHeight([state layoutForFrame:Frame.size].box) > 1.5 * CGRectGetHeight([none layoutForFrame:Frame.size].box));
}

// A staircase starts each line a step further along, growing the box by the
// steps while its anchor stays where Position puts it.
static void testStaircasesStepTheLines(void) {
  TextStyle *style = MakeStyle(@"Helvetica Neue", 80);
  NSString *stairs = @"{\"arrangement\": \"staircase\", \"step\": 1}";
  for (TextAlignment alignment = TextAlignmentLeft; alignment <= TextAlignmentRight; ++alignment) {
    TextPlacement placement = Aligned(Centre, 0, alignment, TextAnchorMiddle);
    TextLayout *flat = [MakeState(@"One\nTwo\nSix", style, placement, [TextLook plain], TextTimingStill) layoutForFrame:Frame.size];
    TextLayout *stepped = [MakeState(@"One\nTwo\nSix", style, placement, [TextLook lookWithJSONString:stairs], TextTimingStill)
        layoutForFrame:Frame.size];
    assert(Near(CGRectGetWidth(stepped.box), CGRectGetWidth(flat.box) + 160, 0.5));
    assert(Near(stepped.lines[1].baseline.x - stepped.lines[0].baseline.x, flat.lines[1].baseline.x - flat.lines[0].baseline.x + 80, 0.5));
    assert(Near(CGRectGetMinX(stepped.box) + alignment * 0.5 * CGRectGetWidth(stepped.box), 960, 0.5));
  }
}

// The preview renders the same layers the right way up: a red box's top edge
// sits above the type, with nothing above the box.
static void testPreviewMatchesTheRender(void) {
  TextState *state = MakeState(@"Text", MakeStyle(@"Helvetica Neue", 108), At(Centre),
                               [TextLook lookWithJSONString:@"{\"layers\": [{\"shader\": \"background\", \"values\": {\"uColor\": \"#ff0000\", \"uPadding\": 0.3, \"uRadius\": 0}}, {\"shader\": \"face\"}]}"],
                               TextTimingStill);
  CGImageRef image = TextPreviewCreateImage(state, Frame.size, CGSizeMake(480, 270));
  assert(image && CGImageGetWidth(image) == 480);
  uint8_t pixels[480 * 270 * 4];
  CGColorSpaceRef sRGB = CGColorSpaceCreateWithName(kCGColorSpaceSRGB);
  CGContextRef context = CGBitmapContextCreate(pixels, 480, 270, 8, 480 * 4, sRGB, (CGBitmapInfo)kCGImageAlphaPremultipliedLast);
  CGContextDrawImage(context, CGRectMake(0, 0, 480, 270), image);
  TextScene *scene = [TextScene sceneWithState:state frame:Frame.size];
  // The box's top in the preview's rows, which run from its top down.
  double boxTop = 270 - (CGRectGetMaxY(scene.layout.box) + 0.3 * 108) / 4;
  const uint8_t *inBox = pixels + ((int)boxTop + 3) * 480 * 4 + 240 * 4;
  const uint8_t *aboveBox = pixels + ((int)boxTop - 3) * 480 * 4 + 240 * 4;
  assert(inBox[0] == 255 && inBox[1] == 0 && inBox[3] == 255 && aboveBox[3] == 0);
  CGContextRelease(context);
  CGColorSpaceRelease(sRGB);
  CGImageRelease(image);
}

int main(void) {
  @autoreleasepool {
    testOutlineShowsOutsideTheFace();
    testLayersStackInOrder();
    testShadowsFallAtTheirAngle();
    testSoftTilesJoin();
    testBackgroundsByBlockOrLine();
    testMotionMovesTheType();
    testTurnsNarrowTheWord();
    testAccentsTakeTheirFaceAndColour();
    testStaircasesStepTheLines();
    testPreviewMatchesTheRender();
  }
  puts("StyleTests passed");
  return 0;
}
