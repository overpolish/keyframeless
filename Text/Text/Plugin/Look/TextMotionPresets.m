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

static NSDictionary *Phase(NSArray *whole, NSArray *word, double wordDelayMs) {
  return @{@"whole" : whole, @"word" : word, @"wordDelayMs" : @(wordDelayMs)};
}

// In order of the pop-up. Each is a phase in TextLookJSON.h's form.
static NSArray<NSArray *> *TextPresets(BOOL out) {
  if (out) {
    NSDictionary *fade = Track(@"opacity", @[ Key(0, 1), Key(150, 0) ]);
    return @[
      @[ @"Fade", Phase(@[ fade ], @[], 0) ],
      @[ @"Sink", Phase(@[ fade, Track(@"offsetY", @[ Key(0, 0), EasedKey(150, 0.3, @"ease-in") ]) ], @[], 0) ],
      @[ @"Lift", Phase(@[ fade, Track(@"offsetY", @[ Key(0, 0), EasedKey(150, -0.25, @"ease-in") ]) ], @[], 0) ],
      @[ @"Shrink", Phase(@[ fade, Track(@"scale", @[ Key(0, 1), EasedKey(150, 0.8, @"ease-in") ]) ], @[], 0) ],
      @[ @"Words", Phase(@[], @[ Track(@"opacity", @[ Key(0, 1), Key(90, 0) ]) ], 50) ],
      @[ @"Flip", Phase(@[ Track(@"rotateY", @[ Key(0, 0), EasedKey(200, -90, @"ease-in") ]),
                           Track(@"opacity", @[ Key(140, 1), Key(200, 0) ]) ], @[], 0) ],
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
    @[ @"Fade", Phase(@[ Track(@"opacity", @[ Key(0, 0), Key(200, 1) ]) ], @[], 0) ],
    @[ @"Words", Phase(@[], @[ Track(@"opacity", @[ Key(0, 0), Key(90, 1) ]) ], 70) ],
    @[ @"Rise", Phase(rise, rise, 80) ],
    @[ @"Pop", Phase(pop, pop, 60) ],
    @[ @"Flip", Phase(flip, flip, 80) ],
    @[ @"Slide", Phase(@[ Track(@"offsetX", @[ Key(0, -0.6), EasedKey(250, 0, @"ease-out") ]),
                          Track(@"opacity", @[ Key(0, 0), Key(150, 1) ]) ], @[], 0) ],
  ];
}

NSArray<NSString *> *TextMotionPresetNames(BOOL out) {
  NSMutableArray<NSString *> *names = [NSMutableArray arrayWithObject:@"None"];
  for (NSArray *preset in TextPresets(out)) [names addObject:preset[0]];
  return names;
}

static TextMotionPhase *TextPhaseFromJSON(NSDictionary *json) {
  return [TextMotion motionWithJSONObject:@{@"in" : json}].in;
}

TextMotionPhase *TextMotionPreset(NSString *name, BOOL out) {
  for (NSArray *preset in TextPresets(out))
    if ([preset[0] isEqualToString:name]) return TextPhaseFromJSON(preset[1]);
  return [TextMotion still].in;
}

// Phases compare by their JSON, which rounds times to whole milliseconds.
static NSDictionary *TextPhaseJSON(TextMotionPhase *phase) {
  return [[TextMotion alloc] initWithIn:phase out:[TextMotion still].out].JSONObject[@"in"];
}

NSString *TextMotionPresetName(TextMotionPhase *phase, BOOL out) {
  if (phase.isEmpty) return @"None";
  NSDictionary *json = TextPhaseJSON(phase);
  for (NSArray *preset in TextPresets(out))
    if ([TextPhaseJSON(TextPhaseFromJSON(preset[1])) isEqual:json]) return preset[0];
  return nil;
}
