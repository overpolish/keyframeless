/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#import "TextMotionCompletions.h"

// An object or list open at the caret: its bracket, the key it is the value
// of (or, for an object in a list, the list's key), and for a list how many
// objects it has opened.
@interface TextOpen : NSObject
@property(nonatomic) unichar bracket;
@property(nonatomic, copy, nullable) NSString *key;
@property(nonatomic) NSInteger objects;
@end
@implementation TextOpen
@end

static NSArray<CECompletion *> *TextChoices(NSArray<NSArray<NSString *> *> *pairs) {
  NSMutableArray<CECompletion *> *choices = [NSMutableArray array];
  for (NSArray<NSString *> *pair in pairs) [choices addObject:[[CECompletion alloc] initWithName:pair[0] detail:pair[1] insert:pair[0]]];
  return choices;
}

static NSArray<CECompletion *> *TextKeysFor(NSArray<TextOpen *> *open) {
  TextOpen *top = open.lastObject, *parent = open.count > 1 ? open[open.count - 2] : nil;
  if (!top || top.bracket != '{') return @[];
  if (open.count == 1)
    return TextChoices(@[ @[ @"in", @"comes on" ], @[ @"words", @"each word as it is said" ], @[ @"hold", @"keeps moving" ],
                          @[ @"out", @"goes off" ], @[ @"layers", @"each layer's own" ] ]);
  if (open.count == 2)
    return TextChoices(@[ @[ @"whole", @"the text as one" ], @[ @"word", @"each word in turn" ],
                          @[ @"character", @"each character in turn" ] ]);
  if (open.count == 3 && [top.key isEqualToString:@"character"])
    return TextChoices(@[ @[ @"cycle", @"sets of tracks, character by character" ], @[ @"spreadMs", @"first to last start, in ms" ],
                          @[ @"order", @"which starts first" ] ]);
  BOOL inLayers = [open[1].key isEqualToString:@"layers"];
  if (inLayers && open.count == 3)
    return TextChoices(@[ @[ @"layer", @"its title" ], @[ @"in", @"comes on" ], @[ @"words", @"each word as it is said" ],
                          @[ @"hold", @"keeps moving" ], @[ @"out", @"goes off" ] ]);
  if ([top.key isEqualToString:@"wave"])
    return TextChoices(@[ @[ @"shape", @"sine, triangle or noise" ], @[ @"amplitude", @"how far it swings" ],
                          @[ @"periodMs", @"once around, in ms" ], @[ @"staggerMs", @"each word behind the last" ] ]);
  if (parent.bracket == '[' && [top.key isEqualToString:@"keyframes"])
    return TextChoices(@[ @[ @"atMs", @"when, in ms" ], @[ @"value", @"the value there" ], @[ @"easing", @"into it" ],
                          @[ @"overshoot", @"for back-out" ] ]);
  if (parent.bracket != '[') return @[];
  // A track: a pose's in the phases, a control's in a layer's entry.
  NSString *phase = inLayers ? top.key : open[1].key;
  BOOL hold = [phase isEqualToString:@"hold"];
  NSArray *target = inLayers ? @[ @"value", @"the control it moves" ] : @[ @"property", @"what it moves" ];
  NSArray *body = hold ? @[ @"wave", @"how it swings" ] : @[ @"keyframes", @"values over time" ];
  return TextChoices(@[ target, body ]);
}

static NSArray<CECompletion *> *TextValuesFor(NSString *key, NSArray<TextOpen *> *open,
                                             NSArray<NSArray<NSArray<NSString *> *> *> *layerControls) {
  if ([key isEqualToString:@"easing"])
    return TextChoices(@[ @[ @"linear", @"steady" ], @[ @"ease-in", @"starts slow" ], @[ @"ease-out", @"ends slow" ],
                          @[ @"ease-in-out", @"both" ], @[ @"back-out", @"past and back" ] ]);
  if ([key isEqualToString:@"order"])
    return TextChoices(@[ @[ @"forward", @"first to last" ], @[ @"backward", @"last to first" ], @[ @"middle", @"middle out" ],
                          @[ @"random", @"any order" ] ]);
  if ([key isEqualToString:@"shape"])
    return TextChoices(@[ @[ @"sine", @"smooth swing" ], @[ @"triangle", @"even swing" ], @[ @"noise", @"wanders, word by word" ] ]);
  if ([key isEqualToString:@"property"])
    return TextChoices(@[ @[ @"opacity", @"0 to 1" ], @[ @"scale", @"1 is its size" ], @[ @"offsetX", @"ems across" ],
                          @[ @"offsetY", @"ems down" ], @[ @"rotate", @"degrees clockwise" ], @[ @"rotateX", @"degrees, like a card" ],
                          @[ @"rotateY", @"degrees, like a card" ] ]);
  if ([key isEqualToString:@"value"] && open.count > 2 && [open[1].key isEqualToString:@"layers"]) {
    NSInteger layer = open[1].objects - 1;
    if (layer >= 0 && layer < (NSInteger)layerControls.count) return TextChoices(layerControls[(NSUInteger)layer]);
  }
  return @[];
}

NSArray<CECompletion *> *TextMotionCompletionsAt(NSString *text, NSUInteger start,
                                                 NSArray<NSArray<NSArray<NSString *> *> *> *layerControls) {
  NSMutableArray<TextOpen *> *open = [NSMutableArray array];
  NSMutableString *string = nil;
  NSString *lastString = nil, *key = nil;
  BOOL escaped = NO, afterColon = NO, stringIsValue = NO;
  for (NSUInteger i = 0; i < MIN(start, text.length); ++i) {
    unichar c = [text characterAtIndex:i];
    if (string) {
      if (escaped) escaped = NO;
      else if (c == '\\') escaped = YES;
      else if (c == '"') {
        lastString = [string copy];
        string = nil;
        continue;
      }
      if (string) [string appendFormat:@"%C", c];
      continue;
    }
    if ([NSCharacterSet.whitespaceAndNewlineCharacterSet characterIsMember:c]) continue;
    if (c == '"') {
      string = [NSMutableString string];
      stringIsValue = afterColon;
    } else if (c == ':') {
      key = lastString;
      afterColon = YES;
    } else if (c == '{' || c == '[') {
      TextOpen *opened = [[TextOpen alloc] init];
      opened.bracket = c;
      TextOpen *within = open.lastObject;
      if (afterColon) opened.key = key;
      else if (within.bracket == '[') {
        opened.key = within.key;
        if (c == '{') within.objects += 1;
      }
      [open addObject:opened];
      afterColon = NO;
    } else if (c == '}' || c == ']') {
      [open removeLastObject];
      afterColon = NO;
    } else if (c == ',') {
      afterColon = NO;
    }
  }
  if (!string) return @[];
  return stringIsValue ? TextValuesFor(key, open, layerControls) : TextKeysFor(open);
}
