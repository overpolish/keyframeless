/* SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0 */
#import "TextLayout.h"
#import "TextRaster.h"
#import "TextState.h"

#import <assert.h>
#import <stdio.h>
#import <stdlib.h>
#import <string.h>

typedef struct {
  size_t left, right, lowRow, highRow; // Rows counted up from the buffer's first row.
  BOOL empty;
} Ink;

static const CGPoint Centre = {0.5, 0.5};

// A frame that does not start at the origin, so tile offsets are exercised.
static const CGRect Frame = {{-960, -540}, {1920, 1080}};

static TextStyle *MakeStyle(NSString *font, CGFloat size) {
  return [[TextStyle alloc] initWithFontName:font size:size colour:(TextColour){1, 1, 1, 1}];
}

// Draws `text` for a frame of Frame's full-resolution size rendered as `image`.
static TextPlacement At(CGPoint position) {
  return (TextPlacement){position, 0};
}

static uint8_t *RasterizeStyled(NSString *text, TextStyle *style, CGPoint position, CGRect image, CGRect tile) {
  size_t bytesPerRow = (size_t)CGRectGetWidth(tile);
  uint8_t *pixels = malloc(bytesPerRow * (size_t)CGRectGetHeight(tile));
  memset(pixels, 0xAB, bytesPerRow * (size_t)CGRectGetHeight(tile));
  assert(TextRasterizeTile(text, style, At(position), Frame.size, image, tile, pixels, bytesPerRow));
  return pixels;
}

static uint8_t *RasterizeAt(NSString *text, CGPoint position, CGRect image, CGRect tile) {
  return RasterizeStyled(text, MakeStyle(@"Helvetica Neue", 108), position, image, tile);
}

static uint8_t *Rasterize(NSString *text, CGRect image, CGRect tile) {
  return RasterizeAt(text, Centre, image, tile);
}

static Ink InkBounds(const uint8_t *pixels, size_t width, size_t height) {
  Ink ink = {width, 0, height, 0, YES};
  for (size_t y = 0; y < height; y++)
    for (size_t x = 0; x < width; x++) {
      if (!pixels[y * width + x]) continue;
      ink.empty = NO;
      if (x < ink.left) ink.left = x;
      if (x > ink.right) ink.right = x;
      if (y < ink.lowRow) ink.lowRow = y;
      if (y > ink.highRow) ink.highRow = y;
    }
  return ink;
}

static void testTextIsCentred(void) {
  uint8_t *pixels = Rasterize(@"Text", Frame, Frame);
  Ink ink = InkBounds(pixels, 1920, 1080);
  assert(!ink.empty);
  double centreX = (ink.left + ink.right) / 2.0, centreY = (ink.lowRow + ink.highRow) / 2.0;
  assert(centreX > 940 && centreX < 980);
  assert(centreY > 520 && centreY < 560);
  // The cap height of a 108 pixel face.
  assert(ink.highRow - ink.lowRow > 50 && ink.highRow - ink.lowRow < 110);
  free(pixels);
}

// The host may split a frame into tiles; drawn one by one and put back
// together they must match the frame drawn whole.
static void testTilesJoinIntoTheWholeFrame(void) {
  uint8_t *whole = Rasterize(@"Text\nacross two lines", Frame, Frame);
  size_t bytesPerRow = 1920;
  const CGFloat bands[] = {-540, -317, -11, 0, 263, 540};
  for (size_t i = 0; i + 1 < sizeof(bands) / sizeof(bands[0]); i++) {
    CGRect tile = CGRectMake(-960, bands[i], 1920, bands[i + 1] - bands[i]);
    uint8_t *part = Rasterize(@"Text\nacross two lines", Frame, tile);
    // The buffer's first row is the tile's bottom, this far above the frame's bottom.
    size_t firstRow = (size_t)(bands[i] + 540);
    assert(!memcmp(part, whole + firstRow * bytesPerRow, bytesPerRow * (size_t)CGRectGetHeight(tile)));
    free(part);
  }
  free(whole);
}

// A half-resolution preview must show the same picture at half the size.
static void testTypeScalesWithPreviewResolution(void) {
  uint8_t *full = Rasterize(@"Text", Frame, Frame);
  CGRect half = CGRectMake(-480, -270, 960, 540);
  uint8_t *reduced = Rasterize(@"Text", half, half);
  // Frame size stays full resolution: only the image shrinks.
  Ink a = InkBounds(full, 1920, 1080), b = InkBounds(reduced, 960, 540);
  double ratio = (double)(b.right - b.left) / (double)(a.right - a.left);
  assert(ratio > 0.47 && ratio < 0.53);
  free(full);
  free(reduced);
}

static void testEmptyTextClearsTheTile(void) {
  uint8_t *pixels = Rasterize(@"", Frame, CGRectMake(-960, -540, 1920, 64));
  for (size_t i = 0; i < 1920 * 64; i++) assert(!pixels[i]);
  free(pixels);
}

// FxPlug textures start at the bottom row, so the first line of text, at the
// top of the frame, belongs in the later rows. Upside-down text in the host
// came from storing the top row first.
static void testFirstLineIsAtTheTop(void) {
  uint8_t *pixels = Rasterize(@"Text\nacross two lines", Frame, Frame);
  Ink upper = InkBounds(pixels + 540 * 1920, 1920, 540), lower = InkBounds(pixels, 1920, 540);
  assert(!upper.empty && !lower.empty);
  // "Text" is the narrower line.
  assert(upper.right - upper.left < lower.right - lower.left);
  free(pixels);
}

// The on-screen control draws the layout's box, so every pixel the render
// draws has to fall inside it, wherever the text is placed. The render only
// draws inside the draw bounds, so none may fall outside those either.
static void testBoxEnclosesTheDrawnText(void) {
  const CGPoint positions[] = {{0.5, 0.5}, {0.25, 0.8}, {0.9, 0.1}};
  for (size_t i = 0; i < 3; i++) {
    uint8_t *pixels = RasterizeAt(@"Wrapped jig\nQy", positions[i], Frame, Frame);
    Ink ink = InkBounds(pixels, 1920, 1080);
    // Frame space starts at the frame's bottom-left corner, as the buffer does.
    CGRect box = TextLayoutBox(@"Wrapped jig\nQy", MakeStyle(@"Helvetica Neue", 108), Frame.size, At(positions[i]));
    CGRect drawn = TextLayoutDrawBounds(@"Wrapped jig\nQy", MakeStyle(@"Helvetica Neue", 108), Frame.size, At(positions[i]));
    assert(!ink.empty);
    assert(ink.left + 1 >= CGRectGetMinX(box) && ink.right <= CGRectGetMaxX(box) + 1);
    assert(ink.lowRow + 1 >= CGRectGetMinY(box) && ink.highRow <= CGRectGetMaxY(box) + 1);
    assert(ink.left >= CGRectGetMinX(drawn) && ink.right < CGRectGetMaxX(drawn));
    assert(ink.lowRow >= CGRectGetMinY(drawn) && ink.highRow < CGRectGetMaxY(drawn));
    free(pixels);
  }
}

static void testBoxIsCentredOnThePosition(void) {
  TextStyle *style = MakeStyle(@"Helvetica Neue", 108);
  CGRect box = TextLayoutBox(@"Text", style, Frame.size, At(CGPointMake(0.25, 0.75)));
  assert(fabs(CGRectGetMidX(box) - 480) <= 1 && fabs(CGRectGetMidY(box) - 810) <= 1);
  assert(CGRectIsNull(TextLayoutBox(@"", style, Frame.size, At(Centre))));
  assert(CGRectIsNull(TextLayoutBox(@"Text", MakeStyle(@"Helvetica Neue", 0), Frame.size, At(Centre))));
}

// The font menu's value may be a family, a full name or a PostScript name, and
// a font missing from this Mac must not come back as Core Text's substitute.
static void testFontsAreFoundByAnyName(void) {
  NSArray<NSString *> *names = @[ @"Helvetica Neue", @"Helvetica Neue Bold", @"HelveticaNeue-Bold", @"helvetica neue" ];
  NSArray<NSString *> *faces = @[ @"HelveticaNeue", @"HelveticaNeue-Bold", @"HelveticaNeue-Bold", @"HelveticaNeue" ];
  for (NSUInteger i = 0; i < names.count; i++) {
    CTFontRef font = TextFontNamed(names[i], 20);
    assert(font);
    NSString *postScript = CFBridgingRelease(CTFontCopyPostScriptName(font));
    assert([postScript isEqualToString:faces[i]] && CTFontGetSize(font) == 20);
    CFRelease(font);
  }
  assert(!TextFontNamed(@"No Such Font Anywhere", 20));
  assert(!TextFontNamed(@"", 20));
  // A style naming a missing font still draws, in the system font.
  uint8_t *pixels = RasterizeStyled(@"Text", MakeStyle(@"No Such Font Anywhere", 108), Centre, Frame, Frame);
  assert(!InkBounds(pixels, 1920, 1080).empty);
  free(pixels);
}

// Size is the type size in frame pixels, so doubling it doubles the ink, and
// the font decides the shapes.
static void testStyleSetsSizeAndShape(void) {
  uint8_t *small = RasterizeStyled(@"Text", MakeStyle(@"Helvetica Neue", 100), Centre, Frame, Frame);
  uint8_t *large = RasterizeStyled(@"Text", MakeStyle(@"Helvetica Neue", 200), Centre, Frame, Frame);
  Ink a = InkBounds(small, 1920, 1080), b = InkBounds(large, 1920, 1080);
  double ratio = (double)(b.highRow - b.lowRow) / (double)(a.highRow - a.lowRow);
  assert(ratio > 1.9 && ratio < 2.1);
  free(small);
  free(large);
  CGRect sans = TextLayoutBox(@"iiii", MakeStyle(@"Helvetica Neue", 100), Frame.size, At(Centre));
  CGRect mono = TextLayoutBox(@"iiii", MakeStyle(@"Courier", 100), Frame.size, At(Centre));
  assert(CGRectGetWidth(mono) > CGRectGetWidth(sans) * 1.5);
}

// The render reads the text state from data the plugin wrote at another time,
// so every field has to survive the trip, and anything else is refused.
static void testStateSurvivesTheTripToTheRender(void) {
  TextStyle *style = [[TextStyle alloc] initWithFontName:@"Courier" size:72.5 colour:(TextColour){0.2, 0.4, 0.6, 0.8}];
  TextState *state = [[TextState alloc] initWithText:@"Two\nlines"
                                               style:style
                                           placement:(TextPlacement){{0.25, 0.8}, 640}];
  TextState *copy = [TextState stateWithData:state.data];
  assert([copy.text isEqualToString:@"Two\nlines"] && [copy.style.fontName isEqualToString:@"Courier"]);
  TextPlacement placement = copy.placement;
  assert(copy.style.size == 72.5 && placement.position.x == 0.25 && placement.position.y == 0.8 && placement.width == 640);
  TextColour colour = copy.style.colour;
  assert(colour.red == 0.2 && colour.green == 0.4 && colour.blue == 0.6 && colour.alpha == 0.8);
  assert(![TextState stateWithData:[@"Text" dataUsingEncoding:NSUTF8StringEncoding]]);
  NSData *partial = [NSPropertyListSerialization dataWithPropertyList:@{@"text" : @"Text"}
                                                               format:NSPropertyListBinaryFormat_v1_0
                                                              options:0
                                                                error:NULL];
  assert(![TextState stateWithData:partial]);
}

// A set width is the box's width, and lines wrap to it, so narrowing it
// stacks more lines; without one the box fits the longest line.
static void testWidthWrapsTheLines(void) {
  TextStyle *style = MakeStyle(@"Helvetica Neue", 100);
  NSString *text = @"Three short words";
  CGRect fitted = TextLayoutBox(text, style, Frame.size, At(Centre));
  CGRect wide = TextLayoutBox(text, style, Frame.size, (TextPlacement){Centre, 1500});
  CGRect narrow = TextLayoutBox(text, style, Frame.size, (TextPlacement){Centre, 400});
  assert(CGRectGetWidth(wide) == 1500 && CGRectGetWidth(narrow) == 400);
  assert(CGRectGetHeight(wide) == CGRectGetHeight(fitted) && CGRectGetHeight(narrow) > 2 * CGRectGetHeight(fitted));
  assert(fabs(CGRectGetMidX(narrow) - 960) < 1 && fabs(CGRectGetMidY(narrow) - 540) < 1);
  // The drawing wraps with the box: the ink of the narrow box stays inside it.
  TextPlacement placement = {Centre, 400};
  size_t bytesPerRow = 1920;
  uint8_t *pixels = malloc(bytesPerRow * 1080);
  assert(TextRasterizeTile(text, style, placement, Frame.size, Frame, Frame, pixels, bytesPerRow));
  Ink ink = InkBounds(pixels, 1920, 1080);
  assert(ink.left + 1 >= CGRectGetMinX(narrow) && ink.right <= CGRectGetMaxX(narrow) + 1);
  assert(ink.lowRow + 1 >= CGRectGetMinY(narrow) && ink.highRow <= CGRectGetMaxY(narrow) + 1);
  free(pixels);
}

int main(void) {
  @autoreleasepool {
    testTextIsCentred();
    testTilesJoinIntoTheWholeFrame();
    testFirstLineIsAtTheTop();
    testTypeScalesWithPreviewResolution();
    testEmptyTextClearsTheTile();
    testBoxEnclosesTheDrawnText();
    testBoxIsCentredOnThePosition();
    testFontsAreFoundByAnyName();
    testStyleSetsSizeAndShape();
    testStateSurvivesTheTripToTheRender();
    testWidthWrapsTheLines();
  }
  puts("LayoutTests passed");
  return 0;
}
