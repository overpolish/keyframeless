/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#import "CECompletionListView.h"

#import "CETheme.h"

static const CGFloat CERowHeight = 18, CEListWidth = 320;

@implementation CECompletionListView

- (instancetype)initWithFrame:(NSRect)frame {
  if ((self = [super initWithFrame:frame])) {
    self.wantsLayer = YES;
    self.layer.backgroundColor = CEColour(0x161b22).CGColor;
    self.layer.borderColor = CEBorder().CGColor;
    self.layer.borderWidth = 1;
    self.layer.cornerRadius = 4;
    _completions = @[];
  }
  return self;
}

- (BOOL)isFlipped {
  return YES;
}

- (NSSize)fittingSize {
  return NSMakeSize(CEListWidth, CERowHeight * self.completions.count + 4);
}

- (void)setCompletions:(NSArray<CECompletion *> *)completions {
  _completions = [completions copy];
  _selected = 0;
  self.needsDisplay = YES;
}

- (void)setSelected:(NSUInteger)selected {
  _selected = selected;
  self.needsDisplay = YES;
}

- (void)drawRect:(NSRect)dirtyRect {
  NSFont *font = [NSFont monospacedSystemFontOfSize:11 weight:NSFontWeightRegular];
  [self.completions enumerateObjectsUsingBlock:^(CECompletion *completion, NSUInteger i, BOOL *__unused stop) {
    NSRect row = NSMakeRect(2, 2 + i * CERowHeight, NSWidth(self.bounds) - 4, CERowHeight);
    if (i == self.selected) {
      [CESelection() setFill];
      [[NSBezierPath bezierPathWithRoundedRect:row xRadius:3 yRadius:3] fill];
    }
    NSDictionary *name = @{NSFontAttributeName : font, NSForegroundColorAttributeName : CEText()};
    NSDictionary *detail = @{NSFontAttributeName : font, NSForegroundColorAttributeName : CEComment()};
    [completion.name drawAtPoint:NSMakePoint(NSMinX(row) + 6, NSMinY(row) + 2) withAttributes:name];
    CGFloat after = NSMinX(row) + 12 + [completion.name sizeWithAttributes:name].width;
    [completion.detail drawInRect:NSMakeRect(after, NSMinY(row) + 2, NSMaxX(row) - after - 6, CERowHeight - 2)
                   withAttributes:detail];
  }];
}

- (void)mouseDown:(NSEvent *)event {
  NSPoint point = [self convertPoint:event.locationInWindow fromView:nil];
  NSInteger row = (NSInteger)floor((point.y - 2) / CERowHeight);
  if (row < 0 || row >= (NSInteger)self.completions.count) return;
  if (self.onAccept) self.onAccept(self.completions[(NSUInteger)row]);
}

@end
