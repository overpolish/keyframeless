/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#import "CETabBar.h"

#import "CETheme.h"

static const CGFloat CETabPadding = 12, CETabGap = 2;

@implementation CETabBar

- (instancetype)initWithFrame:(NSRect)frame {
  if ((self = [super initWithFrame:frame])) _titles = @[];
  return self;
}

- (BOOL)isFlipped {
  return YES;
}

- (NSDictionary *)attributesSelected:(BOOL)selected {
  return @{
    NSFontAttributeName : [NSFont systemFontOfSize:11 weight:selected ? NSFontWeightSemibold : NSFontWeightRegular],
    NSForegroundColorAttributeName : selected ? CEText() : CEComment()
  };
}

- (NSRect)frameOfTab:(NSUInteger)index {
  CGFloat x = 6;
  for (NSUInteger i = 0; i < self.titles.count; ++i) {
    CGFloat width = ceil([self.titles[i] sizeWithAttributes:[self attributesSelected:YES]].width) + 2 * CETabPadding;
    if (i == index) return NSMakeRect(x, 3, width, NSHeight(self.bounds) - 3);
    x += width + CETabGap;
  }
  return NSZeroRect;
}

- (void)setTitles:(NSArray<NSString *> *)titles {
  _titles = [titles copy];
  if (_selected >= _titles.count) _selected = 0;
  self.needsDisplay = YES;
}

- (void)setSelected:(NSUInteger)selected {
  _selected = selected;
  self.needsDisplay = YES;
}

- (void)drawRect:(NSRect)dirtyRect {
  [CEColour(0x161b22) setFill];
  NSRectFill(self.bounds);
  [CEBorder() setFill];
  NSRectFill(NSMakeRect(0, NSHeight(self.bounds) - 1, NSWidth(self.bounds), 1));
  for (NSUInteger i = 0; i < self.titles.count; ++i) {
    NSRect tab = [self frameOfTab:i];
    BOOL selected = i == self.selected;
    if (selected) {
      [CEBackground() setFill];
      [[NSBezierPath bezierPathWithRoundedRect:NSInsetRect(tab, 0, -4) xRadius:5 yRadius:5] fill];
      [CECaret() setFill];
      NSRectFill(NSMakeRect(NSMinX(tab) + 4, NSMinY(tab), NSWidth(tab) - 8, 2));
    }
    NSDictionary *attributes = [self attributesSelected:selected];
    NSSize size = [self.titles[i] sizeWithAttributes:attributes];
    [self.titles[i] drawAtPoint:NSMakePoint(NSMidX(tab) - size.width / 2, NSMidY(tab) - size.height / 2) withAttributes:attributes];
  }
}

- (void)mouseDown:(NSEvent *)event {
  NSPoint point = [self convertPoint:event.locationInWindow fromView:nil];
  for (NSUInteger i = 0; i < self.titles.count; ++i)
    if (NSPointInRect(point, [self frameOfTab:i])) {
      if (i != self.selected && self.onSelect) self.onSelect(i);
      return;
    }
}

@end
