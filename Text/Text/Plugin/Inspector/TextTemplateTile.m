/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#import "TextTemplateTile.h"

@import InspectorControls;

#import "TextPreview.h"

// The tile's picture stands for a frame this tall, as wide as the tile's
// shape makes it, with the name set at this size, so templates compare at one
// scale whatever width the gallery gives them.
static const CGFloat TextTileFrameHeight = 540, TextTileTypeSize = 150;

@implementation TextTemplateTile {
  CGImageRef _image;
  CGFloat _imageScale;
  NSSize _imageSize;
}

- (instancetype)initWithTemplate:(TextTemplate *)textTemplate {
  if (!(self = [super initWithFrame:NSMakeRect(0, 0, TextTemplateTileSize.width, TextTemplateTileSize.height)]))
    return nil;
  _textTemplate = textTemplate;
  self.toolTip = textTemplate.summary.length ? [NSString stringWithFormat:@"%@: %@", textTemplate.name, textTemplate.summary]
                                             : textTemplate.name;
  [self setAccessibilityRole:NSAccessibilityButtonRole];
  [self setAccessibilityLabel:textTemplate.name];
  return self;
}

- (void)dealloc {
  CGImageRelease(_image);
}

- (void)setSelected:(BOOL)selected {
  if (_selected == selected) return;
  _selected = selected;
  self.needsDisplay = YES;
}

// Drawn once per backing scale and size and kept: a tile's template never
// changes.
- (CGImageRef)imageAtScale:(CGFloat)scale {
  NSSize size = self.bounds.size;
  if (_image && _imageScale == scale && NSEqualSizes(_imageSize, size)) return _image;
  CGImageRelease(_image);
  CGSize frame = CGSizeMake(TextTileFrameHeight * size.width / MAX(size.height, 1), TextTileFrameHeight);
  TextState *state = TextPreviewState(self.textTemplate, self.textTemplate.name, TextTileTypeSize);
  _image = TextPreviewCreateImage(state, frame,
                                  CGSizeMake(self.bounds.size.width * scale, self.bounds.size.height * scale));
  _imageScale = scale;
  _imageSize = size;
  return _image;
}

- (void)drawRect:(NSRect)dirtyRect {
  NSRect card = NSInsetRect(self.bounds, 1.5, 1.5);
  NSBezierPath *shape = [NSBezierPath bezierPathWithRoundedRect:card xRadius:5 yRadius:5];
  [[NSColor colorWithWhite:0.32 alpha:1] setFill];
  [shape fill];
  CGImageRef image = [self imageAtScale:self.window.backingScaleFactor ?: 2];
  if (image) {
    [NSGraphicsContext saveGraphicsState];
    [shape addClip];
    CGContextDrawImage(NSGraphicsContext.currentContext.CGContext, NSRectToCGRect(self.bounds), image);
    [NSGraphicsContext restoreGraphicsState];
  }
  if (self.selected) {
    [ICInspectorTokens.accentMatchingHost setStroke];
    shape.lineWidth = 2;
    [shape stroke];
  }
}

- (void)viewDidChangeBackingProperties {
  [super viewDidChangeBackingProperties];
  self.needsDisplay = YES;
}

- (void)mouseDown:(NSEvent *)event {
  if (self.onPick) self.onPick(self.textTemplate);
}

- (BOOL)accessibilityPerformPress {
  if (self.onPick) self.onPick(self.textTemplate);
  return YES;
}

@end
