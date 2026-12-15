/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#import "TextShaderVocabulary.h"

// Each name with what it is and what accepting it inserts.
static NSArray<NSArray<NSString *> *> *TextShaderEntries(void) {
  return @[
    @[ @"iResolution", @"vec3: the frame's size", @"iResolution" ], @[ @"iTime", @"float: seconds into the clip", @"iTime" ],
    @[ @"iDuration", @"float: the clip's length", @"iDuration" ], @[ @"iEm", @"float: the type size", @"iEm" ],
    @[ @"iOutline", @"float: the look's outline width", @"iOutline" ],
    @[ @"iPixel", @"float: frame pixels per output pixel", @"iPixel" ],
    @[ @"iOpacity", @"float: the whole text's opacity", @"iOpacity" ], @[ @"iBox", @"vec4: the text's box", @"iBox" ],
    @[ @"iLineCount", @"int: how many lines", @"iLineCount" ], @[ @"iLine", @"vec4 iLine(int): a line's box", @"iLine(" ],
    @[ @"iTextColor", @"vec4: the clip's Color", @"iTextColor" ], @[ @"iAccentColor", @"vec4: the accent's colour", @"iAccentColor" ],
    @[ @"iSaidColor", @"vec4: the said word's colour", @"iSaidColor" ],
    @[ @"iAccentApart", @"bool: accents take their colour", @"iAccentApart" ],
    @[ @"iSaidApart", @"bool: the said word takes its colour", @"iSaidApart" ],
    @[ @"iHasSaid", @"bool: a word is being said", @"iHasSaid" ], @[ @"iSaidFrom", @"vec4: the word before's box", @"iSaidFrom" ],
    @[ @"iSaidWord", @"int: the said word's index, -1 for none", @"iSaidWord" ],
    @[ @"iSaidTo", @"vec4: the said word's box", @"iSaidTo" ],
    @[ @"iSaidLine", @"vec4: baselines and type sizes", @"iSaidLine" ],
    @[ @"iSaidSince", @"float: seconds since the said word was said", @"iSaidSince" ],
    @[ @"iSaidOpacity", @"float: the said word's opacity", @"iSaidOpacity" ],
    @[ @"saidSlide", @"float saidSlide(float arrive): how far slid along the line, arrive of the way there", @"saidSlide(" ],
    @[ @"saidCross", @"float saidCross(float arrive): how far crossed to another line", @"saidCross(" ],
    @[ @"saidFade", @"float saidFade(float arrive): how far faded up", @"saidFade(" ],
    @[ @"saidValue", @"saidValue(uControl): a control's value at the said word, which Word by Word tracks move", @"saidValue(" ],
    @[ @"saidValueAt", @"saidValueAt(uControl, float share): the same, share of the way through the exposure", @"saidValueAt(" ],
    @[ @"iChannel0", @"sampler2D: the layers below", @"iChannel0" ], @[ @"below", @"vec4 below(vec2 p)", @"below(" ],
    @[ @"backdrop", @"vec4 backdrop(vec2 p): the footage under the title", @"backdrop(" ],
    @[ @"iHasBackdrop", @"bool: there is a picture under the title", @"iHasBackdrop" ],
    @[ @"textWord", @"int textWord(vec2 p): -1 between words", @"textWord(" ], @[ @"iWordCount", @"int: how many words", @"iWordCount" ],
    @[ @"wordValue", @"wordValue(uControl, int word): a control's value at a word, which Word by Word tracks move", @"wordValue(" ],
    @[ @"wordValueAt", @"wordValueAt(uControl, int word, float share): the same, share of the way through the exposure",
       @"wordValueAt(" ],
    @[ @"claimWord", @"void claimWord(int word, float coverage): this pixel shows word's content, drawn apart from its glyphs, for motion blur", @"claimWord(" ],
    @[ @"iInEnd", @"float: seconds when the in motion has finished", @"iInEnd" ],
    @[ @"iExposure", @"float: seconds the shutter is open for, 0 when sharp", @"iExposure" ],
    @[ @"exposureSteps", @"int exposureSteps(float travel): moments to draw something moving at", @"exposureSteps(" ],
    @[ @"exposureShare", @"float exposureShare(int i, int steps): how far through the exposure step i is", @"exposureShare(" ],
    @[ @"exposureTimeAt", @"float exposureTimeAt(int i, int steps): the time at step i", @"exposureTimeAt(" ],
    @[ @"rampAverage", @"float rampAverage(float from, float to): mean of a 0 to 1 ramp sliding along", @"rampAverage(" ],
    @[ @"strokeWrittenOver", @"float strokeWrittenOver(vec2 p, float from, float upTo): strokeWritten blurred", @"strokeWrittenOver(" ],
    @[ @"strokeDistance", @"float strokeDistance(vec2 p): to the pen strokes", @"strokeDistance(" ],
    @[ @"strokeProgress", @"float strokeProgress(vec2 p): 0 to 1 along the strokes", @"strokeProgress(" ],
    @[ @"strokeRadius", @"float strokeRadius(vec2 p): half the letter's thickness at the nearest stroke", @"strokeRadius(" ],
    @[ @"strokeWritten", @"float strokeWritten(vec2 p, float upTo): 0 to 1, written by the pen at upTo", @"strokeWritten(" ],
    @[ @"strokeWrittenDistance", @"float strokeWrittenDistance(vec2 p, float upTo): distance to the strokes written so far",
       @"strokeWrittenDistance(" ],
    @[ @"strokeDirection", @"float strokeDirection(vec2 p): the nearest stroke's direction, 0 to pi", @"strokeDirection(" ],
    @[ @"iOutStart", @"float: seconds when the out motion starts", @"iOutStart" ],
    @[ @"random", @"float random(vec2 p): 0 to 1", @"random(" ], @[ @"noise", @"float noise(vec2 p): smooth, 0 to 1", @"noise(" ],
    @[ @"textMasks", @"vec4 textMasks(vec2 p): all, accent, said, before", @"textMasks(" ],
    @[ @"textDistance", @"float textDistance(vec2 p): signed, negative inside the type", @"textDistance(" ],
    @[ @"textNearOpacity", @"float textNearOpacity(vec2 p)", @"textNearOpacity(" ],
    @[ @"accentDistance", @"float accentDistance(vec2 p)", @"accentDistance(" ],
    @[ @"saidDistance", @"float saidDistance(vec2 p)", @"saidDistance(" ],
    @[ @"saidNearOpacity", @"float saidNearOpacity(vec2 p)", @"saidNearOpacity(" ],
    @[ @"previousDistance", @"float previousDistance(vec2 p)", @"previousDistance(" ],
    @[ @"previousNearOpacity", @"float previousNearOpacity(vec2 p)", @"previousNearOpacity(" ],
    @[ @"wholeRest", @"vec2 wholeRest(vec2 p)", @"wholeRest(" ], @[ @"saidRest", @"vec2 saidRest(vec2 p)", @"saidRest(" ],
    @[ @"over", @"vec4 over(vec4 top, vec4 under)", @"over(" ],
    @[ @"premultiplied", @"vec4 premultiplied(vec4 c)", @"premultiplied(" ], @[ @"edge", @"float edge(float d)", @"edge(" ],
    @[ @"boxDistance", @"float boxDistance(vec2 p, vec4 box, float radius)", @"boxDistance(" ],
    @[ @"grow", @"vec4 grow(vec4 box, float by)", @"grow(" ]
  ];
}

NSSet<NSString *> *TextShaderNames(void) {
  NSMutableSet<NSString *> *names = [NSMutableSet set];
  for (NSArray<NSString *> *entry in TextShaderEntries()) [names addObject:entry[0]];
  return names;
}

NSSet<NSString *> *TextShaderDirectiveKinds(void) {
  return [NSSet setWithArray:@[ @"#float", @"#int", @"#bool", @"#color", @"#point", @"#title" ]];
}

// SF Symbols that suit a layer's controls, offered after a title's symbol=.
// A discovery list, not a whitelist: any symbol macOS knows will show.
static NSArray<NSString *> *TextLayerSymbols(void) {
  return @[
    @"textformat", @"textformat.size", @"character", @"bold", @"italic", @"underline", @"strikethrough", @"highlighter",
    @"pencil", @"pencil.and.outline", @"pencil.tip", @"paintbrush", @"paintbrush.pointed", @"paintpalette", @"swatchpalette",
    @"eyedropper", @"drop", @"circle.lefthalf.filled", @"sun.max", @"sparkles", @"sparkle", @"lightbulb", @"flame", @"bolt",
    @"moon", @"star", @"shadow", @"cube", @"square.stack.3d.up", @"rectangle.fill", @"capsule.fill", @"circle", @"square",
    @"text.bubble", @"quote.bubble", @"signature", @"scribble", @"waveform.path", @"wand.and.stars", @"camera.filters",
    @"slider.horizontal.3", @"dial.medium", @"ruler", @"move.3d", @"rotate.3d", @"scale.3d", @"wind", @"rays", @"light.max",
    @"square.on.square", @"circle.dotted", @"viewfinder"
  ];
}

NSArray<CECompletion *> *TextShaderCompletionsAt(NSString *text, NSUInteger wordStart) {
  static NSRegularExpression *pattern;
  static NSArray<CECompletion *> *symbols;
  static dispatch_once_t once;
  dispatch_once(&once, ^{
    pattern = [NSRegularExpression regularExpressionWithPattern:@"//\\s*#title\\s+\"[^\"]*\"\\s+symbol=\"$" options:0 error:NULL];
    NSMutableArray<CECompletion *> *all = [NSMutableArray array];
    for (NSString *symbol in TextLayerSymbols()) [all addObject:[[CECompletion alloc] initWithName:symbol detail:@"SF Symbol" insert:symbol]];
    symbols = all;
  });
  if (wordStart > text.length) return nil;
  NSRange line = [text lineRangeForRange:NSMakeRange(wordStart, 0)];
  NSRange before = NSMakeRange(line.location, wordStart - line.location);
  return [pattern firstMatchInString:text options:0 range:before] ? symbols : nil;
}

NSArray<CECompletion *> *TextShaderCompletions(void) {
  static NSArray<CECompletion *> *completions;
  static dispatch_once_t once;
  dispatch_once(&once, ^{
    NSMutableArray<CECompletion *> *all = [NSMutableArray array];
    for (NSArray<NSString *> *entry in TextShaderEntries())
      [all addObject:[[CECompletion alloc] initWithName:entry[0] detail:entry[1] insert:entry[2]]];
    NSArray<NSArray<NSString *> *> *directives = @[
      @[ @"#float", @"a slider", @"#float label=\"Amount\" min=0 max=1 default=0.5" ],
      @[ @"#int", @"a whole-number slider", @"#int label=\"Count\" min=1 max=10 default=3" ],
      @[ @"#bool", @"a switch", @"#bool label=\"On\" default=true" ],
      @[ @"#color", @"a colour", @"#color label=\"Color\" default=\"#ffffff\"" ],
      @[ @"#point", @"a handle, in ems from the box's centre", @"#point label=\"Point\" default=\"0,0\"" ],
      @[ @"#wholeframe", @"the layer draws across the whole frame, not only near the text", @"#wholeframe" ],
      @[ @"#title", @"the layer's name, and its symbol in the Style panel", @"#title \"Name\" symbol=\"slider.horizontal.3\"" ]
    ];
    for (NSArray<NSString *> *entry in directives)
      [all addObject:[[CECompletion alloc] initWithName:entry[0] detail:entry[1] insert:entry[2]]];
    for (NSString *function in @[ @"mix", @"smoothstep", @"clamp", @"length", @"distance", @"normalize", @"fract", @"floor",
                                  @"step", @"sin", @"cos", @"abs", @"min", @"max", @"pow", @"mod", @"texture", @"radians" ])
      [all addObject:[[CECompletion alloc] initWithName:function detail:@"GLSL" insert:[function stringByAppendingString:@"("]]];
    completions = all;
  });
  return completions;
}
