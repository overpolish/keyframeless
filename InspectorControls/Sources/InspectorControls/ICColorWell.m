/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#import "ICColorWell.h"

static const CGFloat ICColorWellRadius = 3, ICColorWellCheck = 4;

// The swatch the shared colour panel reports to, as the panel offers no way
// to ask.
static __weak id ICColorWellOwner;

@implementation ICColorWell {
  // Set while the swatch loads its own colour into the panel, which can call
  // back at once; that is not the user's change.
  BOOL _loading;
}

- (instancetype)initWithFrame:(NSRect)frame {
  if ((self = [super initWithFrame:frame])) _color = NSColor.whiteColor;
  return self;
}

- (void)dealloc {
  [NSNotificationCenter.defaultCenter removeObserver:self];
}

- (void)setColor:(NSColor *)color {
  _color = [color copy];
  self.needsDisplay = YES;
}

- (void)drawRect:(NSRect)dirtyRect {
  NSRect swatch = NSInsetRect(self.bounds, 0.5, 0.5);
  NSBezierPath *shape = [NSBezierPath bezierPathWithRoundedRect:swatch xRadius:ICColorWellRadius yRadius:ICColorWellRadius];
  [NSGraphicsContext saveGraphicsState];
  [shape addClip];
  [NSColor.whiteColor setFill];
  NSRectFill(swatch);
  [[NSColor colorWithWhite:0.75 alpha:1] setFill];
  for (CGFloat y = NSMinY(swatch); y < NSMaxY(swatch); y += ICColorWellCheck)
    for (CGFloat x = NSMinX(swatch); x < NSMaxX(swatch); x += ICColorWellCheck)
      if ((int)((x - NSMinX(swatch)) / ICColorWellCheck + (y - NSMinY(swatch)) / ICColorWellCheck) % 2)
        NSRectFill(NSMakeRect(x, y, ICColorWellCheck, ICColorWellCheck));
  [_color setFill];
  NSRectFillUsingOperation(swatch, NSCompositingOperationSourceOver);
  [NSGraphicsContext restoreGraphicsState];
  [[NSColor colorWithWhite:1 alpha:0.25] setStroke];
  shape.lineWidth = 1;
  [shape stroke];
}

// The panel holding the swatch is seldom the key window (ICFloatingPanel).
- (BOOL)acceptsFirstMouse:(NSEvent *)__unused event {
  return YES;
}

- (void)mouseDown:(NSEvent *)event {
  if (!self.opensColorPanel) return;
  NSColorPanel *panel = NSColorPanel.sharedColorPanel;
  // Retargeted before the colour is loaded, as loading can report a change
  // to whichever swatch had the panel last.
  _loading = YES;
  ICColorWellOwner = self;
  panel.target = self;
  panel.action = @selector(colorPanelChanged:);
  panel.continuous = YES;
  panel.showsAlpha = YES;
  panel.color = _color;
  _loading = NO;
  NSWindow *window = self.window;
  if (window && panel.parentWindow != window) {
    [panel.parentWindow removeChildWindow:panel];
    [window addChildWindow:panel ordered:NSWindowAbove];
  }
  if (!_editing) {
    _editing = YES;
    [NSNotificationCenter.defaultCenter addObserver:self
                                           selector:@selector(colorPanelWillClose:)
                                               name:NSWindowWillCloseNotification
                                             object:panel];
  }
  [panel orderFront:nil];
}

- (void)colorPanelChanged:(NSColorPanel *)panel {
  if (_loading || ICColorWellOwner != self) return;
  self.color = panel.color;
  if (self.onChange) self.onChange(_color);
}

- (void)colorPanelWillClose:(NSNotification *)notification {
  [self stopEditing];
}

- (void)stopEditing {
  if (!_editing) return;
  _editing = NO;
  [NSNotificationCenter.defaultCenter removeObserver:self name:NSWindowWillCloseNotification object:nil];
}

// A swatch going away lets go of the shared panel, so a late change cannot
// reach a row that is gone.
- (void)viewDidMoveToWindow {
  [super viewDidMoveToWindow];
  if (self.window) return;
  [self stopEditing];
  if (ICColorWellOwner != self) return;
  ICColorWellOwner = nil;
  NSColorPanel *panel = NSColorPanel.sharedColorPanel;
  panel.target = nil;
  panel.action = nil;
}

@end
