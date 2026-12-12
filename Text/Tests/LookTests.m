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
    @"{\"allCaps\": true, \"layers\": ["
     " {\"kind\": \"background\", \"shape\": \"lines\", \"color\": \"#0000009e\", \"padding\": 0.25, \"radius\": 0.1},"
     " {\"kind\": \"shadow\", \"color\": \"#00000066\", \"angle\": 135, \"distance\": 0.12, \"softness\": 0.2},"
     " {\"kind\": \"glow\", \"color\": \"#ffd60a\", \"radius\": 0.4},"
     " {\"kind\": \"outline\", \"color\": \"#102030\", \"width\": 0.06}, {\"kind\": \"face\"}],"
     " \"accent\": {\"font\": \"Anton-Regular\", \"scale\": 1.8, \"color\": \"#ffd60a\"},"
     " \"arrangement\": \"staircase\", \"step\": 0.75,"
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

// Every layer and field survives the trip through JSON in its order, and
// writing again gives the same JSON.
static void testLooksRoundTrip(void) {
  TextLook *look = [TextLook lookWithJSONString:FullLook];
  NSArray<TextLayer *> *layers = look.layers;
  assert(look.allCaps && layers.count == 5);
  assert(layers[0].kind == TextLayerBackground && layers[0].shape == TextBackgroundLines);
  assert(layers[1].kind == TextLayerShadow && layers[1].angle == 135);
  assert(layers[2].kind == TextLayerGlow && Near(layers[2].radius, 0.4, 1e-9));
  assert(layers[3].kind == TextLayerOutline && Near(layers[3].width, 0.06, 1e-9) && layers[4].kind == TextLayerFace);
  assert(Near(look.outlineWidth, 0.06, 1e-9) && Near(look.reach, 0.06 + 0.4, 1e-9));
  assert([look.accent.fontName isEqualToString:@"Anton-Regular"] && look.accent.scale == 1.8 && look.accent.coloured);
  assert(look.arrangement == TextArrangementStaircase && look.step == 0.75);
  TextLook *uncoloured = [TextLook lookWithJSONString:@"{\"accent\": {\"font\": \"X\"}}"];
  assert(uncoloured.accent && !uncoloured.accent.coloured && uncoloured.arrangement == TextArrangementLines);
  assert(![TextLook lookWithJSONString:@"{}"].accent);
  assert(look.motion.in.word.count == 1 && Near(look.motion.in.wordDelay, 0.06, 1e-9));
  TextKeyframe *settle = look.motion.in.word.firstObject.keyframes.lastObject;
  assert(settle.easing == TextEasingBackOut && settle.overshoot == 2);
  TextLook *again = [TextLook lookWithJSONString:look.JSONString];
  assert([again.JSONString isEqualToString:look.JSONString]);
}

// One bad field never loses the rest: an unreadable colour keeps the kind's
// default, lengths stay in range, unknown layers and tracks drop, and a look
// without layers has the face alone. Unreadable JSON is the plain look.
static void testLooksReadLeniently(void) {
  TextLook *look = [TextLook lookWithJSONString:
      @"{\"layers\": [{\"kind\": \"outline\", \"color\": \"red\", \"width\": 99}, {\"kind\": \"sparkle\"}, 7, {\"kind\": \"face\"}],"
       " \"motion\": {\"in\": {\"whole\": [{\"property\": \"wobble\", \"keyframes\": []}]}}}"];
  assert(look.layers.count == 2 && look.layers[0].kind == TextLayerOutline && look.layers[0].colour.red == 0);
  assert(look.layers[0].width == 4 && look.motion.in.isEmpty);
  TextLook *bare = [TextLook lookWithJSONString:@"{\"allCaps\": true}"];
  assert(bare.layers.count == 1 && bare.layers[0].kind == TextLayerFace);
  assert([[TextLook lookWithJSONString:@"not json"].JSONString isEqualToString:[TextLook plain].JSONString]);
  assert([[TextLook lookWithJSONString:nil].JSONString isEqualToString:[TextLook plain].JSONString]);
}

// A manifest gives only what differs from the base: one field of an effect
// leaves its other fields at the effect's own defaults, and a manifest
// without an id, name or positive number is no template.
static void testManifestsOverTheBase(void) {
  TextTemplate *plain = [TextTemplate templateWithManifest:@{@"id" : @"plain", @"number" : @7, @"name" : @"Plain"}];
  assert(plain && [plain.fontName isEqualToString:@"HelveticaNeue"] && plain.alignment == TextAlignmentCentre);
  assert(plain.look.layers.count == 1 && plain.textColour.red == 1);
  TextTemplate *shadowed = [TextTemplate templateWithManifest:@{
    @"id" : @"s", @"number" : @8, @"name" : @"S",
    @"style" : @{
      @"layers" : @[ @{@"kind" : @"shadow", @"distance" : @0.3}, @{@"kind" : @"face"} ],
      @"alignment" : @"left", @"anchor" : @"bottom", @"lineSpacing" : @0.25
    }
  }];
  TextLayer *shadow = shadowed.look.layers.firstObject;
  assert(shadow.kind == TextLayerShadow && Near(shadow.distance, 0.3, 1e-9) && shadow.angle == 180);
  assert(shadowed.alignment == TextAlignmentLeft && shadowed.anchor == TextAnchorBottom && shadowed.lineSpacing == 0.25);
  assert((![TextTemplate templateWithManifest:@{@"id" : @"x", @"name" : @"X"}]));
  assert((![TextTemplate templateWithManifest:@{@"id" : @"x", @"number" : @0, @"name" : @"X"}]));
  TextTemplate *again = [TextTemplate templateWithManifest:shadowed.manifest];
  assert([again.manifest isEqual:shadowed.manifest]);
}

static BOOL HasLayer(TextTemplate *each, TextLayerKind kind) {
  for (TextLayer *layer in each.look.layers)
    if (layer.kind == kind) return YES;
  return NO;
}

// The bundled templates load in number order, each ending in its face, with
// fonts that resolve once registered.
static void testBundledTemplates(void) {
  NSURL *templates = [NSURL fileURLWithPath:@(getenv("KF_TEMPLATES"))];
  TextRegisterFontsInDirectory([NSURL fileURLWithPath:@(getenv("KF_FONTS"))]);
  TextTemplateLibrary *library = [[TextTemplateLibrary alloc] initWithBundledDirectory:templates userDirectory:nil];
  NSArray<TextTemplate *> *bundled = library.templates;
  NSArray *identifiers =
      @[ @"box", @"shadow", @"rise", @"clean", @"offset", @"pop", @"editorial", @"supersize", @"stack", @"staircase",
         @"highlight", @"karaoke", @"glow", @"underline", @"punch", @"stagger", @"flip" ];
  assert(bundled.count == identifiers.count);
  for (NSUInteger i = 0; i < bundled.count; ++i) {
    assert([bundled[i].identifier isEqualToString:identifiers[i]] && bundled[i].number == (NSInteger)i + 1);
    assert(bundled[i].look.layers.lastObject.kind == TextLayerFace);
    CTFontRef font = TextFontNamed(bundled[i].fontName, 40);
    assert(font);
    NSString *postScript = CFBridgingRelease(CTFontCopyPostScriptName(font));
    assert([postScript isEqualToString:bundled[i].fontName]);
    CFRelease(font);
  }
  assert(HasLayer(bundled[0], TextLayerBackground) && HasLayer(bundled[1], TextLayerShadow));
  assert(bundled[2].look.allCaps && !bundled[2].look.motion.in.isEmpty && HasLayer(bundled[3], TextLayerOutline));
  assert(HasLayer(bundled[4], TextLayerShadow) && bundled[4].look.layers.firstObject.softness == 0);
  // The accent templates set words apart in faces that resolve too.
  for (NSUInteger i = 6; i < 10; ++i) {
    CTFontRef accent = TextFontNamed(bundled[i].look.accent.fontName, 40);
    assert(accent);
    CFRelease(accent);
  }
  assert(bundled[8].look.arrangement == TextArrangementStack && bundled[9].look.arrangement == TextArrangementStaircase);
  // The said-word templates each follow the words their own way.
  for (NSUInteger i = 10; i < 17; ++i) assert(bundled[i].look.followsSpeech);
  assert(HasLayer(bundled[10], TextLayerPill) && bundled[11].look.words.coloured && HasLayer(bundled[12], TextLayerWordGlow));
  assert(HasLayer(bundled[13], TextLayerUnderline) && bundled[14].look.words.coloured);
  assert(bundled[15].look.words.reveal && bundled[15].look.words.visible == 3 && bundled[15].look.motion.out.word.count);
  assert(bundled[16].look.words.reveal && bundled[16].look.motion.in.word.count);
  assert([library templateWithNumber:3] == bundled[2] && ![library templateWithNumber:99]);
  // Search finds a template by name or summary, any case or accent, every
  // word counting; an empty search shows them all.
  assert(TextTemplateMatches(bundled[0], @"") && TextTemplateMatches(bundled[0], @"BOX"));
  assert(TextTemplateMatches(bundled[2], @"capitals rïse") && !TextTemplateMatches(bundled[2], @"capitals box"));
  assert(TextTemplateMatches(bundled[0], @"  dark   rounded "));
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
  assert(library.templates.count == 18 && library.templates.lastObject.number == 4242 && notices == 2);
  [NSNotificationCenter.defaultCenter removeObserver:observer];
  [NSFileManager.defaultManager removeItemAtURL:user error:NULL];
}

static TextTemplate *plainTemplate(void) {
  return [TextTemplate templateWithManifest:@{@"id" : @"plain", @"number" : @9, @"name" : @"Plain"}];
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
  // New layers go where they usually belong, and moves stop at either end.
  TextCreatorModel *editing = [[TextCreatorModel alloc] initWithTemplate:plainTemplate()];
  [editing addLayerOfKind:TextLayerOutline];
  [editing addLayerOfKind:TextLayerBackground];
  [editing addLayerOfKind:TextLayerShadow];
  NSArray *kinds = [editing.layers valueForKey:@"kind"];
  assert([kinds isEqualToArray:(@[ @(TextLayerBackground), @(TextLayerOutline), @(TextLayerShadow), @(TextLayerFace) ])]);
  [editing moveLayerAtIndex:3 forward:YES];
  [editing moveLayerAtIndex:0 forward:NO];
  [editing moveLayerAtIndex:2 forward:YES];
  kinds = [editing.layers valueForKey:@"kind"];
  assert([kinds isEqualToArray:(@[ @(TextLayerBackground), @(TextLayerOutline), @(TextLayerFace), @(TextLayerShadow) ])]);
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
