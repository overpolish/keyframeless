/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

// Adapted from the archived KeyframelessKit's KKFloatingPanel.

#import "ICFloatingPanel.h"

#import "InspectorTokens.h"

static const CGFloat ICPanelCornerRadius = 12, ICPanelHeaderHeight = 36, ICPanelAnchorGap = 8;
static const CGFloat ICPanelMinimumShownWidth = 80, ICPanelMinimumShownHeight = 40;

static NSRect ICBestVisibleFrame(NSRect rect, NSArray<NSValue *> *visibleFrames) {
  NSRect best = visibleFrames.count ? visibleFrames.firstObject.rectValue : NSZeroRect;
  CGFloat bestArea = -1;
  for (NSValue *value in visibleFrames) {
    NSRect shown = NSIntersectionRect(rect, value.rectValue);
    CGFloat area = NSWidth(shown) * NSHeight(shown);
    if (area > bestArea) {
      best = value.rectValue;
      bestArea = area;
    }
  }
  return best;
}

// Checked screen by screen rather than against their union, so a frame across
// the gap between two displays does not pass on arithmetic no screen shows.
static BOOL ICFrameIsReachable(NSRect frame, NSArray<NSValue *> *visibleFrames) {
  for (NSValue *value in visibleFrames) {
    NSRect shown = NSIntersectionRect(frame, value.rectValue);
    if (NSWidth(shown) >= ICPanelMinimumShownWidth && NSHeight(shown) >= ICPanelMinimumShownHeight) return YES;
  }
  return NO;
}

NSRect ICFloatingPanelFrame(NSSize size, NSRect anchor, NSValue *rememberedTopLeft, NSArray<NSValue *> *visibleFrames) {
  if (rememberedTopLeft) {
    NSPoint topLeft = rememberedTopLeft.pointValue;
    NSRect remembered = NSMakeRect(topLeft.x, topLeft.y - size.height, size.width, size.height);
    if (ICFrameIsReachable(remembered, visibleFrames)) return remembered;
  }
  NSRect visible = ICBestVisibleFrame(anchor, visibleFrames);
  NSRect frame = NSMakeRect(NSMinX(anchor) - ICPanelAnchorGap - size.width, NSMaxY(anchor) - size.height, size.width,
                            size.height);
  if (NSMinX(frame) < NSMinX(visible)) frame.origin.x = NSMaxX(anchor) + ICPanelAnchorGap;
  frame.origin.x = MAX(MIN(NSMinX(frame), NSMaxX(visible) - size.width), NSMinX(visible));
  frame.origin.y = MAX(MIN(NSMinY(frame), NSMaxY(visible) - size.height), NSMinY(visible));
  return frame;
}

// The cursor in screen space from the event's own CGEvent. Converting
// locationInWindow would mix a point measured against the panel's old frame
// with the frame the drag is changing, scattering the panel.
static NSPoint ICCursorScreenPoint(NSEvent *event) {
  CGEventRef cg = event.CGEvent;
  if (cg) {
    CGPoint global = CGEventGetLocation(cg);
    return NSMakePoint(global.x, NSMaxY(NSScreen.screens.firstObject.frame) - global.y);
  }
  return event.window ? [event.window convertPointToScreen:event.locationInWindow] : event.locationInWindow;
}

@interface ICPanelHeaderView : NSView
@property(nonatomic, weak) ICFloatingPanel *panel;
@end

@implementation ICPanelHeaderView
- (void)mouseDown:(NSEvent *)event {
  [self.panel beginDragAtScreenPoint:ICCursorScreenPoint(event)];
}
- (void)mouseDragged:(NSEvent *)event {
  [self.panel dragToScreenPoint:ICCursorScreenPoint(event)];
}
- (void)mouseUp:(NSEvent *)__unused event {
  [self.panel endDrag];
}
- (void)resetCursorRects {
  [self addCursorRect:self.bounds cursor:NSCursor.openHandCursor];
}
@end

@implementation ICFloatingPanel {
  NSView *_content;
  NSTextField *_titleLabel;
  NSPoint _grab;
  BOOL _dragging;
  id _dragLocalMonitor, _dragGlobalMonitor, _keyMonitor;
}

- (instancetype)initWithSize:(NSSize)size {
  if (!(self = [super initWithContentRect:NSMakeRect(0, 0, size.width, size.height)
                                styleMask:NSWindowStyleMaskBorderless | NSWindowStyleMaskNonactivatingPanel
                                  backing:NSBackingStoreBuffered
                                    defer:YES]))
    return nil;
  self.becomesKeyOnlyIfNeeded = NO;
  // In the plug-in's process activation changes constantly, and a panel that
  // hid on each deactivation would also lose its link to the inspector.
  self.hidesOnDeactivate = NO;
  self.releasedWhenClosed = NO;
  self.hasShadow = YES;
  self.opaque = NO;
  self.backgroundColor = NSColor.clearColor;
  self.animationBehavior = NSWindowAnimationBehaviorNone;
  self.movableByWindowBackground = NO;
  _content = [[NSView alloc] initWithFrame:NSMakeRect(0, 0, size.width, size.height)];
  _content.wantsLayer = YES;
  _content.layer.cornerRadius = ICPanelCornerRadius;
  _content.layer.masksToBounds = YES;
  ICPanelHeaderView *header = [[ICPanelHeaderView alloc] init];
  header.panel = self;
  _headerView = header;
  _titleLabel = [NSTextField labelWithString:@""];
  _titleLabel.font = [NSFont systemFontOfSize:13 weight:NSFontWeightSemibold];
  _titleLabel.lineBreakMode = NSLineBreakByTruncatingTail;
  [header addSubview:_titleLabel];
  NSImage *close = [NSImage imageWithSystemSymbolName:@"xmark.circle.fill" accessibilityDescription:@"Close"];
  _closeButton = [NSButton buttonWithImage:close ?: [NSImage new] target:self action:@selector(closePressed:)];
  _closeButton.bordered = NO;
  _closeButton.contentTintColor = NSColor.secondaryLabelColor;
  [header addSubview:_closeButton];
  [_content addSubview:header];
  [self installBacking];
  [self layOutContent];
  return self;
}

// Liquid glass on macOS 26 with an inspector-dark fill under it, so the panel
// reads like the inspector beside it; a visual effect view before that.
- (void)installBacking {
  _content.layer.backgroundColor = [NSColor colorWithWhite:0.12 alpha:0.6].CGColor;
  if (@available(macOS 26.0, *)) {
    NSGlassEffectView *glass = [[NSGlassEffectView alloc] initWithFrame:_content.frame];
    glass.cornerRadius = ICPanelCornerRadius;
    glass.contentView = _content;
    self.contentView = glass;
    return;
  }
  NSVisualEffectView *effect = [[NSVisualEffectView alloc] initWithFrame:_content.frame];
  effect.material = NSVisualEffectMaterialHUDWindow;
  effect.blendingMode = NSVisualEffectBlendingModeBehindWindow;
  effect.state = NSVisualEffectStateActive;
  effect.wantsLayer = YES;
  effect.layer.cornerRadius = ICPanelCornerRadius;
  effect.layer.masksToBounds = YES;
  _content.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable;
  [effect addSubview:_content];
  self.contentView = effect;
}

- (void)setBodyHeight:(CGFloat)height {
  NSRect frame = self.frame;
  CGFloat total = ceil(height) + ICPanelHeaderHeight;
  if (fabs(NSHeight(frame) - total) < 0.5) return;
  frame.origin.y += NSHeight(frame) - total;
  frame.size.height = total;
  [self setFrame:frame display:self.visible];
  [self layOutContent];
}

- (void)layOutContent {
  // Under glass the content is the glass's, which leaves its size to us.
  if (_content.superview == self.contentView || _content.superview.superview == self.contentView)
    _content.frame = self.contentView.bounds;
  NSRect bounds = _content.bounds;
  CGFloat width = NSWidth(bounds), top = NSHeight(bounds);
  _headerView.frame = NSMakeRect(0, top - ICPanelHeaderHeight, width, ICPanelHeaderHeight);
  _closeButton.frame = NSMakeRect(width - 12 - 18, (ICPanelHeaderHeight - 18) / 2, 18, 18);
  _titleLabel.frame = NSMakeRect(14, (ICPanelHeaderHeight - 17) / 2, MAX(0, NSMinX(_closeButton.frame) - 22), 17);
  _bodyView.frame = NSMakeRect(0, 0, width, MAX(0, top - ICPanelHeaderHeight));
  [self shadowFollowsContent];
}

// The shadow is made from what the window last drew. One made as the panel
// resizes still has the old content's square sides where the new bottom
// corners are, so it is made again once the window has drawn at its new size.
- (void)shadowFollowsContent {
  [self invalidateShadow];
  __weak ICFloatingPanel *weakSelf = self;
  dispatch_async(dispatch_get_main_queue(), ^{
    [weakSelf invalidateShadow];
  });
}

// Shown with orderFront, so opening leaves the host the keyboard; a click
// inside makes the panel key.
- (BOOL)canBecomeKeyWindow {
  return YES;
}

- (NSString *)panelTitle {
  return _titleLabel.stringValue;
}

- (void)setPanelTitle:(NSString *)panelTitle {
  _titleLabel.stringValue = panelTitle ?: @"";
}

- (void)setBodyView:(NSView *)bodyView {
  [_bodyView removeFromSuperview];
  _bodyView = bodyView;
  if (bodyView) [_content addSubview:bodyView positioned:NSWindowBelow relativeTo:_headerView];
  [self layOutContent];
}

- (BOOL)isShowing {
  return self.visible && self.parentWindow != nil;
}

- (void)showBesideRect:(NSRect)anchor ofWindow:(NSWindow *)parent rememberedTopLeft:(NSValue *)rememberedTopLeft {
  NSMutableArray<NSValue *> *visible = [NSMutableArray array];
  for (NSScreen *screen in NSScreen.screens) [visible addObject:[NSValue valueWithRect:screen.visibleFrame]];
  [self setFrame:ICFloatingPanelFrame(self.frame.size, anchor, rememberedTopLeft, visible) display:NO];
  // Final Cut Pro draws some inspector rules in an overlay above its inspector
  // window, which would show through a panel at the inspector's level.
  self.level = NSPopUpMenuWindowLevel - 1;
  if (self.parentWindow != parent) {
    [self.parentWindow removeChildWindow:self];
    [parent addChildWindow:self ordered:NSWindowAbove];
  }
  [self orderFront:nil];
  [self shadowFollowsContent];
  // Showing would put the caret in the first field, where Space and the
  // arrows belong to the field; the panel opens with none chosen.
  [self makeFirstResponder:nil];
  if (!_keyMonitor) {
    __weak ICFloatingPanel *weakSelf = self;
    _keyMonitor = [NSEvent addLocalMonitorForEventsMatchingMask:NSEventMaskKeyDown
                                                        handler:^NSEvent *(NSEvent *event) {
                                                          return [weakSelf handleKeyDown:event] ? nil : event;
                                                        }];
  }
}

- (BOOL)handleKeyDown:(NSEvent *)event {
  if (!self.isShowing || event.window != self) return NO;
  NSEventModifierFlags modifiers = event.modifierFlags & (NSEventModifierFlagCommand | NSEventModifierFlagShift |
                                                         NSEventModifierFlagOption | NSEventModifierFlagControl);
  if (event.keyCode == 53 && !modifiers) {
    [self closePanel];
    return YES;
  }
  // Z by its character, so Undo follows the keyboard layout.
  BOOL z = [event.charactersIgnoringModifiers.lowercaseString isEqualToString:@"z"];
  void (^command)(void) = nil;
  if (z && modifiers == NSEventModifierFlagCommand) command = self.onUndo;
  else if (z && modifiers == (NSEventModifierFlagCommand | NSEventModifierFlagShift)) command = self.onRedo;
  else if (event.keyCode == 49 && !modifiers && ![self.firstResponder isKindOfClass:NSText.class]) command = self.onTogglePlayback;
  if (!command) return NO;
  command();
  return YES;
}

- (void)closePressed:(id)__unused sender {
  [self closePanel];
}

- (void)closePanel {
  if (!self.isShowing) return;
  [self endDragQuietly];
  if (_keyMonitor) [NSEvent removeMonitor:_keyMonitor];
  _keyMonitor = nil;
  [self.parentWindow removeChildWindow:self];
  [self orderOut:nil];
  if (self.onClose) self.onClose();
}

// After the press, the plug-in's process gets only a few of the drag's events
// addressed to the panel, and the window server will not run a window drag
// from a forwarded press, so the rest arrive through event monitors. The panel
// goes where the cursor is, less the grab, never by adding up deltas, so
// events seen twice or out of order cannot push it astray.
- (void)beginDragAtScreenPoint:(NSPoint)point {
  // A drag whose release never arrived ends at the next press.
  [self endDragQuietly];
  _grab = NSMakePoint(point.x - NSMinX(self.frame), point.y - NSMinY(self.frame));
  _dragging = YES;
  __weak ICFloatingPanel *weakSelf = self;
  NSEventMask mask = NSEventMaskLeftMouseDragged | NSEventMaskLeftMouseUp;
  void (^handle)(NSEvent *) = ^(NSEvent *event) {
    if (event.type == NSEventTypeLeftMouseUp) [weakSelf endDrag];
    else [weakSelf dragToScreenPoint:ICCursorScreenPoint(event)];
  };
  _dragGlobalMonitor = [NSEvent addGlobalMonitorForEventsMatchingMask:mask handler:handle];
  _dragLocalMonitor = [NSEvent addLocalMonitorForEventsMatchingMask:mask
                                                            handler:^NSEvent *(NSEvent *event) {
                                                              handle(event);
                                                              return event;
                                                            }];
}

- (void)dragToScreenPoint:(NSPoint)point {
  if (!_dragging) return;
  [self setFrameOrigin:NSMakePoint(point.x - _grab.x, point.y - _grab.y)];
}

- (void)endDrag {
  if (!_dragging) return;
  [self endDragQuietly];
  if (self.onMoved) self.onMoved(NSMakePoint(NSMinX(self.frame), NSMaxY(self.frame)));
}

- (void)endDragQuietly {
  _dragging = NO;
  if (_dragGlobalMonitor) [NSEvent removeMonitor:_dragGlobalMonitor];
  if (_dragLocalMonitor) [NSEvent removeMonitor:_dragLocalMonitor];
  _dragGlobalMonitor = nil;
  _dragLocalMonitor = nil;
}

- (void)dealloc {
  [self endDragQuietly];
  if (_keyMonitor) [NSEvent removeMonitor:_keyMonitor];
}

@end
