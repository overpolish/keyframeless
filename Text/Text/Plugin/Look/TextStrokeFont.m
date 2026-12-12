/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#import "TextStrokeFont.h"

// How many segments a curve in a stroke is drawn with.
static const int TextStrokeCurveSteps = 8;

@interface TextStrokeFont () <NSXMLParserDelegate>
@end

@implementation TextStrokeFont {
  NSMutableDictionary<NSString *, NSArray<NSData *> *> *_glyphs;
}

static NSMutableDictionary<NSString *, TextStrokeFont *> *TextStrokeFonts(void) {
  static NSMutableDictionary *fonts;
  static dispatch_once_t once;
  dispatch_once(&once, ^{ fonts = [NSMutableDictionary dictionary]; });
  return fonts;
}

+ (instancetype)strokeFontForFamily:(NSString *)family {
  NSMutableDictionary<NSString *, TextStrokeFont *> *fonts = TextStrokeFonts();
  @synchronized(fonts) {
    return fonts[family];
  }
}

+ (instancetype)strokeFontWithData:(NSData *)data {
  TextStrokeFont *font = [[self alloc] init];
  font->_glyphs = [NSMutableDictionary dictionary];
  font->_unitsPerEm = 1000;
  NSXMLParser *parser = [[NSXMLParser alloc] initWithData:data];
  parser.delegate = font;
  [parser parse];
  return font->_glyphs.count ? font : nil;
}

- (NSArray<NSData *> *)strokesForCharacter:(NSString *)character {
  return _glyphs[character];
}

- (void)parser:(NSXMLParser *)parser
    didStartElement:(NSString *)element
       namespaceURI:(NSString *)namespaceURI
      qualifiedName:(NSString *)qualifiedName
         attributes:(NSDictionary<NSString *, NSString *> *)attributes {
  if ([element isEqualToString:@"font-face"]) {
    if (attributes[@"units-per-em"].doubleValue > 0) _unitsPerEm = attributes[@"units-per-em"].doubleValue;
    _family = [attributes[@"font-family"] copy];
  }
  if ([element isEqualToString:@"glyph"] && attributes[@"unicode"].length && attributes[@"d"].length)
    _glyphs[attributes[@"unicode"]] = TextStrokesFromPath(attributes[@"d"]);
}

// The open lines of an SVG path: each moveto starts a stroke. Lines are taken
// as they are and curves split into short segments; a closepath returns to
// the stroke's start.
static NSArray<NSData *> *TextStrokesFromPath(NSString *path) {
  NSMutableArray<NSData *> *strokes = [NSMutableArray array];
  NSScanner *scanner = [NSScanner scannerWithString:path];
  NSCharacterSet *commands = [NSCharacterSet characterSetWithCharactersInString:@"MmLlHhVvCcQqZz"];
  scanner.charactersToBeSkipped = [NSCharacterSet characterSetWithCharactersInString:@" ,\n\t\r"];
  __block NSMutableData *stroke = nil;
  CGPoint here = CGPointZero, start = CGPointZero;
  unichar command = 'M';
  void (^finish)(void) = ^{
    if (stroke.length >= 2 * sizeof(CGPoint)) [strokes addObject:stroke];
  };
  while (!scanner.isAtEnd) {
    NSString *letter = nil;
    if ([scanner scanCharactersFromSet:commands intoString:&letter]) command = [letter characterAtIndex:letter.length - 1];
    BOOL relative = command >= 'a';
    unichar upper = relative ? command - 32 : command;
    if (upper == 'Z') {
      if (stroke) [stroke appendBytes:&start length:sizeof start];
      here = start;
      continue;
    }
    double values[6] = {0};
    int needed = upper == 'H' || upper == 'V' ? 1 : upper == 'C' ? 6 : upper == 'Q' ? 4 : 2;
    BOOL read = YES;
    for (int i = 0; i < needed && read; ++i) read = [scanner scanDouble:&values[i]];
    if (!read) break;
    CGPoint origin = relative ? here : CGPointZero;
    if (upper == 'M') {
      finish();
      stroke = [NSMutableData data];
      here = start = CGPointMake(origin.x + values[0], origin.y + values[1]);
      [stroke appendBytes:&here length:sizeof here];
      // Further pairs after a moveto are lines.
      command = relative ? 'l' : 'L';
      continue;
    }
    if (!stroke) stroke = [NSMutableData dataWithBytes:&here length:sizeof here];
    if (upper == 'L' || upper == 'H' || upper == 'V') {
      CGPoint to = CGPointMake(origin.x + values[0], origin.y + values[1]);
      if (upper == 'H') to = CGPointMake(origin.x + values[0], here.y);
      if (upper == 'V') to = CGPointMake(here.x, origin.y + values[0]);
      [stroke appendBytes:&to length:sizeof to];
      here = to;
      continue;
    }
    CGPoint c1 = CGPointMake(origin.x + values[0], origin.y + values[1]);
    CGPoint c2 = upper == 'C' ? CGPointMake(origin.x + values[2], origin.y + values[3]) : c1;
    CGPoint to = upper == 'C' ? CGPointMake(origin.x + values[4], origin.y + values[5])
                              : CGPointMake(origin.x + values[2], origin.y + values[3]);
    for (int step = 1; step <= TextStrokeCurveSteps; ++step) {
      double t = (double)step / TextStrokeCurveSteps, u = 1 - t;
      CGPoint point = upper == 'C' ? CGPointMake(u * u * u * here.x + 3 * u * u * t * c1.x + 3 * u * t * t * c2.x + t * t * t * to.x,
                                                 u * u * u * here.y + 3 * u * u * t * c1.y + 3 * u * t * t * c2.y + t * t * t * to.y)
                                   : CGPointMake(u * u * here.x + 2 * u * t * c1.x + t * t * to.x,
                                                 u * u * here.y + 2 * u * t * c1.y + t * t * to.y);
      [stroke appendBytes:&point length:sizeof point];
    }
    here = to;
  }
  finish();
  return strokes;
}

@end

void TextRegisterStrokeFontsInDirectory(NSURL *directory) {
  NSArray<NSURL *> *files = [NSFileManager.defaultManager contentsOfDirectoryAtURL:directory
                                                        includingPropertiesForKeys:nil
                                                                           options:NSDirectoryEnumerationSkipsHiddenFiles
                                                                             error:NULL];
  NSMutableDictionary<NSString *, TextStrokeFont *> *fonts = TextStrokeFonts();
  for (NSURL *file in files) {
    if (![file.pathExtension.lowercaseString isEqualToString:@"svg"]) continue;
    NSData *data = [NSData dataWithContentsOfURL:file];
    TextStrokeFont *font = data ? [TextStrokeFont strokeFontWithData:data] : nil;
    if (!font.family) continue;
    @synchronized(fonts) {
      fonts[font.family] = font;
    }
  }
}
