/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#import "ICEmptyState.h"

#import "InspectorTokens.h"

@implementation ICEmptyState {
  NSTextField *_label;
}

- (instancetype)initWithSymbolName:(NSString *)symbolName {
  if (!(self = [super initWithFrame:NSZeroRect])) return nil;
  NSImageSymbolConfiguration *size = [NSImageSymbolConfiguration configurationWithPointSize:18
                                                                                     weight:NSFontWeightRegular];
  NSImage *symbol = [[NSImage imageWithSystemSymbolName:symbolName accessibilityDescription:nil]
      imageWithSymbolConfiguration:size];
  NSImageView *icon = [NSImageView imageViewWithImage:symbol ?: [NSImage new]];
  icon.contentTintColor = ICInspectorTokens.labelColor;
  _label = [NSTextField labelWithString:@""];
  _label.font = ICInspectorTokens.captionFont;
  _label.textColor = ICInspectorTokens.labelColor;
  _label.alignment = NSTextAlignmentCenter;
  _label.lineBreakMode = NSLineBreakByTruncatingMiddle;
  // A vertical stack puts views at its top unless they sit in its centre.
  NSStackView *stack = [[NSStackView alloc] initWithFrame:NSZeroRect];
  stack.orientation = NSUserInterfaceLayoutOrientationVertical;
  stack.spacing = 6;
  stack.alignment = NSLayoutAttributeCenterX;
  [stack setViews:@[ icon, _label ] inGravity:NSStackViewGravityCenter];
  stack.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable;
  [self addSubview:stack];
  return self;
}

- (NSString *)message {
  return _label.stringValue;
}

- (void)setMessage:(NSString *)message {
  _label.stringValue = message;
}

- (void)setFrameSize:(NSSize)size {
  [super setFrameSize:size];
  self.subviews.firstObject.frame = self.bounds;
}

@end
