/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

// The tokenizer, word lists and directive overlay are adapted from Legacy's
// KKGLSLSyntax, KKCodeGrammar and the editor's highlighting category.

#import "CEGrammar.h"

#import "CETheme.h"

static NSRegularExpression *CEPattern(NSString *pattern) {
  return [NSRegularExpression regularExpressionWithPattern:pattern options:NSRegularExpressionAnchorsMatchLines error:NULL];
}

static BOOL CEIsKeyword(NSString *word) {
  static NSSet<NSString *> *keywords;
  static dispatch_once_t once;
  dispatch_once(&once, ^{
    keywords = [NSSet setWithArray:@[
      @"if", @"else", @"for", @"while", @"do", @"return", @"break", @"continue", @"discard", @"const", @"in", @"out",
      @"inout", @"struct", @"true", @"false", @"uniform", @"precision", @"highp", @"mediump", @"lowp", @"switch", @"case",
      @"default", @"layout", @"void", @"float", @"int", @"uint", @"bool", @"vec2", @"vec3", @"vec4", @"ivec2", @"ivec3",
      @"ivec4", @"uvec2", @"uvec3", @"uvec4", @"bvec2", @"bvec3", @"bvec4", @"mat2", @"mat3", @"mat4", @"sampler2D"
    ]];
  });
  return [keywords containsObject:word];
}

NSSet<NSString *> *CEDeclaredUniforms(NSString *source) {
  static NSRegularExpression *pattern;
  static dispatch_once_t once;
  dispatch_once(&once, ^{ pattern = CEPattern(@"\\buniform\\b[^;{}]*?([A-Za-z_]\\w*)\\s*(?:\\[[^\\]]*\\])?\\s*;"); });
  NSMutableSet<NSString *> *names = [NSMutableSet set];
  for (NSTextCheckingResult *match in [pattern matchesInString:source options:0 range:NSMakeRange(0, source.length)])
    [names addObject:[source substringWithRange:[match rangeAtIndex:1]]];
  return names;
}

NSRange CERangeOfLine(NSString *text, NSInteger line) {
  if (line < 1) return NSMakeRange(NSNotFound, 0);
  __block NSInteger number = 0;
  __block NSRange found = NSMakeRange(NSNotFound, 0);
  [text enumerateSubstringsInRange:NSMakeRange(0, text.length)
                           options:NSStringEnumerationByLines | NSStringEnumerationSubstringNotRequired
                        usingBlock:^(NSString *__unused substring, NSRange range, NSRange __unused enclosing, BOOL *stop) {
                          if (++number == line) {
                            found = range;
                            *stop = YES;
                          }
                        }];
  return found;
}

@implementation CEGrammar

- (instancetype)init {
  if ((self = [super init])) _names = [NSSet set];
  return self;
}

- (void)colourJSONInStorage:(NSTextStorage *)storage {
  static NSRegularExpression *tokens;
  static dispatch_once_t once;
  dispatch_once(&once, ^{
    tokens = CEPattern(@"(\"(?:[^\"\\\\]|\\\\.)*\")(\\s*:)?"   // 1 string, 2 a key's colon
                        "|(-?\\d+\\.?\\d*(?:[eE][+-]?\\d+)?)"           // 3 number
                        "|\\b(true|false|null)\\b");                       // 4 literal
  });
  NSString *source = storage.string;
  for (NSTextCheckingResult *match in [tokens matchesInString:source options:0 range:NSMakeRange(0, source.length)]) {
    NSRange range = [match rangeAtIndex:1];
    NSColor *colour = [match rangeAtIndex:2].location != NSNotFound ? CEName() : CEString();
    if (range.location == NSNotFound) {
      range = [match rangeAtIndex:3];
      colour = CENumber();
    }
    if (range.location == NSNotFound) {
      range = [match rangeAtIndex:4];
      colour = CEKeyword();
    }
    [storage addAttribute:NSForegroundColorAttributeName value:colour range:range];
  }
}

- (void)colourStorage:(NSTextStorage *)storage errorLine:(NSInteger)errorLine {
  static NSRegularExpression *tokens;
  static dispatch_once_t once;
  dispatch_once(&once, ^{
    tokens = CEPattern(@"(/\\*[\\s\\S]*?\\*/|//[^\\n]*)"                                // 1 comment
                        "|(#[A-Za-z_]+)"                                                         // 2 preprocessor
                        "|(\\b\\d+\\.?\\d*(?:[eE][+-]?\\d+)?[fFuU]?\\b|\\.\\d+[fF]?)" // 3 number
                        "|([A-Za-z_]\\w*)");                                                   // 4 identifier
  });
  NSString *source = storage.string;
  NSRange whole = NSMakeRange(0, source.length);
  NSSet<NSString *> *declared = CEDeclaredUniforms(source);
  [storage beginEditing];
  [storage removeAttribute:NSBackgroundColorAttributeName range:whole];
  [storage addAttribute:NSForegroundColorAttributeName value:CEText() range:whole];
  NSRange marked = CERangeOfLine(source, errorLine);
  if (marked.location != NSNotFound)
    [storage addAttribute:NSBackgroundColorAttributeName value:[CEError() colorWithAlphaComponent:0.16] range:marked];
  if (self.language == CELanguageJSON) {
    [self colourJSONInStorage:storage];
    [storage endEditing];
    return;
  }
  NSCharacterSet *space = NSCharacterSet.whitespaceCharacterSet;
  for (NSTextCheckingResult *match in [tokens matchesInString:source options:0 range:whole]) {
    NSColor *colour = nil;
    NSRange range = [match rangeAtIndex:1];
    if (range.location != NSNotFound) {
      colour = CEComment();
    } else if ((range = [match rangeAtIndex:2]).location != NSNotFound) {
      colour = CEKeyword();
    } else if ((range = [match rangeAtIndex:3]).location != NSNotFound) {
      colour = CENumber();
    } else if ((range = [match rangeAtIndex:4]).location != NSNotFound) {
      NSString *word = [source substringWithRange:range];
      NSUInteger next = NSMaxRange(range);
      while (next < source.length && [space characterIsMember:[source characterAtIndex:next]]) ++next;
      if (CEIsKeyword(word)) colour = CEKeyword();
      else if ([self.names containsObject:word] || [declared containsObject:word]) colour = CEName();
      else if (next < source.length && [source characterAtIndex:next] == '(') colour = CEFunction();
    }
    if (colour) [storage addAttribute:NSForegroundColorAttributeName value:colour range:range];
  }
  [self colourDirectivesInStorage:storage];
  [storage endEditing];
}

// A directive's `#kind` in green and its attributes over the comment grey.
- (void)colourDirectivesInStorage:(NSTextStorage *)storage {
  static NSRegularExpression *header, *body;
  static dispatch_once_t once;
  dispatch_once(&once, ^{
    header = CEPattern(@"^\\s*//\\s*(#[A-Za-z_]\\w*)(.*)$");
    body = CEPattern(@"([A-Za-z_][\\w-]*)(?==)|(\"[^\"]*\")|(?<![\\w.])(-?\\d+\\.?\\d*)");
  });
  NSString *source = storage.string;
  for (NSTextCheckingResult *match in [header matchesInString:source options:0 range:NSMakeRange(0, source.length)]) {
    NSRange kind = [match rangeAtIndex:1];
    if (self.directiveKinds && ![self.directiveKinds containsObject:[source substringWithRange:kind]]) continue;
    [storage addAttribute:NSForegroundColorAttributeName value:CEDirective() range:kind];
    for (NSTextCheckingResult *part in [body matchesInString:source options:0 range:[match rangeAtIndex:2]]) {
      NSRange range = [part rangeAtIndex:1];
      NSColor *colour = CEName();
      if (range.location == NSNotFound) {
        range = [part rangeAtIndex:2];
        colour = CEString();
      }
      if (range.location == NSNotFound) {
        range = [part rangeAtIndex:3];
        colour = CENumber();
      }
      [storage addAttribute:NSForegroundColorAttributeName value:colour range:range];
    }
  }
}

@end
