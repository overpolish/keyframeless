/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#import "TextTemplateTile.h"

@import InspectorControls;

#import "TextPreview.h"

// The card's picture stands for a frame this tall, as wide as the card's
// shape makes it, with the sample word set at this size, so templates compare
// at one scale whatever width the gallery gives them.
static const CGFloat TextTileFrameHeight = 540, TextTileTypeSize = 150;
static NSString *const TextTileSample = @"Title";

@implementation TextTemplateTile {
  CGImageRef _image;
  CGFloat _imageScale;
  NSSize _imageSize;
}

- (instancetype)initWithTemplate:(TextTemplate *)textTemplate {
  if (!(self = [super initWithFrame:NSMakeRect(0, 0, TextTemplateTileSize.width, TextTemplateTileSize.height)]))
    return nil;
  _textTemplate = textTemplate;
  NSTextField *name = [NSTextField labelWithString:textTemplate.name];
  name.font = ICInspectorTokens.labelFont;
  name.textColor = ICInspectorTokens.labelColor;
  name.alignment = NSTextAlignmentCenter;
  name.lineBreakMode = NSLineBreakByTruncatingTail;
  name.frame = NSMakeRect(0, 0, TextTemplateTileSize.width, TextTemplateTileNameHeight - 2);
  name.autoresizingMask = NSViewWidthSizable;
  [self addSubview:name];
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

- (NSRect)card {
  return NSMakeRect(0, TextTemplateTileNameHeight, NSWidth(self.bounds),
                    NSHeight(self.bounds) - TextTemplateTileNameHeight);
}

// Drawn once per backing scale and size and kept: a tile's template never
// changes.
- (CGImageRef)imageAtScale:(CGFloat)scale {
  NSSize size = self.card.size;
  if (_image && _imageScale == scale && NSEqualSizes(_imageSize, size)) return _image;
  CGImageRelease(_image);
  CGSize frame = CGSizeMake(TextTileFrameHeight * size.width / MAX(size.height, 1), TextTileFrameHeight);
  TextState *state = TextPreviewState(self.textTemplate, TextTileSample, TextTileTypeSize);
  _image = TextPreviewCreateImage(state, frame, CGSizeMake(size.width * scale, size.height * scale));
  _imageScale = scale;
  _imageSize = size;
  return _image;
}

// The card fills the tile, so its edges line up with what sits beside the
// gallery; the ring is drawn inside the card's edge rather than outside it.
- (void)drawRect:(NSRect)dirtyRect {
  NSRect card = self.card;
  NSBezierPath *shape = [NSBezierPath bezierPathWithRoundedRect:card xRadius:5 yRadius:5];
  [[NSColor colorWithWhite:0.32 alpha:1] setFill];
  [shape fill];
  CGImageRef image = [self imageAtScale:self.window.backingScaleFactor ?: 2];
  if (image) {
    [NSGraphicsContext saveGraphicsState];
    [shape addClip];
    CGContextDrawImage(NSGraphicsContext.currentContext.CGContext, NSRectToCGRect(self.card), image);
    [NSGraphicsContext restoreGraphicsState];
  }
  if (self.selected) {
    NSBezierPath *ring = [NSBezierPath bezierPathWithRoundedRect:NSInsetRect(card, 1, 1) xRadius:4 yRadius:4];
    [ICInspectorTokens.accentMatchingHost setStroke];
    ring.lineWidth = 2;
    [ring stroke];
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
