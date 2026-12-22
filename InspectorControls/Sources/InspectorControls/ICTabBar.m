/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#import "ICTabBar.h"

#import <QuartzCore/QuartzCore.h>

#import "InspectorTokens.h"

NSString *const ICTabBarFallbackSymbol = @"slider.horizontal.3";

// The selected tab's fill sits this far inside its share of the bar, its
// corners following a panel's 12 pt ones from that far in.
static const CGFloat ICTabBarInset = 4, ICTabBarFillRadius = 8;
static const NSTimeInterval ICTabBarSlide = 0.22;
// A vertical bar's symbol sits this far inside its fill.
static const CGFloat ICTabBarSymbolInset = 6;
// Every tab's symbol is drawn in a box this size, so titles under symbols of
// different heights share a baseline.
static const NSSize ICTabBarSymbolBox = {24, 20};

// Where a symbol's ink lies in its image, bottom-up. A symbol image keeps room
// for its baseline and weight that differs from symbol to symbol, so centring
// images leaves their glyphs on different lines.
static NSRect ICTabBarInk(NSImage *image) {
  NSSize size = image.size;
  NSInteger scale = 4, wide = (NSInteger)ceil(size.width * scale), high = (NSInteger)ceil(size.height * scale);
  NSBitmapImageRep *bitmap = [[NSBitmapImageRep alloc] initWithBitmapDataPlanes:NULL pixelsWide:wide pixelsHigh:high bitsPerSample:8
                                                                samplesPerPixel:4 hasAlpha:YES isPlanar:NO colorSpaceName:NSDeviceRGBColorSpace
                                                                    bytesPerRow:wide * 4 bitsPerPixel:32];
  if (!bitmap) return NSMakeRect(0, 0, size.width, size.height);
  bitmap.size = size;
  [NSGraphicsContext saveGraphicsState];
  NSGraphicsContext.currentContext = [NSGraphicsContext graphicsContextWithBitmapImageRep:bitmap];
  [image drawInRect:NSMakeRect(0, 0, size.width, size.height)];
  [NSGraphicsContext restoreGraphicsState];
  const unsigned char *pixels = bitmap.bitmapData;
  NSInteger left = wide, right = -1, top = high, bottom = -1;
  for (NSInteger y = 0; y < high; ++y)
    for (NSInteger x = 0; x < wide; ++x)
      if (pixels[y * wide * 4 + x * 4 + 3] > 76) {
        left = MIN(left, x), right = MAX(right, x), top = MIN(top, y), bottom = MAX(bottom, y);
      }
  if (right < 0) return NSMakeRect(0, 0, size.width, size.height);
  // Bitmap rows run top-down.
  return NSMakeRect((CGFloat)left / scale, size.height - (CGFloat)(bottom + 1) / scale, (CGFloat)(right + 1 - left) / scale,
                    (CGFloat)(bottom + 1 - top) / scale);
}

static NSImage *ICTabBarSymbol(NSString *name, NSString *title) {
  NSImageSymbolConfiguration *size = [NSImageSymbolConfiguration configurationWithPointSize:15 weight:NSFontWeightRegular];
  NSImage *symbol = [[NSImage imageWithSystemSymbolName:name accessibilityDescription:title]
                        ?: [NSImage imageWithSystemSymbolName:ICTabBarFallbackSymbol accessibilityDescription:title]
      imageWithSymbolConfiguration:size];
  NSRect ink = ICTabBarInk(symbol);
  NSImage *boxed = [NSImage imageWithSize:ICTabBarSymbolBox
                                  flipped:NO
                           drawingHandler:^BOOL(NSRect rect) {
                             NSSize fit = symbol.size;
                             [symbol drawInRect:NSMakeRect(NSMidX(rect) - NSMidX(ink), NSMidY(rect) - NSMidY(ink), fit.width, fit.height)];
                             return YES;
                           }];
  // A template, so the tab's tint colours it as it would the symbol.
  boxed.template = YES;
  boxed.accessibilityDescription = title;
  return boxed;
}

@implementation ICTabBar {
  NSMutableArray<NSButton *> *_tabs;
  NSView *_fill;
  // Set while a picked tab's fill slides over, cleared once laid out.
  BOOL _sliding;
}

- (instancetype)initWithFrame:(NSRect)frame {
  if (!(self = [super initWithFrame:frame])) return nil;
  _tabs = [NSMutableArray array];
  _fill = [[NSView alloc] initWithFrame:NSZeroRect];
  _fill.wantsLayer = YES;
  _fill.layer.cornerRadius = ICTabBarFillRadius;
  [self addSubview:_fill];
  return self;
}

- (NSArray<NSButton *> *)tabs {
  return [_tabs copy];
}

- (void)setTitles:(NSArray<NSString *> *)titles symbols:(NSArray<NSString *> *)symbols {
  for (NSButton *tab in _tabs) [tab removeFromSuperview];
  [_tabs removeAllObjects];
  [titles enumerateObjectsUsingBlock:^(NSString *title, NSUInteger i, BOOL *__unused stop) {
    NSString *symbol = i < symbols.count ? symbols[i] : ICTabBarFallbackSymbol;
    NSButton *tab = [NSButton buttonWithTitle:title image:ICTabBarSymbol(symbol, title) target:self action:@selector(picked:)];
    tab.bordered = NO;
    tab.tag = (NSInteger)i;
    [self addSubview:tab];
    [_tabs addObject:tab];
  }];
  _selectedIndex = 0;
  [self showSelection];
  self.needsLayout = YES;
}

- (void)setVertical:(BOOL)vertical {
  _vertical = vertical;
  [self showSelection];
}

- (CGFloat)verticalHeight {
  return _tabs.count * ICTabBarRowHeight + ICTabBarSideInset;
}

- (NSFont *)tabFont {
  return _vertical ? ICInspectorTokens.labelFont : ICInspectorTokens.captionFont;
}

- (void)setSelectedIndex:(NSUInteger)selectedIndex {
  _selectedIndex = selectedIndex < _tabs.count ? selectedIndex : 0;
  [self showSelection];
}

// The selected tab shows on the accent's fill, as a selected segment does,
// in white; the rest in the label colour.
- (void)showSelection {
  _fill.hidden = !_tabs.count;
  _fill.layer.backgroundColor = ICInspectorTokens.accentMatchingHost.CGColor;
  [_tabs enumerateObjectsUsingBlock:^(NSButton *tab, NSUInteger i, BOOL *__unused stop) {
    NSColor *tint = i == self->_selectedIndex ? NSColor.whiteColor : ICInspectorTokens.labelColor;
    tab.imagePosition = self->_vertical ? NSImageLeading : NSImageAbove;
    tab.alignment = self->_vertical ? NSTextAlignmentLeft : NSTextAlignmentCenter;
    tab.imageHugsTitle = self->_vertical;
    tab.font = self.tabFont;
    tab.contentTintColor = tint;
    tab.attributedTitle = [[NSAttributedString alloc] initWithString:tab.title
                                                          attributes:@{NSFontAttributeName : self.tabFont,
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
// the space above them matches the space below.
- (void)layout {
  [super layout];
  NSRect bounds = self.bounds;
  if (_vertical) {
    // Rows from the top, each from the side inset to the bar's edge.
    __block NSRect selected = NSZeroRect;
    [_tabs enumerateObjectsUsingBlock:^(NSButton *tab, NSUInteger i, BOOL *__unused stop) {
      NSRect row = NSMakeRect(ICTabBarSideInset, NSMaxY(bounds) - (i + 1) * ICTabBarRowHeight, NSWidth(bounds) - ICTabBarSideInset, ICTabBarRowHeight);
      CGFloat height = MIN(tab.fittingSize.height, ICTabBarRowHeight);
      tab.frame = NSMakeRect(NSMinX(row) + ICTabBarSymbolInset, NSMinY(row) + round((ICTabBarRowHeight - height) / 2),
                             NSWidth(row) - 2 * ICTabBarSymbolInset, height);
      if (i == self->_selectedIndex) selected = row;
    }];
    [self placeFill:selected];
    return;
  }
  CGFloat width = _tabs.count ? NSWidth(bounds) / _tabs.count : 0;
  [_tabs enumerateObjectsUsingBlock:^(NSButton *tab, NSUInteger i, BOOL *__unused stop) {
    CGFloat height = MIN(tab.fittingSize.height, NSHeight(bounds));
    tab.frame = NSMakeRect(i * width, round((NSHeight(bounds) - height) / 2), width, height);
  }];
  [self placeFill:NSInsetRect(NSMakeRect(_selectedIndex * width, 0, width, NSHeight(bounds)), ICTabBarInset, ICTabBarInset)];
}

// A fill already in place is left alone, so a layout as the host sets the
// selection it was just told of does not cut a slide short.
- (void)placeFill:(NSRect)frame {
  BOOL slide = _sliding && !NSIsEmptyRect(_fill.frame) && !NSWorkspace.sharedWorkspace.accessibilityDisplayShouldReduceMotion;
  _sliding = NO;
  if (NSEqualRects(_fill.frame, frame)) return;
  if (!slide) {
    _fill.frame = frame;
    return;
  }
  [NSAnimationContext runAnimationGroup:^(NSAnimationContext *context) {
    context.duration = ICTabBarSlide;
    context.timingFunction = [CAMediaTimingFunction functionWithName:kCAMediaTimingFunctionEaseOut];
    self->_fill.animator.frame = frame;
  }];
}

@end
