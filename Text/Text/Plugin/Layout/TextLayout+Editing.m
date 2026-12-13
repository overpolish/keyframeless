/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#import "TextLayout_Private.h"

@implementation TextLayout (Editing)

- (BOOL)endsInLineBreak {
  return self.text.length &&
         [NSCharacterSet.newlineCharacterSet characterIsMember:[self.text characterAtIndex:self.text.length - 1]];
}

// Lines a caret can stand on, counting the empty one after a final break.
- (NSUInteger)caretLineCount {
  return self.lines.count + ([self endsInLineBreak] ? 1 : 0);
}

// The line holding the caret before `index`: a line's end that is the next
// line's start belongs to the next line.
- (NSUInteger)lineIndexForIndex:(NSUInteger)index {
  for (NSUInteger i = 0; i < self.lines.count; ++i)
    if (index < NSMaxRange(self.lines[i].range)) return i;
  return [self caretLineCount] - 1;
}

// The empty line after a final break: one advance below the last, with the
// caret where the alignment starts a line.
- (CGRect)emptyLastLine {
  CGRect last = self.lines.lastObject.typographicBounds;
  CGFloat x = self.alignment == TextAlignmentLeft    ? CGRectGetMinX(self.box)
              : self.alignment == TextAlignmentRight ? CGRectGetMaxX(self.box)
                                                     : CGRectGetMidX(self.box);
  return CGRectMake(x, last.origin.y - self.lineAdvance, 0, last.size.height);
}

- (CGRect)caretRectForIndex:(NSUInteger)index {
  index = MIN(index, self.text.length);
  NSUInteger line = [self lineIndexForIndex:index];
  if (line == self.lines.count) return [self emptyLastLine];
  TextLine *laid = self.lines[line];
  CGRect band = laid.typographicBounds;
  return CGRectMake([laid offsetForIndex:index], band.origin.y, 0, band.size.height);
}

static CGFloat DistanceToBand(CGFloat y, CGRect band) {
  return y > CGRectGetMaxY(band) ? y - CGRectGetMaxY(band) : y < CGRectGetMinY(band) ? CGRectGetMinY(band) - y : 0;
}

- (NSUInteger)indexAtPoint:(CGPoint)point {
  NSUInteger nearest = 0;
  CGFloat best = CGFLOAT_MAX;
  for (NSUInteger i = 0; i < self.lines.count; ++i) {
    CGFloat distance = DistanceToBand(point.y, self.lines[i].typographicBounds);
    if (distance < best) {
      best = distance;
      nearest = i;
    }
  }
  if ([self endsInLineBreak] && DistanceToBand(point.y, [self emptyLastLine]) < best) return self.text.length;
  return [self.lines[nearest] indexAtX:point.x];
}

- (NSArray<NSValue *> *)selectionRectsForRange:(NSRange)range {
  NSMutableArray<NSValue *> *rects = [NSMutableArray array];
  for (TextLine *line in self.lines) {
    NSUInteger start = MAX(range.location, line.range.location);
    NSUInteger end = MIN(NSMaxRange(range), NSMaxRange(line.range));
    if (start >= end) continue;
    CGFloat from = [line offsetForIndex:start], to = [line offsetForIndex:MIN(end, line.insertionEnd)];
    if (end > line.insertionEnd) to = MAX(from, to) + self.breakWidth;
    CGRect bounds = line.typographicBounds;
    [rects addObject:@(CGRectMake(MIN(from, to), bounds.origin.y, fabs(to - from), bounds.size.height))];
  }
  return rects;
}

- (NSUInteger)indexFromIndex:(NSUInteger)index movingLines:(NSInteger)lines {
  CGFloat x = CGRectGetMinX([self caretRectForIndex:index]);
  NSInteger target = (NSInteger)[self lineIndexForIndex:MIN(index, self.text.length)] + lines;
  if (target < 0) return 0;
  if ((NSUInteger)target >= self.lines.count) return self.text.length;
  return [self.lines[(NSUInteger)target] indexAtX:x];
}

+ (CGRect)caretRectForEmptyTextWithStyle:(TextStyle *)style frame:(CGSize)frame placement:(TextPlacement)placement {
  CGFloat height = 0;
  if (style.size > 0) {
    CTFontRef font = [style createFont];
    height = CTFontGetAscent(font) + CTFontGetDescent(font);
    CFRelease(font);
  }
  CGPoint anchor = CGPointMake(placement.position.x * frame.width, placement.position.y * frame.height);
  return CGRectMake(anchor.x, anchor.y - TextAnchorUnit(placement).y * height, 0, height);
}

@end
