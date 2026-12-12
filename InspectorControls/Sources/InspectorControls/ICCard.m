/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#import "ICCard.h"

#import "InspectorTokens.h"

@implementation ICCard {
  NSImage *_image;
  NSSize _imageSize;
  CGFloat _imageScale;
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

- (void)drawRect:(NSRect)dirtyRect {
  NSRect face = self.face;
  CGFloat radius = ICInspectorCardCornerRadius;
  NSBezierPath *shape = [NSBezierPath bezierPathWithRoundedRect:face xRadius:radius yRadius:radius];
  [ICInspectorTokens.cardFillColor setFill];
  [shape fill];
  NSImage *image = [self imageAtScale:self.window.backingScaleFactor ?: 2];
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
}

- (void)viewDidChangeBackingProperties {
  [super viewDidChangeBackingProperties];
  self.needsDisplay = YES;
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
