/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#import "TextLayout_Private.h"

// Overhang allowance as a share of the type size: room for italics, swashes
// and accents that reach past the typographic box, and for anti-aliasing.
static const CGFloat TextOverhangOfTypeSize = 0.25;
// How far past cap height or the baseline glyphs must reach, as a share of the
// type size, before a line's box takes them in: more than round letters
// overshoot, less than any descender or accent.
static const CGFloat TextLetterSlackOfTypeSize = 0.05;

@implementation TextWord
- (instancetype)initWithRange:(NSRange)range bounds:(CGRect)bounds {
  if ((self = [super init])) {
    _range = range;
    _bounds = bounds;
  }
  return self;
}
@end

// How far the letters reach from the baseline: up to cap height and down to the
// baseline, out to the glyphs only where they pass those by more than `slack`,
// as descenders and accents do, so capitals sit centred in what a line spans
// whatever room the font leaves above and below them.
static void TextLetterBand(CTLineRef line, CGFloat capHeight, CGFloat slack, CGFloat *bottom, CGFloat *top) {
  CGRect ink = CTLineGetBoundsWithOptions(line, kCTLineBoundsUseGlyphPathBounds);
  *bottom = 0;
  *top = capHeight;
  if (CGRectIsNull(ink) || CGRectIsEmpty(ink)) return;
  if (CGRectGetMinY(ink) < -slack) *bottom = CGRectGetMinY(ink);
  if (CGRectGetMaxY(ink) > capHeight + slack) *top = CGRectGetMaxY(ink);
}

@implementation TextLine {
  CTLineRef _line;
  CGFloat _capHeight, _slack;
}
- (instancetype)initWithLine:(CTLineRef)line
                    baseline:(CGPoint)baseline
                        text:(NSString *)text
                   capHeight:(CGFloat)capHeight
                       slack:(CGFloat)slack {
  if (!(self = [super init])) return nil;
  _line = (CTLineRef)CFRetain(line);
  _capHeight = capHeight;
  _slack = slack;
  CFRange range = CTLineGetStringRange(line);
  _range = NSMakeRange((NSUInteger)range.location, (NSUInteger)range.length);
  // A caret after a line's break or wrapping space would stand at the start
  // of the next line, so it stops before them. The last line keeps a
  // trailing space, which ends nothing.
  _insertionEnd = NSMaxRange(_range);
  if (_range.length) {
    unichar last = [text characterAtIndex:_insertionEnd - 1];
    BOOL wraps = _insertionEnd < text.length && [NSCharacterSet.whitespaceCharacterSet characterIsMember:last];
    if ([NSCharacterSet.newlineCharacterSet characterIsMember:last] || wraps) _insertionEnd--;
  }
  _baseline = baseline;
  CGFloat ascent = 0, descent = 0;
  double width = CTLineGetTypographicBounds(line, &ascent, &descent, NULL) - CTLineGetTrailingWhitespaceWidth(line);
  _typographicBounds = CGRectMake(baseline.x, baseline.y - descent, fmax(width, 0), ascent + descent);
  CGFloat bottom = 0, top = 0;
  TextLetterBand(line, capHeight, slack, &bottom, &top);
  _bounds = CGRectMake(baseline.x, baseline.y + bottom, fmax(width, 0), top - bottom);
  NSMutableArray<NSValue *> *found = [NSMutableArray array];
  [text enumerateSubstringsInRange:_range
                           options:NSStringEnumerationByWords | NSStringEnumerationSubstringNotRequired
                        usingBlock:^(NSString *__unused word, NSRange wordRange, NSRange __unused enclosing,
                                     BOOL *__unused stop) {
                          [found addObject:[NSValue valueWithRange:wordRange]];
                        }];
  // Foundation's words leave out the punctuation beside them, which then
  // moves, shows and takes marks with its word: a word takes what follows it
  // up to a space or the next word, and what comes before it back to a space.
  NSCharacterSet *blank = NSCharacterSet.whitespaceAndNewlineCharacterSet;
  NSMutableArray<TextWord *> *words = [NSMutableArray array];
  NSUInteger claimed = _range.location;
  for (NSUInteger i = 0; i < found.count; ++i) {
    NSRange word = found[i].rangeValue;
    NSUInteger first = word.location, end = NSMaxRange(word);
    NSUInteger limit = i + 1 < found.count ? found[i + 1].rangeValue.location : NSMaxRange(_range);
    while (first > claimed && ![blank characterIsMember:[text characterAtIndex:first - 1]]) first--;
    while (end < limit && ![blank characterIsMember:[text characterAtIndex:end]]) end++;
    claimed = end;
    CGFloat start = CTLineGetOffsetForStringIndex(line, (CFIndex)first, NULL);
    CGFloat stop = CTLineGetOffsetForStringIndex(line, (CFIndex)end, NULL);
    CGRect bounds = CGRectMake(baseline.x + fmin(start, stop), _bounds.origin.y, fabs(stop - start), _bounds.size.height);
    [words addObject:[[TextWord alloc] initWithRange:NSMakeRange(first, end - first) bounds:bounds]];
  }
  _words = [words copy];
  return self;
}
- (TextLine *)lineAtBaseline:(CGPoint)baseline text:(NSString *)text {
  return [[TextLine alloc] initWithLine:_line baseline:baseline text:text capHeight:_capHeight slack:_slack];
}
- (void)dealloc {
  CFRelease(_line);
}
- (CTLineRef)line {
  return _line;
}
- (void)drawInContext:(CGContextRef)context {
  CGContextSetTextPosition(context, self.baseline.x, self.baseline.y);
  CTLineDraw(_line, context);
}
- (CGFloat)offsetForIndex:(NSUInteger)index {
  return self.baseline.x + CTLineGetOffsetForStringIndex(_line, (CFIndex)index, NULL);
}
- (NSUInteger)indexAtX:(CGFloat)x {
  CFIndex index = CTLineGetStringIndexForPosition(_line, CGPointMake(x - self.baseline.x, 0));
  if (index == kCFNotFound) return self.range.location;
  return MIN(MAX((NSUInteger)index, self.range.location), self.insertionEnd);
}
@end

// The text as Core Text sets it: the font, tracking, alignment and spacing
// from the style and placement. Glyphs are white; the render only uses their
// coverage.
@implementation TextAccentSpans
- (instancetype)initWithRanges:(NSArray<NSValue *> *)ranges fontName:(NSString *)fontName scale:(CGFloat)scale {
  if ((self = [super init])) {
    _ranges = [ranges copy];
    _fontName = [fontName copy];
    _scale = scale;
  }
  return self;
}
@end

static NSAttributedString *TextStyledString(NSString *text, TextStyle *style, TextAlignment alignment,
                                            TextAccentSpans *accents) {
  CTFontRef font = [style createFont];
  CTTextAlignment flush =
      alignment == TextAlignmentLeft ? kCTTextAlignmentLeft
                                     : alignment == TextAlignmentRight ? kCTTextAlignmentRight : kCTTextAlignmentCenter;
  CGFloat spacing = style.lineSpacing;
  CTParagraphStyleSetting settings[] = {
      {kCTParagraphStyleSpecifierAlignment, sizeof(flush), &flush},
      {kCTParagraphStyleSpecifierLineSpacingAdjustment, sizeof(spacing), &spacing},
  };
  CTParagraphStyleRef paragraph = CTParagraphStyleCreate(settings, 2);
  CGColorRef white = CGColorCreateSRGB(1, 1, 1, 1);
  NSMutableAttributedString *string = [[NSMutableAttributedString alloc]
      initWithString:text
          attributes:@{
            (__bridge NSString *)kCTFontAttributeName : (__bridge id)font,
            (__bridge NSString *)kCTForegroundColorAttributeName : (__bridge id)white,
            (__bridge NSString *)kCTParagraphStyleAttributeName : (__bridge id)paragraph,
            // Tracking is a share of the type size, so it scales with Size.
            (__bridge NSString *)kCTTrackingAttributeName : @(style.size * style.tracking / 100),
          }];
  // Accented words take their own face, falling back to the main one at the
  // accent's size when the face is not installed.
  if (accents.ranges.count) {
    CGFloat size = style.size * accents.scale;
    CTFontRef accent = TextFontNamed(accents.fontName, size) ?: CTFontCreateCopyWithAttributes(font, size, NULL, NULL);
    for (NSValue *range in accents.ranges) {
      NSRange clipped = NSIntersectionRange(range.rangeValue, NSMakeRange(0, text.length));
      if (clipped.length) [string addAttribute:(__bridge NSString *)kCTFontAttributeName value:(__bridge id)accent range:clipped];
    }
    CFRelease(accent);
  }
  CFRelease(font);
  CFRelease(paragraph);
  CGColorRelease(white);
  return string;
}

@implementation TextLayout

+ (instancetype)layoutWithText:(NSString *)text
                         style:(TextStyle *)style
                         frame:(CGSize)frame
                     placement:(TextPlacement)placement {
  return [self layoutWithText:text style:style frame:frame placement:placement accents:nil step:0];
}

+ (instancetype)layoutWithText:(NSString *)text
                         style:(TextStyle *)style
                         frame:(CGSize)frame
                     placement:(TextPlacement)placement
                       accents:(TextAccentSpans *)accents
                          step:(CGFloat)step {
  if (!text.length || frame.width <= 0 || frame.height <= 0 || !(style.size > 0)) return nil;
  return [[self alloc] initWithText:text style:style frame:frame placement:placement accents:accents step:step];
}

- (BOOL)isAccentedAtIndex:(NSUInteger)index {
  for (NSValue *range in _accents.ranges)
    if (NSLocationInRange(index, range.rangeValue)) return YES;
  return NO;
}

- (instancetype)initWithText:(NSString *)text
                       style:(TextStyle *)style
                       frame:(CGSize)frame
                   placement:(TextPlacement)placement
                     accents:(TextAccentSpans *)accents
                        step:(CGFloat)step {
  if (!(self = [super init])) return nil;
  _text = [text copy];
  _accents = accents;
  _alignment = placement.alignment;
  _breakWidth = style.size * 0.25;
  NSAttributedString *string = TextStyledString(text, style, placement.alignment, accents);
  CTFramesetterRef framesetter = CTFramesetterCreateWithAttributedString((__bridge CFAttributedStringRef)string);
  // Lines wrap at the box's width when it has one, and otherwise at the
  // frame's, with the box as wide as the longest line.
  BOOL fixed = placement.width > 0;
  CGSize size = CTFramesetterSuggestFrameSizeWithConstraints(
      framesetter, CFRangeMake(0, 0), NULL, CGSizeMake(fixed ? placement.width : frame.width, CGFLOAT_MAX), NULL);
  size = CGSizeMake(fixed ? placement.width : ceil(size.width), ceil(size.height));
  CGPoint anchor = CGPointMake(placement.position.x * frame.width, placement.position.y * frame.height);
  CGPoint unit = TextAnchorUnit(placement);
  _box = CGRectMake(anchor.x - unit.x * size.width, anchor.y - unit.y * size.height, size.width, size.height);
  CGFloat overhang = style.size * TextOverhangOfTypeSize + fabs(style.size * style.tracking / 100);
  _drawBounds = CGRectInset(_box, -overhang, -overhang);

  CGPathRef path = CGPathCreateWithRect(_box, NULL);
  CTFrameRef laid = CTFramesetterCreateFrame(framesetter, CFRangeMake(0, 0), path, NULL);
  NSArray *lines = (__bridge NSArray *)CTFrameGetLines(laid);
  CGPoint origins[MAX(lines.count, (NSUInteger)1)];
  CTFrameGetLineOrigins(laid, CFRangeMake(0, 0), origins);
  NSMutableArray<TextLine *> *laidLines = [NSMutableArray arrayWithCapacity:lines.count];
  CTFontRef font = [style createFont];
  CGFloat capHeight = CTFontGetCapHeight(font), slack = style.size * TextLetterSlackOfTypeSize;
  CFRelease(font);
  // Line origins are relative to the path's bounds, which is the box.
  for (NSUInteger i = 0; i < lines.count; ++i) {
    CGPoint baseline = CGPointMake(_box.origin.x + origins[i].x, _box.origin.y + origins[i].y);
    [laidLines addObject:[[TextLine alloc] initWithLine:(__bridge CTLineRef)lines[i]
                                               baseline:baseline
                                                   text:text
                                              capHeight:capHeight
                                                  slack:slack]];
  }
  [self stepLines:laidLines by:step * style.size placement:placement text:text];
  [self fitLines:laidLines toLettersAbout:anchor placement:placement text:text overhang:overhang];
  _lines = [laidLines copy];
  // Line Spacing adds to the font's own line height, so one line's advance is
  // that pair when there is no second baseline to measure from.
  _lineAdvance = laidLines.count > 1 ? laidLines[0].baseline.y - laidLines[1].baseline.y
                                     : laidLines.firstObject.typographicBounds.size.height + style.lineSpacing;
  CFRelease(laid);
  CGPathRelease(path);
  CFRelease(framesetter);
  return self;
}

// A staircase: each line starts `step` further along than the one before.
// The steps share out about the anchor, so the box grows by all of them and
// Position keeps holding the side and edge it names.
- (void)stepLines:(NSMutableArray<TextLine *> *)lines by:(CGFloat)step placement:(TextPlacement)placement text:(NSString *)text {
  if (step <= 0 || lines.count < 2) return;
  CGFloat total = step * (lines.count - 1), unit = TextAnchorUnit(placement).x;
  for (NSUInteger i = 0; i < lines.count; ++i) {
    CGPoint baseline = lines[i].baseline;
    baseline.x += step * i - total * unit;
    lines[i] = [lines[i] lineAtBaseline:baseline text:text];
  }
  _box = CGRectMake(_box.origin.x - total * unit, _box.origin.y, _box.size.width + total, _box.size.height);
  _drawBounds = CGRectMake(_drawBounds.origin.x - total * unit, _drawBounds.origin.y, _drawBounds.size.width + total,
                           _drawBounds.size.height);
}

// The box spans what the letters reach rather than the font's line height,
// whose room above and below differs from font to font, and the lines move
// with it so Position holds the letters' edge or middle. Drawing still allows
// for the whole line height.
- (void)fitLines:(NSMutableArray<TextLine *> *)lines
    toLettersAbout:(CGPoint)anchor
         placement:(TextPlacement)placement
              text:(NSString *)text
          overhang:(CGFloat)overhang {
  if (!lines.count) return;
  CGFloat bottom = CGFLOAT_MAX, top = -CGFLOAT_MAX;
  for (TextLine *line in lines) {
    bottom = fmin(bottom, CGRectGetMinY(line.bounds));
    top = fmax(top, CGRectGetMaxY(line.bounds));
  }
  CGFloat height = top - bottom, placed = anchor.y - TextAnchorUnit(placement).y * height, shift = placed - bottom;
  for (NSUInteger i = 0; i < lines.count; ++i)
    lines[i] = [lines[i] lineAtBaseline:CGPointMake(lines[i].baseline.x, lines[i].baseline.y + shift) text:text];
  CGRect typographic = CGRectOffset(_box, 0, shift);
  _box = CGRectMake(_box.origin.x, placed, _box.size.width, height);
  _drawBounds = CGRectInset(CGRectUnion(typographic, _box), -overhang, -overhang);
}

- (void)drawInContext:(CGContextRef)context {
  CGContextSetTextMatrix(context, CGAffineTransformIdentity);
  for (TextLine *line in self.lines) [line drawInContext:context];
}

@end
