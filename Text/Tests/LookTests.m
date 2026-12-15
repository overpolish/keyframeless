/* SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0 */
// Looks and templates as data: the JSON a clip and a manifest hold, read
// leniently and written back whole; manifests over the base style; the
// bundled templates; the library saving and reloading; and the Creator's
// model turning a template back into the same template.
#import "TestSupport.h"
#import "TextAuthoringGuide.h"
#import "TextCreatorModel.h"
#import "TextCreatorMotion.h"
#import "TextMotionCompletions.h"
#import "TextShaderHost.h"
#import "TextShaderVocabulary.h"
#import "TextStyleExchange.h"
#import "TextFonts.h"
#import "TextExposure.h"
#import "TextLookJSON.h"
#import "TextShaderLibrary.h"
#import "TextTemplate.h"

static NSString *const FullLook =
    @"{\"allCaps\": true, \"layers\": ["
     " {\"shader\": \"background\", \"values\": {\"uPerLine\": true, \"uColor\": \"#0000009e\", \"uPadding\": 0.25}},"
     " {\"shader\": \"shadow\", \"values\": {\"uAngle\": 135, \"uDistance\": 0.12}},"
     " {\"shader\": \"glow\", \"values\": {\"uColor\": \"#ffd60a\", \"uRadius\": 0.4}},"
     " {\"shader\": \"outline\", \"values\": {\"uColor\": \"#102030\", \"uWidth\": 0.06}},"
     " {\"source\": \"// #float max=4 default=2\\nuniform float uMine;\\nvoid mainImage(out vec4 c, in vec2 p) { c = below(p); }\\n\"},"
     " {\"shader\": \"face\"}],"
     " \"accent\": {\"font\": \"Anton-Regular\", \"scale\": 1.8, \"color\": \"#ffd60a\"},"
     " \"arrangement\": \"staircase\", \"step\": 0.75, \"motionBlur\": \"smear\","
     " \"motion\": {\"in\": {\"whole\": [], \"word\": [{\"property\": \"scale\", \"keyframes\":"
     " [{\"atMs\": 0, \"value\": 0.5}, {\"atMs\": 220, \"value\": 1, \"easing\": \"back-out\", \"overshoot\": 2}]}]}}}";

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

static float Value(TextLayer *layer, NSString *name) {
  return [layer valueNamed:name fallback:(simd_float4){-1, -1, -1, -1}].x;
}

// Every layer and field survives the trip through JSON in its order, a
// control without a value takes its shader's default, and writing again
// gives the same JSON.
static void testLooksRoundTrip(void) {
  TextLook *look = [TextLook lookWithJSONString:FullLook];
  NSArray<TextLayer *> *layers = look.layers;
  assert(look.allCaps && layers.count == 6);
  assert([layers[0].shader isEqualToString:@"background"] && Value(layers[0], @"uPerLine") == 1);
  assert([layers[0].title isEqualToString:@"Background"] && Near(Value(layers[0], @"uRadius"), 0.1, 1e-6));
  assert(Value(layers[1], @"uAngle") == 135 && Near(Value(layers[1], @"uSoftness"), 0.15, 1e-6));
  assert(Near(Value(layers[2], @"uRadius"), 0.4, 1e-6) && Near(Value(layers[3], @"uWidth"), 0.06, 1e-6));
  assert(!layers[4].shader && [layers[4].title isEqualToString:@"Shader"] && Value(layers[4], @"uMine") == 2);
  assert([layers[5].shader isEqualToString:@"face"] && Near(look.outlineWidth, 0.06, 1e-6));
  assert([look.accent.fontName isEqualToString:@"Anton-Regular"] && look.accent.scale == 1.8 && look.accent.coloured);
  assert(look.arrangement == TextArrangementStaircase && look.step == 0.75 && look.motionBlur == TextMotionBlurSmear);
  TextLook *uncoloured = [TextLook lookWithJSONString:@"{\"accent\": {\"font\": \"X\"}}"];
  assert(uncoloured.accent && !uncoloured.accent.coloured && uncoloured.arrangement == TextArrangementLines);
  assert(![TextLook lookWithJSONString:@"{}"].accent);
  assert(look.motion.in.word.count == 1 && look.motion.in.whole.count == 0);
  TextKeyframe *settle = look.motion.in.word.firstObject.keyframes.lastObject;
  assert(settle.easing == TextEasingBackOut && settle.overshoot == 2);
  TextLook *again = [TextLook lookWithJSONString:look.JSONString];
  assert([again.JSONString isEqualToString:look.JSONString]);
}

// One bad field never loses the rest: an unreadable colour keeps the
// shader's default, numbers stay in their range, layers naming nothing and
// unknown tracks drop, and a look without layers has the face alone.
// Unreadable JSON is the plain look.
static void testLooksReadLeniently(void) {
  TextLook *look = [TextLook lookWithJSONString:
      @"{\"layers\": [{\"shader\": \"outline\", \"values\": {\"uColor\": \"red\", \"uWidth\": 99}}, {\"kind\": \"sparkle\"}, 7,"
       " {\"shader\": \"face\"}], \"motion\": {\"in\": {\"whole\": [{\"property\": \"wobble\", \"keyframes\": []}]}}}"];
  assert(look.layers.count == 2 && [look.layers[0] valueNamed:@"uColor" fallback:1].w == 1);
  assert(Near(Value(look.layers[0], @"uWidth"), 0.3, 1e-6) && Value(look.layers[0], @"uColor") == 0 && look.motion.in.isEmpty);
  TextLook *bare = [TextLook lookWithJSONString:@"{\"allCaps\": true}"];
  assert(bare.layers.count == 1 && [bare.layers[0].shader isEqualToString:@"face"]);
  assert([[TextLook lookWithJSONString:@"not json"].JSONString isEqualToString:[TextLook plain].JSONString]);
  assert([[TextLook lookWithJSONString:nil].JSONString isEqualToString:[TextLook plain].JSONString]);
  // An unknown motion blur blends, as a look without one does, and blending
  // is not written out.
  assert([TextLook lookWithJSONString:@"{\"motionBlur\": \"wobbly\"}"].motionBlur == TextMotionBlurBlend);
  assert(![TextLook lookWithJSONString:@"{\"motionBlur\": \"blend\"}"].JSONObject[@"motionBlur"]);
  assert([TextLook lookWithJSONString:@"{\"motionBlur\": \"off\"}"].motionBlur == TextMotionBlurOff);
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
      @"layers" : @[ @{@"shader" : @"shadow", @"values" : @{@"uDistance" : @0.3}}, @{@"shader" : @"face"} ],
      @"alignment" : @"left", @"anchor" : @"bottom", @"lineSpacing" : @0.25
    }
  }];
  TextLayer *shadow = shadowed.look.layers.firstObject;
  assert(Near(Value(shadow, @"uDistance"), 0.3, 1e-6) && Value(shadow, @"uAngle") == 180);
  assert(shadowed.alignment == TextAlignmentLeft && shadowed.anchor == TextAnchorBottom && shadowed.lineSpacing == 0.25);
  assert((![TextTemplate templateWithManifest:@{@"id" : @"x", @"name" : @"X"}]));
  assert((![TextTemplate templateWithManifest:@{@"id" : @"x", @"number" : @0, @"name" : @"X"}]));
  TextTemplate *again = [TextTemplate templateWithManifest:shadowed.manifest];
  assert([again.manifest isEqual:shadowed.manifest]);
}

// A template may limit its fonts: "pen" to the families with pen strokes, or
// a list of families; anything else limits nothing, and the rule is written
// back with the manifest.
static void testTemplatesLimitTheirFonts(void) {
  TextRegisterFontsInDirectory([NSURL fileURLWithPath:@(getenv("KF_FONTS"))]);
  TextTemplate *pen = [TextTemplate templateWithManifest:@{@"id" : @"p", @"number" : @5, @"name" : @"P", @"fonts" : @"pen"}];
  assert([pen.fontFamilies containsObject:@"EMS Allure"] && [pen.fontFamilies containsObject:@"Relief SingleLine"]);
  assert(![pen.fontFamilies containsObject:@"Inter"]);
  TextTemplate *listed = [TextTemplate templateWithManifest:@{@"id" : @"l", @"number" : @6, @"name" : @"L", @"fonts" : @[ @"Inter" ]}];
  assert([listed.fontFamilies isEqualToArray:@[ @"Inter" ]]);
  assert([[TextTemplate templateWithManifest:listed.manifest].fontFamilies isEqualToArray:@[ @"Inter" ]]);
  for (id rule in @[ @"everything", @[ @3 ], @[], @{} ])
    assert((![TextTemplate templateWithManifest:@{@"id" : @"x", @"number" : @7, @"name" : @"X", @"fonts" : rule}].fontFamilies));
}

static BOOL HasLayer(TextTemplate *each, NSString *shader) {
  for (TextLayer *layer in each.look.layers)
    if ([layer.shader isEqualToString:shader]) return YES;
  return NO;
}

// The bundled templates load in number order, each drawing its type, with
// fonts that resolve once registered.
static void testBundledTemplates(void) {
  NSURL *templates = [NSURL fileURLWithPath:@(getenv("KF_TEMPLATES"))];
  TextRegisterFontsInDirectory([NSURL fileURLWithPath:@(getenv("KF_FONTS"))]);
  TextTemplateLibrary *library = [[TextTemplateLibrary alloc] initWithBundledDirectory:templates userDirectory:nil];
  // The gallery lists them by name; checked here by number.
  for (NSUInteger i = 1; i < library.templates.count; ++i)
    assert([library.templates[i - 1].name localizedStandardCompare:library.templates[i].name] != NSOrderedDescending);
  assert([library.templates.firstObject.identifier isEqualToString:@"box"]);
  NSArray<TextTemplate *> *bundled = [library.templates sortedArrayUsingComparator:^NSComparisonResult(TextTemplate *a, TextTemplate *b) {
    return [@(a.number) compare:@(b.number)];
  }];
  NSArray *identifiers =
      @[ @"box", @"shadow", @"rise", @"clean", @"offset", @"pop", @"editorial", @"supersize", @"stack", @"staircase",
         @"highlight", @"karaoke", @"glow", @"underline", @"punch", @"stagger", @"flip", @"label",
         @"glitch", @"extrude", @"gradient", @"neon", @"handwriting", @"pen", @"liquid-glass", @"radial", @"cascade",
         @"typewriter", @"wave", @"spell" ];
  assert(bundled.count == identifiers.count);
  for (NSUInteger i = 0; i < bundled.count; ++i) {
    assert([bundled[i].identifier isEqualToString:identifiers[i]] && bundled[i].number == (NSInteger)i + 1);
    // Every template draws its type, in a face or a shader that fills it.
    BOOL drawsType = NO;
    for (TextLayer *layer in bundled[i].look.layers)
      drawsType |= [@[ @"face", @"gradient", @"neon", @"liquidGlass" ] containsObject:layer.shader ?: @""];
    assert(drawsType);
    CTFontRef font = TextFontNamed(bundled[i].fontName, 40);
    assert(font);
    NSString *postScript = CFBridgingRelease(CTFontCopyPostScriptName(font));
    assert([postScript isEqualToString:bundled[i].fontName]);
    CFRelease(font);
  }
  assert(HasLayer(bundled[0], @"background") && HasLayer(bundled[1], @"shadow"));
  assert(bundled[2].look.allCaps && !bundled[2].look.motion.in.isEmpty && HasLayer(bundled[3], @"outline"));
  assert(HasLayer(bundled[4], @"shadow") && Value(bundled[4].look.layers.firstObject, @"uSoftness") == 0);
  // Every bundled template's layers name shaders the library has.
  for (TextTemplate *each in bundled)
    for (TextLayer *layer in each.look.layers) assert(layer.parameters && layer.source.length);
  // The accent templates set words apart in faces that resolve too.
  for (NSUInteger i = 6; i < 10; ++i) {
    CTFontRef accent = TextFontNamed(bundled[i].look.accent.fontName, 40);
    assert(accent);
    CFRelease(accent);
  }
  assert(bundled[8].look.arrangement == TextArrangementStack && bundled[9].look.arrangement == TextArrangementStaircase);
  // The said-word templates each follow the words their own way.
  for (NSUInteger i = 10; i < 17; ++i) assert(bundled[i].look.followsSpeech);
  assert(HasLayer(bundled[10], @"pill") && bundled[11].look.words.coloured && HasLayer(bundled[12], @"wordGlow"));
  assert(HasLayer(bundled[13], @"underline") && bundled[14].look.words.coloured);
  assert(bundled[15].look.words.reveal && bundled[15].look.words.visible == 3 && bundled[15].look.motion.out.word.count);
  assert(bundled[16].look.words.reveal && bundled[16].look.motion.in.word.count);
  // The label's tail reaches a point the viewer can drag.
  assert(HasLayer(bundled[17], @"label") &&
         [[bundled[17].look.layers[0].parameters valueForKey:@"name"] containsObject:@"uTip"]);
  // The showcase templates each run their own shader.
  assert(HasLayer(bundled[18], @"glitch") && HasLayer(bundled[19], @"extrude") && HasLayer(bundled[20], @"gradient") &&
         HasLayer(bundled[21], @"neon"));
  assert([library templateWithNumber:3] == bundled[2] && ![library templateWithNumber:99]);
  // Search finds a template by name or summary, any case or accent, every
  // word counting; an empty search shows them all.
  assert(TextTemplateMatches(bundled[0], @"") && TextTemplateMatches(bundled[0], @"BOX"));
  assert(TextTemplateMatches(bundled[2], @"capitals rïse") && !TextTemplateMatches(bundled[2], @"capitals box"));
  assert(TextTemplateMatches(bundled[0], @"  dark   rounded "));
}

// A saved template joins the library among the bundled ones by name,
// replaces one with its identifier, and announces the change; deleting a saved one moves
// it to the Trash, and bundled ones cannot be.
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
  NSUInteger bundledCount = library.templates.count;
  TextTemplate *mine = [TextTemplate templateWithManifest:@{@"id" : @"mine", @"number" : @4242, @"name" : @"Mine"}];
  assert([library saveTemplate:mine error:NULL] && [library saveTemplate:mine error:NULL]);
  TextTemplate *mineRead = [library templateWithNumber:4242];
  NSUInteger at = [library.templates indexOfObject:mineRead];
  assert(library.templates.count == bundledCount + 1 && mineRead && notices == 2);
  // It sorts by name among the bundled ones: after Liquid Glass, before Neon.
  assert([library.templates[at - 1].name isEqualToString:@"Liquid Glass"] && [library.templates[at + 1].name isEqualToString:@"Neon"]);
  // Only the saved one can go: to the Trash, out of the library, announced.
  TextTemplate *saved = mineRead, *bundled = [library templateWithNumber:1];
  assert([library canDeleteTemplate:saved] && ![library canDeleteTemplate:bundled]);
  NSError *refused = nil;
  assert(![library deleteTemplate:bundled error:&refused] && refused && library.templates.count == bundledCount + 1);
  NSURL *trashed = [library deleteTemplate:saved error:NULL];
  assert(trashed && [NSFileManager.defaultManager fileExistsAtPath:trashed.path]);
  assert(library.templates.count == bundledCount && ![library templateWithNumber:4242] && notices == 3);
  [NSFileManager.defaultManager removeItemAtURL:trashed error:NULL];
  [NSNotificationCenter.defaultCenter removeObserver:observer];
  [NSFileManager.defaultManager removeItemAtURL:user error:NULL];
}

// A template copied into the watched folder, as a restore from the Trash puts
// one back, joins the library and is announced once things settle; taken out
// again, it leaves.
static void testWatchedFolderReloads(void) {
  NSURL *user = [NSURL fileURLWithPath:[NSTemporaryDirectory() stringByAppendingPathComponent:NSUUID.UUID.UUIDString]];
  TextTemplateLibrary *library = [[TextTemplateLibrary alloc] initWithBundledDirectory:nil userDirectory:user];
  __block NSUInteger notices = 0;
  id observer = [NSNotificationCenter.defaultCenter addObserverForName:TextTemplateLibraryDidChangeNotification
                                                                object:library
                                                                 queue:nil
                                                            usingBlock:^(NSNotification *__unused note) {
                                                              ++notices;
                                                            }];
  [library watchSavedTemplates];
  BOOL (^waitFor)(NSUInteger) = ^BOOL(NSUInteger wanted) {
    for (int i = 0; i < 100 && notices < wanted; ++i) [NSRunLoop.currentRunLoop runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.05]];
    return notices == wanted;
  };
  // The watch makes the folder; give it a moment to start before writing.
  for (int i = 0; i < 40 && ![NSFileManager.defaultManager fileExistsAtPath:user.path]; ++i) usleep(25000);
  usleep(100000);
  NSData *manifest = [NSJSONSerialization dataWithJSONObject:@{@"id" : @"back", @"number" : @5150, @"name" : @"Back"} options:0 error:NULL];
  NSURL *file = [user URLByAppendingPathComponent:@"back.kftemplate"];
  assert([manifest writeToURL:file atomically:YES]);
  assert(waitFor(1) && [library templateWithNumber:5150] && [library canDeleteTemplate:[library templateWithNumber:5150]]);
  [NSFileManager.defaultManager removeItemAtURL:file error:NULL];
  assert(waitFor(2) && ![library templateWithNumber:5150]);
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
  [editing addLayer:[TextLayer layerWithShader:@"outline"]];
  [editing addLayer:[TextLayer layerWithShader:@"background"]];
  [editing addLayer:[TextLayer layerWithShader:@"shadow"]];
  NSArray *kinds = [editing.layers valueForKey:@"shader"];
  assert([kinds isEqualToArray:(@[ @"background", @"outline", @"shadow", @"face" ])]);
  [editing moveLayerAtIndex:3 forward:YES];
  [editing moveLayerAtIndex:0 forward:NO];
  [editing moveLayerAtIndex:2 forward:YES];
  kinds = [editing.layers valueForKey:@"shader"];
  assert([kinds isEqualToArray:(@[ @"background", @"outline", @"face", @"shadow" ])]);
  // A pasted style can be undone back to the one it replaced, keeping the
  // name, until it is changed.
  TextCreatorModel *pasting = [[TextCreatorModel alloc] initWithTemplate:source];
  TextTemplate *plain = plainTemplate();
  [pasting pasteStyleOf:plain];
  assert(pasting.canUndoPaste && pasting.layers.count == plain.look.layers.count && [pasting.name isEqualToString:@"Source"]);
  [pasting undoPaste];
  assert(!pasting.canUndoPaste && [[pasting templateWithIdentifier:@"src" number:5].manifest isEqual:source.manifest]);
  [pasting pasteStyleOf:plain];
  [pasting forgetPaste];
  [pasting undoPaste];
  assert(pasting.layers.count == plain.look.layers.count);
  NSString *identifier = TextNewTemplateIdentifier(@"  My Big Title! ");
  assert([identifier hasPrefix:@"my-big-title-"] && identifier.length == 17);
  assert(TextNewTemplateNumber() >= 1000);
}

// A template's offered controls survive JSON, a name its shader does not
// declare is passed over, and the groups come front layer first: the
// bundled Shadow template offers its outline's colour, then its shadow's.
static void testTemplatesOfferControls(void) {
  TextLook *look = [TextLook lookWithJSONObject:@{
    @"layers" : @[ @{@"shader" : @"shadow", @"expose" : @[ @"uColor", @"uNothing" ]}, @{@"shader" : @"face"} ]
  }];
  assert([[TextLook lookWithJSONString:look.JSONString].layers[0].exposed isEqualToArray:(@[ @"uColor", @"uNothing" ])]);
  assert(!look.layers[1].JSONObject[@"expose"]);
  NSArray<TextExposedGroup *> *groups = TextExposedGroups(look);
  assert(groups.count == 1 && groups[0].layerIndex == 0 && groups[0].parameters.count == 1);
  NSURL *templates = [NSURL fileURLWithPath:@(getenv("KF_TEMPLATES"))];
  TextTemplate *shadow = nil;
  for (TextTemplate *each in [[TextTemplateLibrary alloc] initWithBundledDirectory:templates userDirectory:nil].templates)
    if ([each.identifier isEqualToString:@"shadow"]) shadow = each;
  NSArray<TextExposedGroup *> *offered = TextExposedGroups(shadow.look);
  assert(offered.count == 2 && [offered[0].title isEqualToString:@"Outline"] && [offered[1].title isEqualToString:@"Shadow"]);
  assert([offered[0].parameters[0].name isEqualToString:@"uColor"] && [offered[0].parameters[0].label isEqualToString:@"Color"]);
  // Each tab shows its shader's symbol unless the template names its own.
  assert([offered[0].symbol isEqualToString:@"pencil.and.outline"] && [offered[1].symbol isEqualToString:@"shadow"]);
  TextLayer *own = [TextLayer layerWithJSONObject:@{@"shader" : @"outline", @"symbol" : @"star"}];
  assert([own.symbol isEqualToString:@"star"] && [[TextLayer layerWithJSONObject:own.JSONObject].symbol isEqualToString:@"star"]);
  own.symbol = nil;
  assert([own.symbol isEqualToString:@"pencil.and.outline"] && !own.JSONObject[@"symbol"]);
  assert(![TextLayer layerWithSource:@"void mainImage(out vec4 c, in vec2 p) { c = vec4(0.0); }"].symbol);
}

// A shader's title takes a symbol, whose name completes from a list of
// symbols that suit a layer, and only there.
static void testTitlesCompleteSymbols(void) {
  NSString *title = @"// #title \"Glow\" symbol=\"spark";
  NSArray *names = [TextShaderCompletionsAt(title, title.length - 5) valueForKey:@"name"];
  assert([names containsObject:@"sparkles"] && [names containsObject:@"pencil.and.outline"]);
  assert(!TextShaderCompletionsAt(@"uniform float uGlow;", 14) && !TextShaderCompletionsAt(@"// #title \"Glow\"", 12));
  assert([TextShaderLibrary symbolInSource:@"// #title \"Glow\" symbol=\"sun.max\"\n"] != nil);
}

// The Creator's Motion tab holds the style's phases and an entry for each
// layer: taken back unchanged it leaves the style as it was, an edit lands in
// the model, and a document that is not JSON or lists the wrong number of
// layers changes nothing and says why.
static void testCreatorMotionDocument(void) {
  NSURL *templates = [NSURL fileURLWithPath:@(getenv("KF_TEMPLATES"))];
  TextTemplate *extrude = nil;
  for (TextTemplate *each in [[TextTemplateLibrary alloc] initWithBundledDirectory:templates userDirectory:nil].templates)
    if ([each.identifier isEqualToString:@"extrude"]) extrude = each;
  TextCreatorModel *model = [[TextCreatorModel alloc] initWithTemplate:extrude];
  NSDictionary *before = [model templateWithIdentifier:@"extrude" number:20].manifest;
  NSString *text = TextCreatorMotionText(model);
  NSDictionary *json = [NSJSONSerialization JSONObjectWithData:[text dataUsingEncoding:NSUTF8StringEncoding] options:0 error:NULL];
  assert(json[@"in"] && json[@"words"] && json[@"hold"] && json[@"out"] && [json[@"layers"] count] == model.layers.count);
  assert([json[@"layers"][0][@"layer"] isEqualToString:@"Extrude"] && json[@"layers"][0][@"hold"]);
  NSString *problem = nil;
  NSInteger line = 0;
  assert(TextCreatorTakeMotion(text, model, &problem, &line) && !problem);
  assert([[model templateWithIdentifier:@"extrude" number:20].manifest isEqual:before]);
  NSMutableDictionary *edited = [json mutableCopy];
  edited[@"hold"] = @{@"whole" : @[ @{@"property" : @"rotate", @"wave" : @{@"shape" : @"sine", @"amplitude" : @2, @"periodMs" : @1000}} ]};
  NSData *data = [NSJSONSerialization dataWithJSONObject:edited options:0 error:NULL];
  assert(TextCreatorTakeMotion([[NSString alloc] initWithData:data encoding:NSUTF8StringEncoding], model, &problem, &line));
  assert(model.holdPhase.whole.count == 1 && model.holdPhase.whole[0].wave.amplitude == 2 && model.layers[0].motion.in.count == 1);
  edited[@"words"] = @{@"word" : @[ @{@"property" : @"scale", @"keyframes" : @[ @{@"atMs" : @0, @"value" : @0.5}, @{@"atMs" : @200, @"value" : @1} ]} ]};
  data = [NSJSONSerialization dataWithJSONObject:edited options:0 error:NULL];
  assert(TextCreatorTakeMotion([[NSString alloc] initWithData:data encoding:NSUTF8StringEncoding], model, &problem, &line));
  assert(model.wordsPhase.word.count == 1 && ![model templateWithIdentifier:@"extrude" number:20].look.motion.words.isEmpty);
  edited[@"layers"] = @[];
  data = [NSJSONSerialization dataWithJSONObject:edited options:0 error:NULL];
  assert(!TextCreatorTakeMotion([[NSString alloc] initWithData:data encoding:NSUTF8StringEncoding], model, &problem, &line));
  assert([problem containsString:@"2 layers"] && model.layers[0].motion.in.count == 1);
  assert(!TextCreatorTakeMotion(@"{\n  \"in\": {,\n}", model, &problem, &line) && problem && line == 2);
}

// The Motion tab offers what fits where the caret is: an easing's choices in
// an emptied easing, the keys of a keyframe, a wave or a layer's entry, a
// hold track's wave rather than keyframes, a layer's own controls for its
// track's value, and nothing between values.
static void testMotionCompletionsFitTheirPlace(void) {
  NSArray *controls = @[ @[], @[ @[ @"uDepth", @"Depth" ], @[ @"uFront", @"Front" ] ] ];
  NSArray<NSString *> *(^names)(NSString *) = ^NSArray<NSString *> *(NSString *before) {
    return [TextMotionCompletionsAt(before, before.length, controls) valueForKey:@"name"];
  };
  NSString *keyframe = @"{\n  \"in\": {\"whole\": [{\"property\": \"scale\", \"keyframes\": [{\"atMs\": 0, ";
  assert([names([keyframe stringByAppendingString:@"\"easing\": \""]) containsObject:@"back-out"]);
  assert([names([keyframe stringByAppendingString:@"\"easing\": \""]) count] == 5);
  NSArray *keyframeKeys = names([keyframe stringByAppendingString:@"\""]);
  assert([keyframeKeys isEqualToArray:(@[ @"atMs", @"value", @"easing", @"overshoot" ])]);
  assert([names(@"{\"in\": {\"whole\": [{\"property\": \"") containsObject:@"rotateY"]);
  assert([names(@"{\"hold\": {\"word\": [{\"") containsObject:@"wave"] && ![names(@"{\"hold\": {\"word\": [{\"") containsObject:@"keyframes"]);
  assert([names(@"{\"hold\": {\"word\": [{\"wave\": {\"shape\": \"") containsObject:@"noise"]);
  assert([names(@"{\"hold\": {\"word\": [{\"wave\": {\"") containsObject:@"staggerMs"]);
  NSString *layers = @"{\"layers\": [{\"layer\": \"Face\"}, {\"layer\": \"Extrude\", \"in\": [{\"value\": \"";
  assert([names(layers) isEqualToArray:(@[ @"uDepth", @"uFront" ])]);
  assert([names(@"{\"layers\": [{\"") containsObject:@"layer"] && [names(@"{\"") containsObject:@"hold"]);
  assert([names(@"{\"") containsObject:@"words"] && [names(@"{\"layers\": [{\"") containsObject:@"words"]);
  assert([names(@"{\"words\": {\"word\": [{\"") isEqualToArray:(@[ @"property", @"keyframes" ])]);
  assert([names(@"{\"in\": {\"") containsObject:@"character"]);
  assert([names(@"{\"in\": {\"character\": {\"") isEqualToArray:(@[ @"cycle", @"spreadMs", @"order" ])]);
  assert([names(@"{\"in\": {\"character\": {\"order\": \"") containsObject:@"middle"]);
  assert([names(@"{\"in\": {\"character\": {\"cycle\": [[{\"") isEqualToArray:(@[ @"property", @"keyframes" ])]);
  assert(!names(@"{\"in\": {\"whole\": [{\"property\": ").count);
  assert([names(@"{\"layers\": [{\"layer\": \"Face\", \"hold\": [{\"") containsObject:@"wave"]);
}

// A style written out for an assistant comes back whole, its own shaders
// in sections and the bundled ones by name, even from inside a reply's code
// fence and chat; code with no `// #look` is not a style, and a style whose
// JSON cannot be read says so.
static void testStylesTravelAsText(void) {
  TextTemplate *source = [TextTemplate templateWithManifest:@{
    @"id" : @"src", @"number" : @5, @"name" : @"Source",
    @"style" : [[TextLook lookWithJSONString:FullLook].JSONObject mutableCopy]
  }];
  NSString *text = TextStyleExchangeText(source);
  assert([text hasPrefix:@"// #look\n"] && [text containsString:@"\"source\" : \"shader\""] &&
         [text containsString:@"// #shader shader\n// #float max=4 default=2\nuniform float uMine;"] && [text containsString:@"\"shader\" : \"outline\""]);
  NSString *problem = @"unset";
  TextTemplate *back = TextStyleFromExchange(text, source, &problem);
  assert(back && !problem && [back.manifest isEqual:source.manifest]);
  NSString *reply = [NSString stringWithFormat:@"Here is the style with a deeper shadow:\n\n```\n%@```\n\nEnjoy!", text];
  assert([TextStyleFromExchange(reply, source, NULL).manifest isEqual:source.manifest]);
  assert(!TextStyleFromExchange(@"void mainImage(out vec4 c, in vec2 p) { c = below(p); }", source, &problem) && !problem);
  assert(!TextStyleFromExchange(@"// #look\n{\"font\": ", source, &problem) && problem.length);
}

// The schema for an assistant carries the guide, the bundled shaders and
// every input and helper the host gives a shader, so a new one cannot go
// undocumented.
static void testAuthoringSchemaCoversTheHost(void) {
  NSString *guidePath = [@(getenv("KF_SHADERS")) stringByAppendingPathComponent:@"../authoring.md"];
  NSString *guide = [NSString stringWithContentsOfFile:guidePath encoding:NSUTF8StringEncoding error:NULL];
  assert(guide.length);
  NSString *document = TextAuthoringSchema(guide, @[ @"Anton-Regular" ]);
  assert([document containsString:guide] && [document containsString:@"### outline"] && [document containsString:@"### extrude"]);
  assert([document containsString:@"- `pill`: Pill"] && [document containsString:@"`Anton-Regular`"]);
  NSString *prelude = TextShaderHost.host.declarations;
  NSRegularExpression *names = [NSRegularExpression
      regularExpressionWithPattern:@"^(?:#define|float|int|bool|vec2|vec3|vec4|void) +([A-Za-z_][A-Za-z0-9_]*)"
                           options:NSRegularExpressionAnchorsMatchLines
                             error:NULL];
  NSSet<NSString *> *known = TextShaderNames();
  for (NSTextCheckingResult *match in [names matchesInString:prelude options:0 range:NSMakeRange(0, prelude.length)]) {
    NSString *name = [prelude substringWithRange:[match rangeAtIndex:1]];
    if ([name hasPrefix:@"ss"]) continue;
    if (![known containsObject:name]) fprintf(stderr, "undocumented: %s\n", name.UTF8String);
    NSString *quoted = [NSString stringWithFormat:@"`%@`", name];
    assert([known containsObject:name] && [document containsString:quoted]);
  }
}

int main(void) {
  @autoreleasepool {
    [TextShaderLibrary useDirectory:[NSURL fileURLWithPath:@(getenv("KF_SHADERS"))]];
    testHexColours();
    testLooksRoundTrip();
    testLooksReadLeniently();
    testManifestsOverTheBase();
    testTemplatesLimitTheirFonts();
    testBundledTemplates();
    testSavedTemplatesReload();
    testWatchedFolderReloads();
    testCreatorModelRoundTrip();
    testTemplatesOfferControls();
    testTitlesCompleteSymbols();
    testCreatorMotionDocument();
    testMotionCompletionsFitTheirPlace();
    testStylesTravelAsText();
    testAuthoringSchemaCoversTheHost();
  }
  puts("LookTests passed");
  return 0;
}
