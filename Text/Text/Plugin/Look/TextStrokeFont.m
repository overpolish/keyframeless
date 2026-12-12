/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#import "TextStrokeFont.h"

// How many segments a curve in a stroke is drawn with.
static const int TextStrokeCurveSteps = 8;
// Single-line fonts store their curves as a few straight segments, which
// show as corners once drawn wide. Strokes are drawn through their points as
// smooth curves, sampled every few font units, keeping as corners only the
// points where the pen turns back by more than this angle, such as the top of
// an n. scripts/fonts/build-stroke-font.py smooths the same way.
static const double TextStrokeCornerDegrees = 90;
static const double TextStrokeSampleUnits = 6;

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

static CGPoint TextPointBetween(CGPoint a, CGPoint b, double t) {
  return CGPointMake(a.x + (b.x - a.x) * t, a.y + (b.y - a.y) * t);
}

// The point at t of the centripetal Catmull-Rom curve from p1 to p2, which
// neither overshoots nor loops where the points are unevenly spaced.
static CGPoint TextCatmullRom(CGPoint p0, CGPoint p1, CGPoint p2, CGPoint p3, double t) {
  double t0 = 0, t1 = t0 + sqrt(hypot(p1.x - p0.x, p1.y - p0.y)), t2 = t1 + sqrt(hypot(p2.x - p1.x, p2.y - p1.y));
  double t3 = t2 + sqrt(hypot(p3.x - p2.x, p3.y - p2.y));
  if (t1 - t0 < 1e-9 || t2 - t1 < 1e-9 || t3 - t2 < 1e-9) return TextPointBetween(p1, p2, t);
  double s = t1 + (t2 - t1) * t;
  CGPoint a1 = TextPointBetween(p0, p1, (s - t0) / (t1 - t0)), a2 = TextPointBetween(p1, p2, (s - t1) / (t2 - t1));
  CGPoint a3 = TextPointBetween(p2, p3, (s - t2) / (t3 - t2));
  CGPoint b1 = TextPointBetween(a1, a2, (s - t0) / (t2 - t0)), b2 = TextPointBetween(a2, a3, (s - t1) / (t3 - t1));
  return TextPointBetween(b1, b2, (s - t1) / (t2 - t1));
}

static BOOL TextStrokeTurnsBack(CGPoint a, CGPoint b, CGPoint c) {
  CGPoint u = CGPointMake(b.x - a.x, b.y - a.y), w = CGPointMake(c.x - b.x, c.y - b.y);
  return u.x * w.x + u.y * w.y < cos(TextStrokeCornerDegrees * M_PI / 180) * hypot(u.x, u.y) * hypot(w.x, w.y);
}

// The stroke drawn as smooth curves between its corners.
static NSData *TextStrokeSmoothed(NSData *stroke) {
  NSMutableData *unique = [NSMutableData data];
  const CGPoint *given = stroke.bytes;
  for (NSUInteger i = 0, count = stroke.length / sizeof(CGPoint); i < count; ++i) {
    const CGPoint *last = unique.length ? (const CGPoint *)unique.bytes + unique.length / sizeof(CGPoint) - 1 : NULL;
    if (!last || hypot(given[i].x - last->x, given[i].y - last->y) > 1e-6) [unique appendBytes:&given[i] length:sizeof(CGPoint)];
  }
  NSUInteger count = unique.length / sizeof(CGPoint);
  if (count < 3) return unique;
  const CGPoint *p = unique.bytes;
  NSMutableData *smooth = [NSMutableData dataWithBytes:p length:sizeof(CGPoint)];
  for (NSUInteger from = 0; from + 1 < count;) {
    NSUInteger to = from + 1;
    while (to + 1 < count && !TextStrokeTurnsBack(p[to - 1], p[to], p[to + 1])) ++to;
    // Each piece runs corner to corner, its ends continued straight on.
    for (NSUInteger i = from; i < to; ++i) {
      CGPoint before = i > from ? p[i - 1] : TextPointBetween(p[i + 1], p[i], 2);
      CGPoint after = i + 1 < to ? p[i + 2] : TextPointBetween(p[i], p[i + 1], 2);
      int steps = (int)MIN(32.0, MAX(1.0, ceil(hypot(p[i + 1].x - p[i].x, p[i + 1].y - p[i].y) / TextStrokeSampleUnits)));
      for (int step = 1; step <= steps; ++step) {
        CGPoint point = TextCatmullRom(before, p[i], p[i + 1], after, (double)step / steps);
        [smooth appendBytes:&point length:sizeof point];
      }
    }
    from = to;
  }
  return smooth;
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
    NSData *smooth = TextStrokeSmoothed(stroke);
    if (smooth.length >= 2 * sizeof(CGPoint)) [strokes addObject:smooth];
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
