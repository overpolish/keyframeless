/* SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0 */
// Looks and templates as data: the JSON a clip and a manifest hold, read
// leniently and written back whole; manifests over the base style; the
// bundled templates; the library saving and reloading; and the Creator's
// model turning a template back into the same template.
#import "TestSupport.h"
#import "TextCreatorModel.h"
#import "TextFonts.h"
#import "TextLookJSON.h"
#import "TextTemplate.h"

static NSString *const FullLook =
    @"{\"allCaps\": true, \"outline\": {\"color\": \"#102030\", \"width\": 0.06},"
     " \"shadow\": {\"color\": \"#00000066\", \"angle\": 135, \"distance\": 0.12, \"softness\": 0.2},"
     " \"glow\": {\"color\": \"#ffd60a\", \"radius\": 0.4},"
     " \"background\": {\"shape\": \"lines\", \"color\": \"#0000009e\", \"padding\": 0.25, \"radius\": 0.1},"
     " \"motion\": {\"in\": {\"whole\": [], \"word\": [{\"property\": \"scale\", \"keyframes\":"
     " [{\"atMs\": 0, \"value\": 0.5}, {\"atMs\": 220, \"value\": 1, \"easing\": \"back-out\", \"overshoot\": 2}]}],"
     " \"wordDelayMs\": 60}}}";

// Hex colours read in either case, with or without alpha, and write back
// with it.
static void testHexColours(void) {
  TextColour colour;
  assert(TextColourFromHex(@"#FF8000", &colour) && colour.red == 1 && Near(colour.green, 128 / 255.0, 1e-9) &&
         colour.alpha == 1);
  assert(TextColourFromHex(@"#0000009e", &colour) && Near(colour.alpha, 0x9e / 255.0, 1e-9));
  assert(!TextColourFromHex(@"#12345", &colour) && !TextColourFromHex(@"#zzzzzz", &colour) && !TextColourFromHex(@3, &colour));
  assert([TextHexFromColour((TextColour){1, 0.5, 0, 0.62}) isEqualToString:@"#ff80009e"]);
}

// Every field survives the trip through JSON, and writing again gives the
// same JSON.
static void testLooksRoundTrip(void) {
  TextLook *look = [TextLook lookWithJSONString:FullLook];
  assert(look.allCaps && look.outline.on && Near(look.outline.width, 0.06, 1e-9));
  assert(look.shadow.on && look.shadow.angle == 135 && look.glow.on && Near(look.glow.radius, 0.4, 1e-9));
  assert(look.background.on && look.background.shape == TextBackgroundLines);
  assert(look.motion.in.word.count == 1 && Near(look.motion.in.wordDelay, 0.06, 1e-9));
  TextKeyframe *settle = look.motion.in.word.firstObject.keyframes.lastObject;
  assert(settle.easing == TextEasingBackOut && settle.overshoot == 2);
  TextLook *again = [TextLook lookWithJSONString:look.JSONString];
  assert([again.JSONString isEqualToString:look.JSONString]);
}

// One bad field never loses the rest: unreadable colours keep the plain
// look's, lengths stay in range, unknown tracks drop, and null or missing
// effects are off. Unreadable JSON is the plain look.
static void testLooksReadLeniently(void) {
  TextLook *look = [TextLook lookWithJSONString:
      @"{\"outline\": {\"color\": \"red\", \"width\": 99}, \"shadow\": null, \"glow\": \"bright\","
       " \"motion\": {\"in\": {\"whole\": [{\"property\": \"wobble\", \"keyframes\": []}]}}}"];
  assert(look.outline.on && look.outline.colour.red == 0 && look.outline.width == 4);
  assert(!look.shadow.on && !look.glow.on && !look.background.on && look.motion.in.isEmpty);
  assert([[TextLook lookWithJSONString:@"not json"].JSONString isEqualToString:[TextLook plain].JSONString]);
  assert([[TextLook lookWithJSONString:nil].JSONString isEqualToString:[TextLook plain].JSONString]);
}

// A manifest gives only what differs from the base: one field of an effect
// leaves its other fields at the effect's own defaults, and a manifest
// without an id, name or positive number is no template.
static void testManifestsOverTheBase(void) {
  TextTemplate *plain = [TextTemplate templateWithManifest:@{@"id" : @"plain", @"number" : @7, @"name" : @"Plain"}];
  assert(plain && [plain.fontName isEqualToString:@"HelveticaNeue"] && plain.alignment == TextAlignmentCentre);
  assert(!plain.look.shadow.on && plain.textColour.red == 1);
  TextTemplate *shadowed = [TextTemplate templateWithManifest:@{
    @"id" : @"s", @"number" : @8, @"name" : @"S",
    @"style" : @{@"shadow" : @{@"distance" : @0.3}, @"alignment" : @"left", @"anchor" : @"bottom", @"lineSpacing" : @0.25}
  }];
  assert(shadowed.look.shadow.on && Near(shadowed.look.shadow.distance, 0.3, 1e-9) && shadowed.look.shadow.angle == 180);
  assert(shadowed.alignment == TextAlignmentLeft && shadowed.anchor == TextAnchorBottom && shadowed.lineSpacing == 0.25);
  assert((![TextTemplate templateWithManifest:@{@"id" : @"x", @"name" : @"X"}]));
  assert((![TextTemplate templateWithManifest:@{@"id" : @"x", @"number" : @0, @"name" : @"X"}]));
  TextTemplate *again = [TextTemplate templateWithManifest:shadowed.manifest];
  assert([again.manifest isEqual:shadowed.manifest]);
}

// The bundled templates load in number order, with fonts that resolve once
// registered, and Rise sets capitals and moves.
static void testBundledTemplates(void) {
  NSURL *templates = [NSURL fileURLWithPath:@(getenv("KF_TEMPLATES"))];
  TextRegisterFontsInDirectory([NSURL fileURLWithPath:@(getenv("KF_FONTS"))]);
  TextTemplateLibrary *library = [[TextTemplateLibrary alloc] initWithBundledDirectory:templates userDirectory:nil];
  NSArray<TextTemplate *> *bundled = library.templates;
  assert(bundled.count == 3);
  assert([bundled[0].identifier isEqualToString:@"box"] && bundled[0].number == 1 && bundled[0].look.background.on);
  assert([bundled[1].identifier isEqualToString:@"shadow"] && bundled[1].look.shadow.on && bundled[1].look.outline.on);
  assert([bundled[2].identifier isEqualToString:@"rise"] && bundled[2].look.allCaps && !bundled[2].look.motion.in.isEmpty);
  for (TextTemplate *each in bundled) {
    CTFontRef font = TextFontNamed(each.fontName, 40);
    assert(font);
    CFRelease(font);
  }
  assert([library templateWithNumber:3] == bundled[2] && ![library templateWithNumber:99]);
}

// A saved template joins the library after the bundled ones, replaces one
// with its identifier, and announces the change.
static void testSavedTemplatesReload(void) {
  NSURL *user = [NSURL fileURLWithPath:[NSTemporaryDirectory() stringByAppendingPathComponent:NSUUID.UUID.UUIDString]];
  NSURL *templates = [NSURL fileURLWithPath:@(getenv("KF_TEMPLATES"))];
  TextTemplateLibrary *library = [[TextTemplateLibrary alloc] initWithBundledDirectory:templates userDirectory:user];
  __block NSUInteger notices = 0;
  id observer = [NSNotificationCenter.defaultCenter addObserverForName:TextTemplateLibraryDidChangeNotification
                                                                object:library
                                                                 queue:nil
                                                            usingBlock:^(NSNotification *__unused note) {
                                                              ++notices;
                                                            }];
  TextTemplate *mine = [TextTemplate templateWithManifest:@{@"id" : @"mine", @"number" : @4242, @"name" : @"Mine"}];
  assert([library saveTemplate:mine error:NULL] && [library saveTemplate:mine error:NULL]);
  assert(library.templates.count == 4 && library.templates.lastObject.number == 4242 && notices == 2);
  [NSNotificationCenter.defaultCenter removeObserver:observer];
  [NSFileManager.defaultManager removeItemAtURL:user error:NULL];
}

// The Creator's model gives back the template it started from, and new
// templates get a readable unique identifier and a number past the bundled.
static void testCreatorModelRoundTrip(void) {
  TextTemplate *source = [TextTemplate templateWithManifest:@{
    @"id" : @"src", @"number" : @5, @"name" : @"Source",
    @"style" : [[TextLook lookWithJSONString:FullLook].JSONObject mutableCopy]
  }];
  TextCreatorModel *model = [[TextCreatorModel alloc] initWithTemplate:source];
  TextTemplate *made = [model templateWithIdentifier:@"src" number:5];
  assert([made.manifest isEqual:source.manifest]);
  NSString *identifier = TextNewTemplateIdentifier(@"  My Big Title! ");
  assert([identifier hasPrefix:@"my-big-title-"] && identifier.length == 17);
  assert(TextNewTemplateNumber() >= 1000);
}

int main(void) {
  @autoreleasepool {
    testHexColours();
    testLooksRoundTrip();
    testLooksReadLeniently();
    testManifestsOverTheBase();
    testBundledTemplates();
    testSavedTemplatesReload();
    testCreatorModelRoundTrip();
  }
  puts("LookTests passed");
  return 0;
}
