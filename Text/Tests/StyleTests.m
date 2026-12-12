/* SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0 */
// A look's layers as the render draws them: what each covers, their order and
// colours, blurred tiles joining, boxes per block or line, motion moving the
// type, and the CPU preview matching.
#import "SceneSupport.h"
#import "TextLayers.h"
#import "TextLookJSON.h"
#import "TextPreview.h"

static TextScene *LookScene(NSString *text, NSString *lookJSON, TextTiming timing) {
  TextState *state = MakeState(text, MakeStyle(@"Helvetica Neue", 108), At(Centre),
                               [TextLook lookWithJSONString:lookJSON], timing);
  return [TextScene sceneWithState:state frame:Frame.size];
}

static TextLayers *WholeFrameLayers(TextScene *scene, CGRect *region) {
  *region = TextMarkedRegion(scene, Frame.size, Frame, Frame);
  return [TextLayers layersForScene:scene frame:Frame.size image:Frame region:*region];
}

// The coverage a layer gives the frame pixel at (x, y), counted from the
// frame's bottom-left corner.
static uint8_t CoverageAt(RSMaskLayer layer, CGRect region, int x, int y) {
  int column = x - 960 - (int)CGRectGetMinX(region), row = y - 540 - (int)CGRectGetMinY(region);
  if (column < 0 || row < 0 || column >= (int)layer.mask.width || row >= (int)layer.mask.height) return 0;
  return layer.mask.coverage[(size_t)row * layer.mask.bytesPerRow + (size_t)column];
}

static Ink LayerInk(RSMaskLayer layer) {
  NSMutableData *packed = [NSMutableData dataWithLength:layer.mask.width * layer.mask.height];
  for (NSUInteger row = 0; row < layer.mask.height; ++row)
    memcpy((uint8_t *)packed.mutableBytes + row * layer.mask.width, layer.mask.coverage + row * layer.mask.bytesPerRow,
           layer.mask.width);
  return InkBounds(packed.bytes, layer.mask.width, layer.mask.height);
}

// The outline's stroke reaches its width past the face on every side.
static void testOutlineShowsOutsideTheFace(void) {
  TextScene *scene = LookScene(@"Text", @"{\"layers\": [{\"kind\": \"outline\", \"width\": 0.1}, {\"kind\": \"face\"}]}", TextTimingStill);
  uint8_t *face = Paint(scene, FacePaint, Frame, Frame);
  size_t bytesPerRow = 1920;
  uint8_t *outline = malloc(bytesPerRow * 1080);
  assert(TextRasterize(scene, (TextPaint){TextPaintOutline, 0, {0, 0}, TextGlyphsAll, TextWordPickAll}, scene.state.look.layers[0], Frame.size, Frame,
                       Frame, outline, bytesPerRow));
  Ink faceInk = InkBounds(face, 1920, 1080), outlineInk = InkBounds(outline, 1920, 1080);
  assert(outlineInk.left + 9 < faceInk.left && outlineInk.right > faceInk.right + 9);
  assert(outlineInk.lowRow + 9 < faceInk.lowRow && outlineInk.highRow > faceInk.highRow + 9);
  free(face);
  free(outline);
}

// Masks follow the stack's order, each layer in its own colour and the face
// in the style's; an outline put in front of the face draws over it.
static void testLayersStackInOrder(void) {
  NSString *look = @"{\"layers\": [{\"kind\": \"background\", \"color\": \"#000004\"},"
                    " {\"kind\": \"shadow\", \"color\": \"#000002\", \"softness\": 0.1},"
                    " {\"kind\": \"glow\", \"color\": \"#000003\", \"radius\": 0.2},"
                    " {\"kind\": \"face\"}, {\"kind\": \"outline\", \"color\": \"#000001\", \"width\": 0.05}]}";
  CGRect region;
  TextLayers *layers = WholeFrameLayers(LookScene(@"Text", look, TextTimingStill), &region);
  assert(layers.count == 5);
  const float expected[] = {4, 2, 3, -1, 1};
  for (int i = 0; i < 5; ++i)
    if (expected[i] >= 0) assert(Near(layers.layers[i].colour.z * 255, expected[i], 0.01));
  assert(layers.layers[3].colour.x == 1 && layers.layers[3].colour.w == 1);
  CGRect plainRegion;
  assert(WholeFrameLayers(LookScene(@"Text", @"{}", TextTimingStill), &plainRegion).count == 1);
}

// A shadow falls its distance at its angle: straight down at 180, to the
// right at 90.
static void testShadowsFallAtTheirAngle(void) {
  CGRect region;
  TextLayers *face = WholeFrameLayers(LookScene(@"Text", @"{}", TextTimingStill), &region);
  Ink faceInk = LayerInk(face.layers[0]);
  CGRect downRegion, rightRegion;
  TextLayers *down = WholeFrameLayers(
      LookScene(@"Text", @"{\"layers\": [{\"kind\": \"shadow\", \"angle\": 180, \"distance\": 0.2, \"softness\": 0}]}", TextTimingStill), &downRegion);
  TextLayers *right = WholeFrameLayers(
      LookScene(@"Text", @"{\"layers\": [{\"kind\": \"shadow\", \"angle\": 90, \"distance\": 0.2, \"softness\": 0}]}", TextTimingStill), &rightRegion);
  Ink downInk = LayerInk(down.layers[0]), rightInk = LayerInk(right.layers[0]);
  double shift = 0.2 * 108;
  assert(Near((CGRectGetMinY(downRegion) + downInk.lowRow) - (CGRectGetMinY(region) + faceInk.lowRow), -shift, 1.5));
  assert(Near((CGRectGetMinX(rightRegion) + rightInk.left) - (CGRectGetMinX(region) + faceInk.left), shift, 1.5));
}

// A blurred layer drawn for two tiles matches the same layer drawn whole,
// because each tile paints a margin of its blur.
static void testBlurredTilesJoin(void) {
  NSString *look = @"{\"layers\": [{\"kind\": \"shadow\", \"distance\": 0.1, \"softness\": 0.3},"
                    " {\"kind\": \"glow\", \"radius\": 0.4}, {\"kind\": \"face\"}]}";
  TextScene *scene = LookScene(@"Text", look, TextTimingStill);
  CGRect whole;
  TextLayers *all = WholeFrameLayers(scene, &whole);
  CGRect tiles[2] = {CGRectMake(-960, -540, 1920, 545), CGRectMake(-960, 5, 1920, 535)};
  for (int t = 0; t < 2; ++t) {
    CGRect region = TextMarkedRegion(scene, Frame.size, Frame, tiles[t]);
    TextLayers *part = [TextLayers layersForScene:scene frame:Frame.size image:Frame region:region];
    assert(part.count == all.count);
    for (NSUInteger l = 0; l < part.count; ++l)
      for (int y = (int)CGRectGetMinY(region) + 540; y < (int)CGRectGetMaxY(region) + 540; y += 3)
        for (int x = (int)CGRectGetMinX(region) + 960; x < (int)CGRectGetMaxX(region) + 960; x += 3)
          assert(CoverageAt(part.layers[l], region, x, y) == CoverageAt(all.layers[l], whole, x, y));
  }
}

// A block box covers the whole text with its padding; a box per line leaves
// the space beside a short line empty.
static void testBackgroundsByBlockOrLine(void) {
  NSString *text = @"A\nmuch longer line";
  TextTiming still = TextTimingStill;
  CGRect blockRegion, linesRegion;
  TextScene *block = LookScene(text, @"{\"layers\": [{\"kind\": \"background\", \"shape\": \"block\", \"padding\": 0.1, \"radius\": 0}]}", still);
  TextScene *lines = LookScene(text, @"{\"layers\": [{\"kind\": \"background\", \"shape\": \"lines\", \"padding\": 0.1, \"radius\": 0}]}", still);
  TextLayers *blockLayers = WholeFrameLayers(block, &blockRegion), *lineLayers = WholeFrameLayers(lines, &linesRegion);
  CGRect firstLine = block.layout.lines[0].bounds;
  int besideX = (int)CGRectGetMaxX(block.layout.box) - 4, besideY = (int)CGRectGetMidY(firstLine);
  assert(CoverageAt(blockLayers.layers[0], blockRegion, besideX, besideY) == 255);
  assert(CoverageAt(lineLayers.layers[0], linesRegion, besideX, besideY) == 0);
  int inside = (int)CGRectGetMidX(firstLine);
  assert(CoverageAt(lineLayers.layers[0], linesRegion, inside, besideY) == 255);
}

// Motion moves and fades the type: at the clip's start a fading word is
// unseen, part way it is lower than at rest, and a moving scene covers the
// whole tile rather than its still bounds.
static void testMotionMovesTheType(void) {
  NSString *rise = @"{\"motion\": {\"in\": {\"word\": [{\"property\": \"offsetY\", \"keyframes\":"
                    " [{\"atMs\": 0, \"value\": 0.5}, {\"atMs\": 200, \"value\": 0}]},"
                    " {\"property\": \"opacity\", \"keyframes\": [{\"atMs\": 0, \"value\": 0}, {\"atMs\": 100, \"value\": 1}]}]}}}";
  TextMotionPlay play = {YES, YES};
  uint8_t *start = Paint(LookScene(@"Text", rise, (TextTiming){0, 4, play}), FacePaint, Frame, Frame);
  assert(InkBounds(start, 1920, 1080).empty);
  TextScene *rising = LookScene(@"Text", rise, (TextTiming){0.1, 4, play});
  assert(rising.moving && CGRectEqualToRect(TextMarkedRegion(rising, Frame.size, Frame, Frame), Frame));
  uint8_t *partWay = Paint(rising, FacePaint, Frame, Frame);
  uint8_t *rest = Paint(LookScene(@"Text", rise, (TextTiming){1, 4, play}), FacePaint, Frame, Frame);
  Ink moving = InkBounds(partWay, 1920, 1080), still = InkBounds(rest, 1920, 1080);
  assert(Near((double)still.lowRow - moving.lowRow, 0.25 * 108, 2));
  assert(!LookScene(@"Text", rise, (TextTiming){1, 4, play}).moving);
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
  uint8_t *turned = Paint(LookScene(@"Wide", turn, (TextTiming){0.5, 4, play}), FacePaint, Frame, Frame);
  uint8_t *flat = Paint(LookScene(@"Wide", @"{}", TextTimingStill), FacePaint, Frame, Frame);
  Ink turnedInk = InkBounds(turned, 1920, 1080), flatInk = InkBounds(flat, 1920, 1080);
  double turnedWidth = turnedInk.right - turnedInk.left, flatWidth = flatInk.right - flatInk.left;
  assert(Near(turnedWidth, flatWidth / 2, 3));
  assert(Near((turnedInk.left + turnedInk.right) / 2.0, (flatInk.left + flatInk.right) / 2.0, 2));
  assert(turnedInk.lowRow == flatInk.lowRow && turnedInk.highRow == flatInk.highRow);
  free(turned);
  free(flat);
}

// Accented words take the accent's face and size, and a coloured accent paints
// them as a mask of their own in its colour; without a colour they stay in
// the face's one mask.
static void testAccentsTakeTheirFaceAndColour(void) {
  NSString *coloured = @"{\"accent\": {\"font\": \"HelveticaNeue-Bold\", \"scale\": 2, \"color\": \"#ff0000\"}}";
  TextState *state = MakeState(@"small *BIG*", MakeStyle(@"Helvetica Neue", 80), At(Centre),
                               [TextLook lookWithJSONString:coloured], TextTimingStill);
  TextScene *scene = [TextScene sceneWithState:state frame:Frame.size];
  CGRect region;
  TextLayers *layers = WholeFrameLayers(scene, &region);
  assert(layers.count == 2 && layers.layers[0].colour.x == 1 && layers.layers[0].colour.y == 1);
  assert(layers.layers[1].colour.x == 1 && layers.layers[1].colour.y == 0);
  Ink plain = LayerInk(layers.layers[0]), accent = LayerInk(layers.layers[1]);
  assert(accent.highRow - accent.lowRow > 1.7 * (plain.highRow - plain.lowRow));
  assert(accent.left > plain.right);
  TextState *plainAccent = MakeState(@"small *BIG*", MakeStyle(@"Helvetica Neue", 80), At(Centre),
                                     [TextLook lookWithJSONString:@"{\"accent\": {\"scale\": 2}}"], TextTimingStill);
  assert(WholeFrameLayers([TextScene sceneWithState:plainAccent frame:Frame.size], &region).count == 1);
  // A look with no accent sets marked words like the rest.
  TextState *none = MakeState(@"small *BIG*", MakeStyle(@"Helvetica Neue", 80), At(Centre), [TextLook plain], TextTimingStill);
  TextLayout *flat = [none layoutForFrame:Frame.size], *raised = [state layoutForFrame:Frame.size];
  assert(CGRectGetHeight(raised.box) > 1.5 * CGRectGetHeight(flat.box));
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
    CGFloat unit = alignment * 0.5;
    assert(Near(CGRectGetMinX(stepped.box) + unit * CGRectGetWidth(stepped.box), 960, 0.5));
  }
}

// The preview composites the same layers the right way up: a red box's top
// edge sits above the type, with nothing above the box.
static void testPreviewMatchesTheLayers(void) {
  TextState *state = MakeState(@"Text", MakeStyle(@"Helvetica Neue", 108), At(Centre),
                               [TextLook lookWithJSONString:@"{\"layers\": [{\"kind\": \"background\", \"color\": \"#ff0000\", \"padding\": 0.3, \"radius\": 0}, {\"kind\": \"face\"}]}"],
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
    testBlurredTilesJoin();
    testBackgroundsByBlockOrLine();
    testMotionMovesTheType();
    testTurnsNarrowTheWord();
    testAccentsTakeTheirFaceAndColour();
    testStaircasesStepTheLines();
    testPreviewMatchesTheLayers();
  }
  puts("StyleTests passed");
  return 0;
}
