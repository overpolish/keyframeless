/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#import "ICTabBar.h"

#import <QuartzCore/QuartzCore.h>

#import "InspectorTokens.h"

NSString *const ICTabBarFallbackSymbol = @"slider.horizontal.3";

static const CGFloat ICTabBarFillRadius = 8;
static const NSTimeInterval ICTabBarSlide = 0.22;

// The selected tab's fill, drawn as a path so its corners can differ.
@interface ICTabBarFill : NSView
@end

@implementation ICTabBarFill
- (CALayer *)makeBackingLayer {
  return [CAShapeLayer layer];
}
@end

// A rectangle with its top corners rounded by `top` and its bottom-left and
// bottom-right by `left` and `right`, for a bar that is not flipped.
static CGPathRef ICTabBarFillPath(NSRect rect, CGFloat top, CGFloat left, CGFloat right) {
  CGMutablePathRef path = CGPathCreateMutable();
  CGFloat minX = NSMinX(rect), maxX = NSMaxX(rect), minY = NSMinY(rect), maxY = NSMaxY(rect);
  CGPathMoveToPoint(path, NULL, minX + left, minY);
  CGPathAddLineToPoint(path, NULL, maxX - right, minY);
  CGPathAddArcToPoint(path, NULL, maxX, minY, maxX, minY + right, right);
  CGPathAddLineToPoint(path, NULL, maxX, maxY - top);
  CGPathAddArcToPoint(path, NULL, maxX, maxY, maxX - top, maxY, top);
  CGPathAddLineToPoint(path, NULL, minX + top, maxY);
  CGPathAddArcToPoint(path, NULL, minX, maxY, minX, maxY - top, top);
  CGPathAddLineToPoint(path, NULL, minX, minY + left);
  CGPathAddArcToPoint(path, NULL, minX, minY, minX + left, minY, left);
  CGPathCloseSubpath(path);
  return path;
}

@implementation ICTabBar {
  NSMutableArray<NSButton *> *_tabs;
  ICTabBarFill *_fill;
  // Set while a picked tab's fill slides over, cleared once laid out.
  BOOL _sliding;
}

- (instancetype)initWithFrame:(NSRect)frame {
  if (!(self = [super initWithFrame:frame])) return nil;
  _tabs = [NSMutableArray array];
  _fill = [[ICTabBarFill alloc] initWithFrame:NSZeroRect];
  _fill.wantsLayer = YES;
  [self addSubview:_fill];
  return self;
}

- (NSArray<NSButton *> *)tabs {
  return [_tabs copy];
}

- (void)setTitles:(NSArray<NSString *> *)titles symbols:(NSArray<NSString *> *)symbols {
  for (NSButton *tab in _tabs) [tab removeFromSuperview];
  [_tabs removeAllObjects];
  NSImageSymbolConfiguration *size = [NSImageSymbolConfiguration configurationWithPointSize:15 weight:NSFontWeightRegular];
  [titles enumerateObjectsUsingBlock:^(NSString *title, NSUInteger i, BOOL *__unused stop) {
    NSString *symbol = i < symbols.count ? symbols[i] : ICTabBarFallbackSymbol;
    NSImage *image = [NSImage imageWithSystemSymbolName:symbol accessibilityDescription:title]
                         ?: [NSImage imageWithSystemSymbolName:ICTabBarFallbackSymbol accessibilityDescription:title];
    NSButton *tab = [NSButton buttonWithTitle:title image:[image imageWithSymbolConfiguration:size] ?: [NSImage new] target:self action:@selector(picked:)];
    tab.bordered = NO;
    tab.imagePosition = NSImageAbove;
    tab.font = ICInspectorTokens.captionFont;
    tab.tag = (NSInteger)i;
    [self addSubview:tab];
    [_tabs addObject:tab];
  }];
  _selectedIndex = 0;
  [self showSelection];
  self.needsLayout = YES;
}

- (void)setSelectedIndex:(NSUInteger)selectedIndex {
  _selectedIndex = selectedIndex < _tabs.count ? selectedIndex : 0;
  [self showSelection];
}

// The selected tab shows on the accent's fill, as a selected segment does,
// in white; the rest in the label colour.
- (void)showSelection {
  _fill.hidden = !_tabs.count;
  ((CAShapeLayer *)_fill.layer).fillColor = ICInspectorTokens.accentMatchingHost.CGColor;
  [_tabs enumerateObjectsUsingBlock:^(NSButton *tab, NSUInteger i, BOOL *__unused stop) {
    NSColor *tint = i == self->_selectedIndex ? NSColor.whiteColor : ICInspectorTokens.labelColor;
    tab.contentTintColor = tint;
    tab.attributedTitle = [[NSAttributedString alloc] initWithString:tab.title
                                                          attributes:@{NSFontAttributeName : ICInspectorTokens.captionFont,
                                                                       NSForegroundColorAttributeName : tint}];
  }];
  self.needsLayout = YES;
}

- (void)picked:(NSButton *)tab {
  NSUInteger index = (NSUInteger)tab.tag;
  if (index == _selectedIndex) return;
  _sliding = YES;
  self.selectedIndex = index;
  [self layoutSubtreeIfNeeded];
  if (self.onSelect) self.onSelect(index);
}

// Each tab's symbol and title keep their own height, centred in the bar, so
// the space above them matches the space below. The selected tab's fill takes
// its whole share of the bar, running into the panel's corners at the ends.
- (void)layout {
  [super layout];
  NSRect bounds = self.bounds;
  CGFloat width = _tabs.count ? NSWidth(bounds) / _tabs.count : 0;
  [_tabs enumerateObjectsUsingBlock:^(NSButton *tab, NSUInteger i, BOOL *__unused stop) {
    CGFloat height = MIN(tab.fittingSize.height, NSHeight(bounds));
    tab.frame = NSMakeRect(i * width, round((NSHeight(bounds) - height) / 2), width, height);
  }];
  _fill.frame = bounds;
  [self shapeFill:NSMakeRect(_selectedIndex * width, 0, width, NSHeight(bounds))];
}

- (void)shapeFill:(NSRect)rect {
  CAShapeLayer *shape = (CAShapeLayer *)_fill.layer;
  BOOL first = _selectedIndex == 0, last = _selectedIndex + 1 >= _tabs.count;
  CGPathRef path = ICTabBarFillPath(rect, ICTabBarFillRadius, first ? self.outerCornerRadius : 0, last ? self.outerCornerRadius : 0);
  // A layout that leaves the fill where it is must not cut a slide short, as
  // a host setting the selection it was just told of would.
  if (shape.path && CGPathEqualToPath(shape.path, path)) {
    _sliding = NO;
    CGPathRelease(path);
    return;
  }
  CGPathRef from = shape.presentationLayer.path ?: shape.path;
  BOOL slide = _sliding && from && !CGPathEqualToPath(from, path) && !NSWorkspace.sharedWorkspace.accessibilityDisplayShouldReduceMotion;
  _sliding = NO;
  [CATransaction begin];
  [CATransaction setDisableActions:YES];
  if (slide) {
    CABasicAnimation *animation = [CABasicAnimation animationWithKeyPath:@"path"];
    animation.fromValue = (__bridge id)from;
    animation.toValue = (__bridge id)path;
    animation.duration = ICTabBarSlide;
    animation.timingFunction = [CAMediaTimingFunction functionWithName:kCAMediaTimingFunctionEaseOut];
    [shape addAnimation:animation forKey:@"slide"];
  } else {
    [shape removeAnimationForKey:@"slide"];
  }
  shape.path = path;
  [CATransaction commit];
  CGPathRelease(path);
}

@end
