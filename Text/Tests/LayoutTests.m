/* SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0 */
#import "TestSupport.h"
#import "TextLookJSON.h"
#import "TextState.h"

static NSString *const ThreeLines = @"A\nmuch longer line\nmiddle";

// Centred and middle-anchored, the box's centre is Position. Empty text and a
// size of 0 lay out nothing.
static void testBoxIsCentredOnThePosition(void) {
  TextStyle *style = MakeStyle(@"Helvetica Neue", 108);
  CGRect box = Layout(@"Text", style, At(CGPointMake(0.25, 0.75))).box;
  assert(Near(CGRectGetMidX(box), 480, 1) && Near(CGRectGetMidY(box), 810, 1));
  assert(!Layout(@"", style, At(Centre)));
  assert(!Layout(@"Text", MakeStyle(@"Helvetica Neue", 0), At(Centre)));
}

// Position holds the side of the box the alignment names and the edge the
// anchor names, and the lines line up on that side.
static void testAlignmentAndAnchorPlaceTheBox(void) {
  TextStyle *style = MakeStyle(@"Helvetica Neue", 80);
  CGPoint point = {0.3, 0.6}, at = {576, 648};
  TextLayout *left = Layout(ThreeLines, style, Aligned(point, 0, TextAlignmentLeft, TextAnchorTop));
  assert(Near(CGRectGetMinX(left.box), at.x, 0.01) && Near(CGRectGetMaxY(left.box), at.y, 0.01));
  for (TextLine *line in left.lines) assert(Near(CGRectGetMinX(line.bounds), CGRectGetMinX(left.box), 0.5));

  TextLayout *right = Layout(ThreeLines, style, Aligned(point, 0, TextAlignmentRight, TextAnchorBottom));
  assert(Near(CGRectGetMaxX(right.box), at.x, 0.01) && Near(CGRectGetMinY(right.box), at.y, 0.01));
  for (TextLine *line in right.lines) assert(Near(CGRectGetMaxX(line.bounds), CGRectGetMaxX(right.box), 1));

  TextLayout *centre = Layout(ThreeLines, style, Aligned(point, 0, TextAlignmentCentre, TextAnchorMiddle));
  assert(Near(CGRectGetMidX(centre.box), at.x, 0.5) && Near(CGRectGetMidY(centre.box), at.y, 0.5));
  for (TextLine *line in centre.lines) assert(Near(CGRectGetMidX(line.bounds), CGRectGetMidX(centre.box), 1));
  // The same lines, the same box size, whatever the placement.
  assert(Near(CGRectGetHeight(left.box), CGRectGetHeight(right.box), 0.01) && left.lines.count == 3);
}

// The box spans what the letters reach, not the font's line height: capitals
// run from the baseline to cap height in any font, so Middle centres them and
// a word's box sits evenly around them, and a line with descenders reaches
// down to them. Fonts leave different room above and below their capitals:
// DIN Condensed's ascent is its cap height, Helvetica's well above it.
static void testBoxesSpanTheLetters(void) {
  for (NSString *font in @[ @"DIN Condensed Bold", @"Helvetica Neue Bold" ]) {
    TextStyle *style = MakeStyle(font, 200);
    CTFontRef made = [style createFont];
    CGFloat capHeight = CTFontGetCapHeight(made);
    CFRelease(made);
    TextLayout *capitals = Layout(@"TEXT", style, At(Centre));
    TextLine *line = capitals.lines[0];
    assert(Near(CGRectGetMinY(capitals.box), line.baseline.y, 0.01) && Near(CGRectGetHeight(capitals.box), capHeight, 0.01));
    assert(Near(CGRectGetMidY(capitals.box), 540, 0.01));
    assert(Near(CGRectGetMinY(line.words[0].bounds), line.baseline.y, 0.01) &&
           Near(CGRectGetHeight(line.words[0].bounds), capHeight, 0.01));
    assert(CGRectGetHeight(line.typographicBounds) > capHeight);
    TextLine *descending = Layout(@"Text gym", style, At(Centre)).lines[0];
    assert(CGRectGetMinY(descending.bounds) < descending.baseline.y - 0.15 * 200);
    assert(CGRectGetMinY(descending.bounds) >= CGRectGetMinY(descending.typographicBounds) - 1);
  }
}

// Lines run from the top down, first line first, each with its own baseline.
static void testLinesRunDownTheBox(void) {
  TextLayout *layout = Layout(ThreeLines, MakeStyle(@"Helvetica Neue", 80), At(Centre));
  assert(layout.lines.count == 3);
  for (NSUInteger i = 1; i < 3; ++i) assert(layout.lines[i].baseline.y < layout.lines[i - 1].baseline.y);
  assert(CGRectGetMaxY(layout.lines[0].bounds) <= CGRectGetMaxY(layout.box) + 1);
  assert(CGRectGetMinY(layout.lines[2].bounds) >= CGRectGetMinY(layout.box) - 1);
  assert(NSEqualRanges(layout.lines[0].range, NSMakeRange(0, 2)));
}

// Words sit in their line, left to right, without overlapping, each covering
// its own characters.
static void testWordsHaveTheirOwnBoxes(void) {
  NSString *text = @"Hello wide world\nagain";
  TextLayout *layout = Layout(text, MakeStyle(@"Helvetica Neue", 80), At(Centre));
  TextLine *first = layout.lines[0];
  assert(first.words.count == 3 && layout.lines[1].words.count == 1);
  NSArray<NSString *> *expected = @[ @"Hello", @"wide", @"world" ];
  for (NSUInteger i = 0; i < 3; ++i) {
    TextWord *word = first.words[i];
    assert([[text substringWithRange:word.range] isEqualToString:expected[i]]);
    assert(CGRectGetMinX(word.bounds) >= CGRectGetMinX(first.bounds) - 0.5);
    assert(CGRectGetMaxX(word.bounds) <= CGRectGetMaxX(first.bounds) + 0.5 && CGRectGetWidth(word.bounds) > 0);
    if (i) assert(CGRectGetMinX(word.bounds) > CGRectGetMaxX(first.words[i - 1].bounds));
  }
}

// Line spacing adds its frame pixels between each pair of lines, and tracking
// adds its share of the type size after each character.
static void testSpacingAndTracking(void) {
  TextColour white = {1, 1, 1, 1};
  TextStyle *plain = MakeStyle(@"Helvetica Neue", 100);
  TextStyle *spaced = [[TextStyle alloc] initWithFontName:@"Helvetica Neue" size:100 colour:white lineSpacing:40 tracking:0];
  TextStyle *tracked = [[TextStyle alloc] initWithFontName:@"Helvetica Neue" size:100 colour:white lineSpacing:0 tracking:20];
  TextLayout *a = Layout(ThreeLines, plain, At(Centre)), *b = Layout(ThreeLines, spaced, At(Centre));
  assert(Near(CGRectGetHeight(b.box) - CGRectGetHeight(a.box), 80, 2));
  assert(Near((b.lines[0].baseline.y - b.lines[1].baseline.y) - (a.lines[0].baseline.y - a.lines[1].baseline.y), 40, 0.5));
  CGFloat plainWidth = CGRectGetWidth(Layout(@"Tracking", plain, At(Centre)).lines[0].bounds);
  CGFloat trackedWidth = CGRectGetWidth(Layout(@"Tracking", tracked, At(Centre)).lines[0].bounds);
  // Twenty per cent of 100 pixels after each of the seven gaps, at least.
  assert(trackedWidth - plainWidth >= 7 * 20 - 1);
}

// A set width is the box's width, and lines wrap to it, so narrowing it
// stacks more lines; without one the box fits the longest line.
static void testWidthWrapsTheLines(void) {
  TextStyle *style = MakeStyle(@"Helvetica Neue", 100);
  NSString *text = @"Three short words";
  CGRect fitted = Layout(text, style, At(Centre)).box;
  CGRect wide = Layout(text, style, TextPlacementMake(Centre, 1500)).box;
  TextLayout *narrow = Layout(text, style, TextPlacementMake(Centre, 400));
  assert(CGRectGetWidth(wide) == 1500 && CGRectGetWidth(narrow.box) == 400 && narrow.lines.count >= 3);
  assert(CGRectGetHeight(wide) == CGRectGetHeight(fitted) && CGRectGetHeight(narrow.box) > 2 * CGRectGetHeight(fitted));
  for (TextLine *line in narrow.lines) assert(CGRectGetMaxX(line.bounds) <= CGRectGetMaxX(narrow.box) + 0.5);
}

// The render reads the text state from data the plugin wrote at another time,
// so every field has to survive the trip, and anything else is refused.
static void testStateSurvivesTheTripToTheRender(void) {
  TextStyle *style = [[TextStyle alloc] initWithFontName:@"Courier"
                                                    size:72.5
                                                  colour:(TextColour){0.2, 0.4, 0.6, 0.8}
                                             lineSpacing:-12
                                                tracking:7.5];
  TextPlacement placement = Aligned(CGPointMake(0.25, 0.8), 640, TextAlignmentRight, TextAnchorBottom);
  TextLook *look = [TextLook lookWithJSONString:@"{\"allCaps\": true, \"layers\": [{\"kind\": \"glow\", \"color\": \"#ff0000\", \"radius\": 0.5}, {\"kind\": \"face\"}]}"];
  TextTiming timing = {1.25, 4, {YES, NO}, 0};
  TextState *copy = [TextState stateWithData:[[TextState alloc] initWithText:@"Two\nlines"
                                                                        style:style
                                                                    placement:placement
                                                                         look:look
                                                                       timing:timing]
                                                  .data];
  assert([copy.look.JSONString isEqualToString:look.JSONString] && [copy.displayText isEqualToString:@"TWO\nLINES"]);
  assert(copy.timing.elapsed == 1.25 && copy.timing.duration == 4 && copy.timing.play.in && !copy.timing.play.out);
  assert([copy.text isEqualToString:@"Two\nlines"] && [copy.style.fontName isEqualToString:@"Courier"]);
  assert(copy.style.size == 72.5 && copy.style.lineSpacing == -12 && copy.style.tracking == 7.5);
  TextPlacement read = copy.placement;
  assert(read.position.x == 0.25 && read.position.y == 0.8 && read.width == 640);
  assert(read.alignment == TextAlignmentRight && read.anchor == TextAnchorBottom);
  TextColour colour = copy.style.colour;
  assert(colour.red == 0.2 && colour.green == 0.4 && colour.blue == 0.6 && colour.alpha == 0.8);
  assert(![TextState stateWithData:[@"Text" dataUsingEncoding:NSUTF8StringEncoding]]);
  NSData *partial = [NSPropertyListSerialization dataWithPropertyList:@{@"text" : @"Text"}
                                                               format:NSPropertyListBinaryFormat_v1_0
                                                              options:0
                                                                error:NULL];
  assert(![TextState stateWithData:partial]);
}

// The font's value may be a family, a full name or a PostScript name, and a
// font missing from this Mac must not come back as Core Text's substitute.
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
  assert(!TextFontNamed(@"No Such Font Anywhere", 20) && !TextFontNamed(@"", 20));
  CGRect sans = Layout(@"iiii", MakeStyle(@"Helvetica Neue", 100), At(Centre)).box;
  CGRect mono = Layout(@"iiii", MakeStyle(@"Courier", 100), At(Centre)).box;
  assert(CGRectGetWidth(mono) > CGRectGetWidth(sans) * 1.5);
}

int main(void) {
  @autoreleasepool {
    testBoxIsCentredOnThePosition();
    testAlignmentAndAnchorPlaceTheBox();
    testLinesRunDownTheBox();
    testBoxesSpanTheLetters();
    testWordsHaveTheirOwnBoxes();
    testSpacingAndTracking();
    testWidthWrapsTheLines();
    testStateSurvivesTheTripToTheRender();
    testFontsAreFoundByAnyName();
  }
  puts("LayoutTests passed");
  return 0;
}
