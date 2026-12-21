#import "ICMenuToggleView.h"

// The checkmark column, then the icon, at a menu's own insets.
static const CGFloat ICToggleTextX = 28, ICToggleIconSize = 20, ICToggleIconGap = 5, ICToggleDetailInset = 14;

@interface ICMenuToggleView ()
@property(nonatomic, weak) NSMenuItem *item;
@end
@implementation ICMenuToggleView
- (instancetype)initWithMenuItem:(NSMenuItem *)item {
  if ((self = [super initWithFrame:NSMakeRect(0, 0, 180, 22)])) {
    _item = item;
    self.bordered = NO;
    self.focusRingType = NSFocusRingTypeNone;
    self.buttonType = NSButtonTypeMomentaryChange;
    self.target = self;
    self.action = @selector(activate:);
    self.autoresizingMask = NSViewWidthSizable;
    self.accessibilityLabel = item.title;
    self.accessibilityRole = NSAccessibilityCheckBoxRole;
    [self fitWidth];
  }
  return self;
}
- (NSDictionary *)textAttributes:(NSColor *)color {
  return @{NSFontAttributeName : [NSFont menuFontOfSize:0], NSForegroundColorAttributeName : color};
}
- (CGFloat)titleX {
  return ICToggleTextX + (self.icon ? ICToggleIconSize + ICToggleIconGap : 0);
}
// Wide enough for the title, icon and detail, and never narrower than a menu.
- (void)fitWidth {
  NSDictionary *attributes = [self textAttributes:NSColor.labelColor];
  CGFloat width = self.titleX + [self.item.title sizeWithAttributes:attributes].width + 16;
  if (self.detail) width += [self.detail sizeWithAttributes:attributes].width + ICToggleDetailInset + 12;
  [self setFrameSize:NSMakeSize(MAX(180, ceil(width)), 22)];
}
- (void)setIcon:(NSImage *)icon {
  _icon = icon;
  [self fitWidth];
  self.needsDisplay = YES;
}
- (void)setDetail:(NSString *)detail {
  _detail = [detail copy];
  [self fitWidth];
  self.needsDisplay = YES;
}
- (void)activate:(id)sender {
  (void)sender;
  if (self.item.enabled) [NSApp sendAction:self.item.action to:self.item.target from:self.item];
}
// The template image tinted as text is.
- (void)drawIcon:(NSRect)rect color:(NSColor *)color {
  NSImage *tinted = [NSImage imageWithSize:rect.size
                                   flipped:NO
                            drawingHandler:^BOOL(NSRect bounds) {
                              [self.icon drawInRect:bounds];
                              [color set];
                              NSRectFillUsingOperation(bounds, NSCompositingOperationSourceAtop);
                              return YES;
                            }];
  [tinted drawInRect:rect];
}
- (void)drawRect:(NSRect)dirtyRect {
  (void)dirtyRect;
  NSMenuItem *item = self.item;
  BOOL highlighted = self.highlighted || item.highlighted;
  // Custom menu views draw their own hover fill; suppress only the focus ring.
  if (highlighted && item.enabled) {
    [NSColor.selectedContentBackgroundColor setFill];
    [[NSBezierPath bezierPathWithRoundedRect:NSInsetRect(self.bounds, 5, 0) xRadius:4 yRadius:4] fill];
  }
  BOOL lit = highlighted && item.enabled;
  NSColor *color = !item.enabled ? NSColor.disabledControlTextColor : lit ? NSColor.selectedMenuItemTextColor : NSColor.labelColor;
  NSDictionary *attributes = [self textAttributes:color];
  CGFloat y = (NSHeight(self.bounds) - [item.title sizeWithAttributes:attributes].height) / 2;
  if (self.icon)
    [self drawIcon:NSMakeRect(ICToggleTextX, round((NSHeight(self.bounds) - ICToggleIconSize) / 2), ICToggleIconSize, ICToggleIconSize)
             color:color];
  [item.title drawAtPoint:NSMakePoint(self.titleX, y) withAttributes:attributes];
  if (self.detail) {
    NSDictionary *secondary = [self textAttributes:lit ? NSColor.selectedMenuItemTextColor : NSColor.secondaryLabelColor];
    CGFloat width = [self.detail sizeWithAttributes:secondary].width;
    [self.detail drawAtPoint:NSMakePoint(NSWidth(self.bounds) - ICToggleDetailInset - width, y) withAttributes:secondary];
  }
  if (item.state == NSControlStateValueOn) [@"✓" drawAtPoint:NSMakePoint(12, y) withAttributes:attributes];
}
- (id)accessibilityValue { return @(self.item.state == NSControlStateValueOn); }
@end
