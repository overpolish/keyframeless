/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#import "TextMotionPresets.h"

#import "TextLookJSON.h"

static NSDictionary *Track(NSString *property, NSArray *keyframes) {
  return @{@"property" : property, @"keyframes" : keyframes};
}

static NSDictionary *Key(double atMs, double value) {
  return @{@"atMs" : @(atMs), @"value" : @(value)};
}

static NSDictionary *EasedKey(double atMs, double value, NSString *easing) {
  return @{@"atMs" : @(atMs), @"value" : @(value), @"easing" : easing};
}

static NSDictionary *Phase(NSArray *whole, NSArray *word) {
  return @{@"whole" : whole, @"word" : word};
}

// A phase moving only characters, taking `cycle`'s sets in turn over
// `spreadMs` from the first to the last.
static NSDictionary *CharacterPhase(NSArray<NSArray *> *cycle, double spreadMs) {
  return @{@"whole" : @[], @"word" : @[], @"character" : @{@"cycle" : cycle, @"spreadMs" : @(spreadMs), @"order" : @"forward"}};
}

// A character arriving from `value` ems along `property`, fading in, as
// Radial's and Cascade's do.
static NSArray *From(NSString *property, double value) {
  return @[ Track(property, @[ Key(0, value), EasedKey(260, 0, @"ease-out") ]), Track(@"opacity", @[ Key(0, 0), Key(100, 1) ]) ];
}

static NSDictionary *Wave(NSString *property, NSString *shape, double amplitude, double periodMs) {
  return @{@"property" : property, @"wave" : @{@"shape" : shape, @"amplitude" : @(amplitude), @"periodMs" : @(periodMs)}};
}

// Each word turns, rises or shakes on its own: noise differs word to word.
// Wave runs a swell along the characters.
static NSArray<NSArray *> *TextHoldPresets(void) {
  return @[
    @[ @"Wobble", Phase(@[], @[ Wave(@"rotate", @"noise", 2.5, 1400) ]) ],
    @[ @"Float", Phase(@[ Wave(@"offsetY", @"sine", 0.04, 3000) ], @[]) ],
    @[ @"Pulse", Phase(@[ Wave(@"scale", @"sine", 0.03, 1600) ], @[]) ],
    @[ @"Jitter", Phase(@[], @[ Wave(@"offsetX", @"noise", 0.015, 140), Wave(@"offsetY", @"noise", 0.015, 160),
                                Wave(@"rotate", @"noise", 1.2, 150) ]) ],
    @[ @"Wave", CharacterPhase(@[ @[ Wave(@"offsetY", @"sine", 0.06, 1200) ] ], 600) ],
  ];
}

static NSArray<NSArray *> *TextPresets(TextMotionPhaseKind kind);

// The in phase's ways of coming on, each word's tracks, or the whole text's
// where it has none, and its characters', as a word plays them when it is
// said.
static NSArray<NSArray *> *TextWordsPresets(void) {
  NSMutableArray<NSArray *> *presets = [NSMutableArray array];
  for (NSArray *preset in TextPresets(TextMotionPhaseIn)) {
    NSDictionary *phase = preset[1];
    NSMutableDictionary *words = [@{@"word" : [phase[@"word"] count] ? phase[@"word"] : phase[@"whole"]} mutableCopy];
    if (phase[@"character"]) words[@"character"] = phase[@"character"];
    [presets addObject:@[ preset[0], words ]];
  }
  return presets;
}

// In order of the pop-up. Each is a phase in TextLookJSON.h's form.
static NSArray<NSArray *> *TextPresets(TextMotionPhaseKind kind) {
  if (kind == TextMotionPhaseHold) return TextHoldPresets();
  if (kind == TextMotionPhaseWords) return TextWordsPresets();
  if (kind == TextMotionPhaseOut) {
    NSDictionary *fade = Track(@"opacity", @[ Key(0, 1), Key(150, 0) ]);
    return @[
      @[ @"Fade", Phase(@[ fade ], @[]) ],
      @[ @"Sink", Phase(@[ fade, Track(@"offsetY", @[ Key(0, 0), EasedKey(150, 0.3, @"ease-in") ]) ], @[]) ],
      @[ @"Lift", Phase(@[ fade, Track(@"offsetY", @[ Key(0, 0), EasedKey(150, -0.25, @"ease-in") ]) ], @[]) ],
      @[ @"Shrink", Phase(@[ fade, Track(@"scale", @[ Key(0, 1), EasedKey(150, 0.8, @"ease-in") ]) ], @[]) ],
      @[ @"Flip", Phase(@[ Track(@"rotateY", @[ Key(0, 0), EasedKey(200, -90, @"ease-in") ]),
                           Track(@"opacity", @[ Key(140, 1), Key(200, 0) ]) ], @[]) ],
    ];
  }
  NSArray *rise = @[
    Track(@"offsetY", @[ Key(0, 0.4), EasedKey(180, 0, @"ease-out") ]), Track(@"opacity", @[ Key(0, 0), Key(120, 1) ])
  ];
  NSDictionary *popScale = Track(@"scale", @[ Key(0, 0.75), @{@"atMs" : @220, @"value" : @1, @"easing" : @"back-out", @"overshoot" : @2.5} ]);
  NSArray *pop = @[ popScale, Track(@"opacity", @[ Key(0, 0), Key(50, 1) ]) ];
  NSDictionary *turn = Track(@"rotateY", @[ Key(0, 90), @{@"atMs" : @320, @"value" : @0, @"easing" : @"back-out", @"overshoot" : @1.2} ]);
  NSArray *flip = @[ turn, Track(@"opacity", @[ Key(0, 0), Key(60, 1) ]) ];
  return @[
    @[ @"Fade", Phase(@[ Track(@"opacity", @[ Key(0, 0), Key(200, 1) ]) ], @[]) ],
    @[ @"Rise", Phase(@[], rise) ],
    @[ @"Pop", Phase(@[], pop) ],
    @[ @"Flip", Phase(@[], flip) ],
    @[ @"Slide", Phase(@[ Track(@"offsetX", @[ Key(0, -0.6), EasedKey(250, 0, @"ease-out") ]),
                          Track(@"opacity", @[ Key(0, 0), Key(150, 1) ]) ], @[]) ],
    @[ @"Radial", CharacterPhase(@[ From(@"offsetX", -0.6), From(@"offsetY", -0.6), From(@"offsetX", 0.6), From(@"offsetY", 0.6) ], 300) ],
    @[ @"Cascade", CharacterPhase(@[ From(@"offsetY", -0.5) ], 400) ],
    @[ @"Typewriter", CharacterPhase(@[ @[ Track(@"opacity", @[ Key(0, 0), Key(1, 1) ]) ] ], 800) ],
  ];
}

NSArray<NSString *> *TextMotionPresetNames(TextMotionPhaseKind kind) {
  NSMutableArray<NSString *> *names = [NSMutableArray arrayWithObject:@"None"];
  for (NSArray *preset in TextPresets(kind)) [names addObject:preset[0]];
  return names;
}

// A phase is read in its own place in a motion, as only the hold phase takes
// waves and the Word by Word phase has no whole-text tracks.
static TextMotionPhase *TextPhaseFromJSON(id json, TextMotionPhaseKind kind) {
  if (kind == TextMotionPhaseHold) return [TextMotion motionWithJSONObject:@{@"hold" : json}].hold;
  if (kind == TextMotionPhaseWords) return [TextMotion motionWithJSONObject:@{@"words" : json}].words;
  return [TextMotion motionWithJSONObject:@{@"in" : json}].in;
}

TextMotionPhase *TextMotionPreset(NSString *name, TextMotionPhaseKind kind) {
  for (NSArray *preset in TextPresets(kind))
    if ([preset[0] isEqualToString:name]) return TextPhaseFromJSON(preset[1], kind);
  return [TextMotion still].in;
}

// Phases compare by their JSON, which rounds times to whole milliseconds.
static NSDictionary *TextPhaseJSON(TextMotionPhase *phase) {
  TextMotionPhase *none = [TextMotion still].in;
  return [[TextMotion alloc] initWithIn:none words:none hold:phase out:none].JSONObject[@"hold"];
}

NSString *TextMotionPresetName(TextMotionPhase *phase, TextMotionPhaseKind kind) {
  if (phase.isEmpty) return @"None";
  NSDictionary *json = TextPhaseJSON(phase);
  for (NSArray *preset in TextPresets(kind))
    if ([TextPhaseJSON(TextPhaseFromJSON(preset[1], kind)) isEqual:json]) return preset[0];
  return nil;
}
