/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#import "TextStyleExchange.h"

static NSString *const TextExchangeLook = @"// #look", *const TextExchangeShader = @"// #shader";

// A section name from the layer's `// #title "..."`: lower case, words joined
// by hyphens; "shader" without a title.
static NSString *TextSectionName(NSString *source) {
  NSString *title = @"shader";
  NSRegularExpression *pattern = [NSRegularExpression regularExpressionWithPattern:@"^[ \\t]*//[ \\t]*#title[ \\t]+\"([^\"]*)\""
                                                                           options:NSRegularExpressionAnchorsMatchLines
                                                                             error:NULL];
  NSTextCheckingResult *match = [pattern firstMatchInString:source options:0 range:NSMakeRange(0, source.length)];
  if (match) title = [source substringWithRange:[match rangeAtIndex:1]];
  NSMutableString *name = [NSMutableString string];
  BOOL gap = NO;
  for (NSUInteger i = 0; i < title.length; ++i) {
    unichar c = [title.lowercaseString characterAtIndex:i];
    if ((c >= 'a' && c <= 'z') || (c >= '0' && c <= '9')) {
      if (gap && name.length) [name appendString:@"-"];
      [name appendFormat:@"%C", c];
      gap = NO;
    } else {
      gap = YES;
    }
  }
  return name.length ? name : @"shader";
}

NSString *TextStyleExchangeText(TextTemplate *style) {
  NSMutableDictionary *json = [style.manifest[@"style"] mutableCopy];
  NSMutableArray *layers = [NSMutableArray array];
  NSMutableArray<NSArray<NSString *> *> *sections = [NSMutableArray array];
  NSMutableSet<NSString *> *taken = [NSMutableSet set];
  for (NSDictionary *layer in json[@"layers"]) {
    NSString *source = layer[@"source"];
    if (![source isKindOfClass:NSString.class]) {
      [layers addObject:layer];
      continue;
    }
    NSString *base = TextSectionName(source), *name = base;
    for (NSUInteger n = 2; [taken containsObject:name]; ++n) name = [NSString stringWithFormat:@"%@-%lu", base, (unsigned long)n];
    [taken addObject:name];
    NSMutableDictionary *named = [layer mutableCopy];
    named[@"source"] = name;
    [layers addObject:named];
    [sections addObject:@[ name, source ]];
  }
  json[@"layers"] = layers;
  NSData *data = [NSJSONSerialization dataWithJSONObject:json
                                                 options:NSJSONWritingPrettyPrinted | NSJSONWritingSortedKeys |
                                                         NSJSONWritingWithoutEscapingSlashes
                                                   error:NULL];
  NSMutableString *text = [NSMutableString stringWithFormat:@"%@\n%@\n", TextExchangeLook,
                                                            [[NSString alloc] initWithData:data encoding:NSUTF8StringEncoding]];
  NSCharacterSet *trailing = NSCharacterSet.whitespaceAndNewlineCharacterSet;
  for (NSArray<NSString *> *section in sections) {
    NSString *source = section[1];
    while (source.length && [trailing characterIsMember:[source characterAtIndex:source.length - 1]])
      source = [source substringToIndex:source.length - 1];
    [text appendFormat:@"%@ %@\n%@\n", TextExchangeShader, section[0], source];
  }
  return text;
}

static BOOL TextLineIs(NSString *line, NSString *marker) {
  return [[line stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceCharacterSet] hasPrefix:marker];
}

static BOOL TextLineIsFence(NSString *line) {
  return [[line stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceCharacterSet] hasPrefix:@"```"];
}

TextTemplate *TextStyleFromExchange(NSString *text, TextTemplate *current, NSString **problem) {
  if (problem) *problem = nil;
  NSArray<NSString *> *lines = [[text stringByReplacingOccurrencesOfString:@"\r\n" withString:@"\n"] componentsSeparatedByString:@"\n"];
  NSUInteger start = NSNotFound;
  for (NSUInteger i = 0; i < lines.count && start == NSNotFound; ++i)
    if (TextLineIs(lines[i], TextExchangeLook)) start = i;
  if (start == NSNotFound) return nil;
  // The look runs to the first section; a section runs to the next marker or
  // the end of the code block it sits in.
  NSMutableArray<NSString *> *look = [NSMutableArray array];
  NSMutableDictionary<NSString *, NSString *> *sections = [NSMutableDictionary dictionary];
  __block NSString *section = nil;
  __block NSMutableArray<NSString *> *code = nil;
  // A section's code ends in one newline however the reply ended it.
  void (^close)(void) = ^{
    if (!section) return;
    NSString *joined = [code componentsJoinedByString:@"\n"];
    NSCharacterSet *trailing = NSCharacterSet.whitespaceAndNewlineCharacterSet;
    NSUInteger length = joined.length;
    while (length && [trailing characterIsMember:[joined characterAtIndex:length - 1]]) --length;
    sections[section] = [[joined substringToIndex:length] stringByAppendingString:@"\n"];
  };
  for (NSUInteger i = start + 1; i < lines.count; ++i) {
    NSString *line = lines[i];
    if (TextLineIs(line, TextExchangeShader)) {
      close();
      section = [[line stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceCharacterSet] substringFromIndex:TextExchangeShader.length];
      section = [section stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceCharacterSet];
      code = [NSMutableArray array];
    } else if (TextLineIs(line, TextExchangeLook)) {
      break;
    } else if (TextLineIsFence(line)) {
      if (section) {
        close();
        section = nil;
      }
    } else if (section) {
      [code addObject:line];
    } else {
      [look addObject:line];
    }
  }
  close();
  NSString *joined = [look componentsJoinedByString:@"\n"];
  NSRange open = [joined rangeOfString:@"{"], end = [joined rangeOfString:@"}" options:NSBackwardsSearch];
  id json = nil;
  if (open.location != NSNotFound && end.location != NSNotFound && end.location > open.location) {
    NSString *object = [joined substringWithRange:NSMakeRange(open.location, NSMaxRange(end) - open.location)];
    json = [NSJSONSerialization JSONObjectWithData:[object dataUsingEncoding:NSUTF8StringEncoding] options:0 error:NULL];
  }
  if (![json isKindOfClass:NSDictionary.class]) {
    if (problem) *problem = @"The style after // #look is not JSON the Creator can read.";
    return nil;
  }
  NSMutableDictionary *style = [json mutableCopy];
  if ([style[@"layers"] isKindOfClass:NSArray.class]) {
    NSMutableArray *layers = [NSMutableArray array];
    for (id layer in style[@"layers"]) {
      NSString *source = [layer isKindOfClass:NSDictionary.class] ? layer[@"source"] : nil;
      if ([source isKindOfClass:NSString.class] && sections[source]) {
        NSMutableDictionary *filled = [layer mutableCopy];
        filled[@"source"] = sections[source];
        [layers addObject:filled];
      } else {
        [layers addObject:layer];
      }
    }
    style[@"layers"] = layers;
  }
  TextTemplate *pasted = [TextTemplate templateWithManifest:@{
    @"id" : current.identifier,
    @"number" : @(current.number),
    @"name" : current.name,
    @"style" : style
  }];
  if (!pasted && problem) *problem = @"The pasted style could not be made into a template.";
  return pasted;
}
