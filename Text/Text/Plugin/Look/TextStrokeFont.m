/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#import "TextStrokeFont.h"

// How many segments a curve in a stroke is drawn with.
static const int TextStrokeCurveSteps = 8;
// Single-line fonts store their curves as a few straight segments, which
// show as corners once drawn wide. Strokes are drawn as B-splines over their
// points, smooth curves sampled every few font units that keep as corners only
// the points where the pen turns back by more than this angle, such as the top
// of an n. scripts/fonts/build-stroke-font.py smooths the same way.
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

+ (NSArray<NSString *> *)families {
  NSMutableDictionary<NSString *, TextStrokeFont *> *fonts = TextStrokeFonts();
  @synchronized(fonts) {
    return [fonts.allKeys sortedArrayUsingSelector:@selector(localizedStandardCompare:)];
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

// The point at t of the uniform cubic B-spline span over q0 to q3, whose
// curvature runs on unbroken from span to span.
static CGPoint TextBSpline(CGPoint q0, CGPoint q1, CGPoint q2, CGPoint q3, double t) {
  double u = 1 - t, w0 = u * u * u, w1 = 3 * t * t * t - 6 * t * t + 4, w2 = -3 * t * t * t + 3 * t * t + 3 * t + 1, w3 = t * t * t;
  return CGPointMake((w0 * q0.x + w1 * q1.x + w2 * q2.x + w3 * q3.x) / 6, (w0 * q0.y + w1 * q1.y + w2 * q2.y + w3 * q3.y) / 6);
}

static BOOL TextStrokeTurnsBack(CGPoint a, CGPoint b, CGPoint c) {
  CGPoint u = CGPointMake(b.x - a.x, b.y - a.y), w = CGPointMake(c.x - b.x, c.y - b.y);
  return u.x * w.x + u.y * w.y < cos(TextStrokeCornerDegrees * M_PI / 180) * hypot(u.x, u.y) * hypot(w.x, w.y);
}

NSData *TextStrokeSmoothed(NSData *stroke) {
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
    // Each piece is a B-spline from corner to corner, its end points
    // repeated so it starts and ends on them.
    NSUInteger pieceCount = to - from + 1;
    CGPoint (^control)(NSInteger) = ^CGPoint(NSInteger i) {
      return p[from + (NSUInteger)MIN(MAX(i - 2, (NSInteger)0), (NSInteger)pieceCount - 1)];
    };
    for (NSInteger span = 0; span + 3 < (NSInteger)pieceCount + 4; ++span) {
      CGPoint q0 = control(span), q1 = control(span + 1), q2 = control(span + 2), q3 = control(span + 3);
      // The end spans repeat their end point, so each span is sampled by its
      // longest step between control points.
      double reach = MAX(hypot(q1.x - q0.x, q1.y - q0.y), MAX(hypot(q2.x - q1.x, q2.y - q1.y), hypot(q3.x - q2.x, q3.y - q2.y)));
      int steps = (int)MIN(32.0, MAX(1.0, ceil(reach / TextStrokeSampleUnits)));
      for (int step = 1; step <= steps; ++step) {
        CGPoint point = TextBSpline(q0, q1, q2, q3, (double)step / steps);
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
  NSCharacterSet *commands = [NSCharacterSet characterSetWithCharactersInString:@"MmLlHhVvCcSsQqZz"];
  scanner.charactersToBeSkipped = [NSCharacterSet characterSetWithCharactersInString:@" ,\n\t\r"];
  __block NSMutableData *stroke = nil;
  CGPoint here = CGPointZero, start = CGPointZero, lastControl = CGPointZero;
  BOOL afterCubic = NO;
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
      afterCubic = NO;
      continue;
    }
    double values[6] = {0};
    int needed = upper == 'H' || upper == 'V' ? 1 : upper == 'C' ? 6 : upper == 'Q' || upper == 'S' ? 4 : 2;
    BOOL read = YES;
    for (int i = 0; i < needed && read; ++i) read = [scanner scanDouble:&values[i]];
    if (!read) break;
    CGPoint origin = relative ? here : CGPointZero;
    if (upper == 'M') {
      finish();
      stroke = [NSMutableData data];
      here = start = CGPointMake(origin.x + values[0], origin.y + values[1]);
      [stroke appendBytes:&here length:sizeof here];
      afterCubic = NO;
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
      afterCubic = NO;
      continue;
    }
    // A smooth cubic's first control point mirrors the last one's second.
    BOOL cubic = upper == 'C' || upper == 'S';
    CGPoint mirrored = afterCubic ? CGPointMake(2 * here.x - lastControl.x, 2 * here.y - lastControl.y) : here;
    CGPoint c1 = upper == 'S' ? mirrored : CGPointMake(origin.x + values[0], origin.y + values[1]);
    CGPoint c2 = upper == 'C' ? CGPointMake(origin.x + values[2], origin.y + values[3])
                 : upper == 'S' ? CGPointMake(origin.x + values[0], origin.y + values[1]) : c1;
    CGPoint to = upper == 'C' ? CGPointMake(origin.x + values[4], origin.y + values[5])
                              : CGPointMake(origin.x + values[2], origin.y + values[3]);
    for (int step = 1; step <= TextStrokeCurveSteps; ++step) {
      double t = (double)step / TextStrokeCurveSteps, u = 1 - t;
      CGPoint point = cubic ? CGPointMake(u * u * u * here.x + 3 * u * u * t * c1.x + 3 * u * t * t * c2.x + t * t * t * to.x,
                                          u * u * u * here.y + 3 * u * u * t * c1.y + 3 * u * t * t * c2.y + t * t * t * to.y)
                            : CGPointMake(u * u * here.x + 2 * u * t * c1.x + t * t * to.x,
                                          u * u * here.y + 2 * u * t * c1.y + t * t * to.y);
      [stroke appendBytes:&point length:sizeof point];
    }
    lastControl = c2;
    afterCubic = cubic;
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
