/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#import "ICCard.h"

#import "InspectorTokens.h"

static const double ICCardFramesPerSecond = 30;
static const CGFloat ICCardBadgeDiameter = 18, ICCardBadgeInset = 5, ICCardBadgeSymbolSize = 9;

@implementation ICCard {
  NSImage *_image;
  NSSize _imageSize;
  CGFloat _imageScale;
  NSImage *_movingImage;
  NSTimer *_playTimer;
  NSTimeInterval _playStart;
}

- (instancetype)initWithTitle:(NSString *)title {
  NSRect frame = NSMakeRect(0, 0, ICInspectorCardMinimumWidth, ICInspectorCardImageHeight + ICInspectorCardTitleHeight);
  if (!(self = [super initWithFrame:frame])) return nil;
  _title = [title copy];
  NSTextField *label = [NSTextField labelWithString:title];
  label.font = ICInspectorTokens.labelFont;
  label.textColor = ICInspectorTokens.labelColor;
  label.alignment = NSTextAlignmentCenter;
  label.lineBreakMode = NSLineBreakByTruncatingTail;
  label.frame = NSMakeRect(0, 0, NSWidth(frame), ICInspectorCardTitleHeight - 2);
  label.autoresizingMask = NSViewWidthSizable;
  [self addSubview:label];
  [self setAccessibilityRole:NSAccessibilityButtonRole];
  [self setAccessibilityLabel:title];
  return self;
}

- (NSRect)face {
  return NSMakeRect(0, ICInspectorCardTitleHeight, NSWidth(self.bounds),
                    MAX(0, NSHeight(self.bounds) - ICInspectorCardTitleHeight));
}

- (void)setSelected:(BOOL)selected {
  if (_selected == selected) return;
  _selected = selected;
  self.needsDisplay = YES;
}

- (void)setImageProvider:(NSImage *(^)(NSSize, CGFloat))imageProvider {
  _imageProvider = [imageProvider copy];
  _image = nil;
  self.needsDisplay = YES;
}

- (NSImage *)imageAtScale:(CGFloat)scale {
  NSSize size = self.face.size;
  if (!_image || !NSEqualSizes(_imageSize, size) || _imageScale != scale) {
    _image = self.imageProvider ? self.imageProvider(size, scale) : nil;
    _imageSize = size;
    _imageScale = scale;
  }
  return _image;
}

- (void)setBadgeSymbolName:(NSString *)badgeSymbolName {
  _badgeSymbolName = [badgeSymbolName copy];
  self.needsDisplay = YES;
}

- (void)drawBadgeInFace:(NSRect)face {
  NSImageSymbolConfiguration *configuration = [[NSImageSymbolConfiguration
      configurationWithPointSize:ICCardBadgeSymbolSize
                          weight:NSFontWeightSemibold] configurationByApplyingConfiguration:
                                                           [NSImageSymbolConfiguration configurationWithPaletteColors:@[ NSColor.whiteColor ]]];
  NSImage *symbol = [[NSImage imageWithSystemSymbolName:self.badgeSymbolName accessibilityDescription:nil]
      imageWithSymbolConfiguration:configuration];
  NSRect disc = NSMakeRect(NSMaxX(face) - ICCardBadgeInset - ICCardBadgeDiameter,
                           NSMaxY(face) - ICCardBadgeInset - ICCardBadgeDiameter, ICCardBadgeDiameter, ICCardBadgeDiameter);
  [[NSColor colorWithWhite:0 alpha:0.6] setFill];
  [[NSBezierPath bezierPathWithOvalInRect:disc] fill];
  if (!symbol) return;
  NSSize size = symbol.size;
  [symbol drawInRect:NSMakeRect(NSMidX(disc) - size.width / 2, NSMidY(disc) - size.height / 2, size.width, size.height)];
}

- (void)drawRect:(NSRect)dirtyRect {
  NSRect face = self.face;
  CGFloat radius = ICInspectorCardCornerRadius;
  NSBezierPath *shape = [NSBezierPath bezierPathWithRoundedRect:face xRadius:radius yRadius:radius];
  [ICInspectorTokens.cardFillColor setFill];
  [shape fill];
  NSImage *image = _movingImage ?: [self imageAtScale:self.window.backingScaleFactor ?: 2];
  if (image) {
    [NSGraphicsContext saveGraphicsState];
    [shape addClip];
    [image drawInRect:face];
    [NSGraphicsContext restoreGraphicsState];
  }
  if (self.selected) {
    CGFloat inset = ICInspectorCardRingWidth / 2;
    NSBezierPath *ring = [NSBezierPath bezierPathWithRoundedRect:NSInsetRect(face, inset, inset)
                                                         xRadius:radius - inset
                                                         yRadius:radius - inset];
    [ICInspectorTokens.accentMatchingHost setStroke];
    ring.lineWidth = ICInspectorCardRingWidth;
    [ring stroke];
  }
  if (self.badgeSymbolName) [self drawBadgeInFace:face];
}

- (void)viewDidChangeBackingProperties {
  [super viewDidChangeBackingProperties];
  self.needsDisplay = YES;
}

- (void)updateTrackingAreas {
  for (NSTrackingArea *area in self.trackingAreas) [self removeTrackingArea:area];
  // Always active, as an inspector's window is seldom the key one.
  NSTrackingAreaOptions options = NSTrackingMouseEnteredAndExited | NSTrackingActiveAlways | NSTrackingInVisibleRect;
  [self addTrackingArea:[[NSTrackingArea alloc] initWithRect:NSZeroRect options:options owner:self userInfo:nil]];
  [super updateTrackingAreas];
}

- (void)mouseEntered:(NSEvent *)event {
  if (!self.movingImageProvider || _playTimer) return;
  _playing = YES;
  _playStart = NSProcessInfo.processInfo.systemUptime;
  __weak ICCard *weakSelf = self;
  _playTimer = [NSTimer timerWithTimeInterval:1 / ICCardFramesPerSecond
                                      repeats:YES
                                        block:^(NSTimer *__unused timer) {
                                          [weakSelf showNextFrame];
                                        }];
  [NSRunLoop.currentRunLoop addTimer:_playTimer forMode:NSRunLoopCommonModes];
  [self showNextFrame];
}

- (void)mouseExited:(NSEvent *)event {
  [self stopPlaying];
}

- (void)showNextFrame {
  if (!self.movingImageProvider) {
    [self stopPlaying];
    return;
  }
  // Scrolling moves a card out from under a still pointer without telling it
  // the pointer left, so each frame checks the pointer is still over it.
  if (self.window) {
    NSPoint pointer = [self convertPoint:self.window.mouseLocationOutsideOfEventStream fromView:nil];
    if (!NSPointInRect(pointer, self.visibleRect)) {
      [self stopPlaying];
      return;
    }
  }
  CGFloat scale = self.window.backingScaleFactor ?: 2;
  _movingImage = self.movingImageProvider(self.face.size, scale, NSProcessInfo.processInfo.systemUptime - _playStart);
  [self display];
}

- (void)stopPlaying {
  if (!_playTimer && !_movingImage) return;
  [_playTimer invalidate];
  _playTimer = nil;
  _playing = NO;
  _movingImage = nil;
  if (self.window) [self display];
}

- (void)viewDidMoveToWindow {
  [super viewDidMoveToWindow];
  if (!self.window) [self stopPlaying];
}

- (void)viewDidHide {
  [super viewDidHide];
  [self stopPlaying];
}

- (NSMenu *)menuForEvent:(NSEvent *)event {
  return self.menuProvider ? self.menuProvider(self) : nil;
}

// A Control-click reaches mouseDown: rather than the menu, so it is turned
// into the menu here instead of picking the card.
- (void)mouseDown:(NSEvent *)event {
  if (event.modifierFlags & NSEventModifierFlagControl) {
    NSMenu *menu = [self menuForEvent:event];
    if (menu) {
      [NSMenu popUpContextMenu:menu withEvent:event forView:self];
      return;
    }
  }
  if (self.onPick) self.onPick(self);
}

- (BOOL)accessibilityPerformPress {
  if (self.onPick) self.onPick(self);
  return YES;
}

@end
