/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#import "TextCreatorMotion.h"

#import "TextLookJSON.h"

NSString *TextCreatorMotionText(TextCreatorModel *model) {
  TextMotion *motion = [[TextMotion alloc] initWithIn:model.inPhase words:model.wordsPhase hold:model.holdPhase out:model.outPhase];
  NSMutableDictionary *json = [motion.JSONObject mutableCopy];
  // The hold and Word by Word phases show even when empty, so their places
  // are plain to see.
  if (!json[@"hold"]) json[@"hold"] = @{@"whole" : @[], @"word" : @[]};
  if (!json[@"words"]) json[@"words"] = @[];
  NSMutableArray *layers = [NSMutableArray array];
  for (TextLayer *layer in model.layers) {
    NSMutableDictionary *entry = [layer.motion.JSONObject mutableCopy] ?: [NSMutableDictionary dictionary];
    entry[@"layer"] = layer.title;
    [layers addObject:entry];
  }
  json[@"layers"] = layers;
  NSData *data = [NSJSONSerialization dataWithJSONObject:json
                                                 options:NSJSONWritingPrettyPrinted | NSJSONWritingSortedKeys |
                                                         NSJSONWritingWithoutEscapingSlashes
                                                   error:NULL];
  NSString *text = data ? [[NSString alloc] initWithData:data encoding:NSUTF8StringEncoding] : @"{}";
  // Pretty printing spreads an empty list over three lines.
  NSRegularExpression *empty = [NSRegularExpression regularExpressionWithPattern:@"\\[\\s*\\]" options:0 error:NULL];
  return [empty stringByReplacingMatchesInString:text options:0 range:NSMakeRange(0, text.length) withTemplate:@"[]"];
}

TextMotionPhase *TextCreatorPhase(TextCreatorModel *model, TextMotionPhaseKind kind) {
  switch (kind) {
    case TextMotionPhaseIn: return model.inPhase;
    case TextMotionPhaseWords: return model.wordsPhase;
    case TextMotionPhaseHold: return model.holdPhase;
    case TextMotionPhaseOut: return model.outPhase;
  }
  return model.inPhase;
}

// The line holding character `index` of `text`, from 1.
static NSInteger TextLineOfIndex(NSString *text, NSUInteger index) {
  NSInteger line = 1;
  for (NSUInteger i = 0; i < MIN(index, text.length); ++i)
    if ([text characterAtIndex:i] == '\n') ++line;
  return line;
}

BOOL TextCreatorTakeMotion(NSString *text, TextCreatorModel *model, NSString **problem, NSInteger *line) {
  *problem = nil;
  *line = 0;
  NSError *error = nil;
  id json = [NSJSONSerialization JSONObjectWithData:[text dataUsingEncoding:NSUTF8StringEncoding] ?: [NSData data]
                                            options:0
                                              error:&error];
  if (![json isKindOfClass:NSDictionary.class]) {
    NSNumber *index = error.userInfo[@"NSJSONSerializationErrorIndex"];
    *problem = json ? @"The motion is a JSON object." : (error.userInfo[NSDebugDescriptionErrorKey] ?: @"This is not JSON.");
    if (index) *line = TextLineOfIndex(text, index.unsignedIntegerValue);
    return NO;
  }
  NSArray *layers = json[@"layers"];
  NSUInteger count = model.layers.count;
  if (![layers isKindOfClass:NSArray.class] || layers.count != count) {
    *problem = [NSString stringWithFormat:@"\"layers\" lists one entry for each of the %lu layers, back to front.", (unsigned long)count];
    return NO;
  }
  TextMotion *motion = [TextMotion motionWithJSONObject:json];
  model.inPhase = motion.in;
  model.wordsPhase = motion.words;
  model.holdPhase = motion.hold;
  model.outPhase = motion.out;
  for (NSUInteger i = 0; i < count; ++i) model.layers[i].motion = [TextLayerMotion layerMotionWithJSONObject:layers[i]];
  return YES;
}
