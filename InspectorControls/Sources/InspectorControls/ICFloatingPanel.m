/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

// Adapted from the archived KeyframelessKit's KKFloatingPanel.

#import "ICFloatingPanel.h"

#import "ICPanelShadowView.h"


#import "InspectorTokens.h"

static const CGFloat ICPanelCornerRadius = 12, ICPanelHeaderHeight = 36;
// Room around the panel for the shadow it draws itself, deepest below, where
// the shadow falls, enough for its blur and offset (ICPanelShadowView).
static const NSEdgeInsets ICPanelShadowInsets = {14, 20, 26, 20};

static NSRect ICPanelWindowFrame(NSRect panel) {
  return NSMakeRect(NSMinX(panel) - ICPanelShadowInsets.left, NSMinY(panel) - ICPanelShadowInsets.bottom,
                    NSWidth(panel) + ICPanelShadowInsets.left + ICPanelShadowInsets.right,
                    NSHeight(panel) + ICPanelShadowInsets.top + ICPanelShadowInsets.bottom);
}

static NSRect ICPanelRectInWindow(NSRect window) {
  return NSMakeRect(NSMinX(window) + ICPanelShadowInsets.left, NSMinY(window) + ICPanelShadowInsets.bottom,
                    MAX(0, NSWidth(window) - ICPanelShadowInsets.left - ICPanelShadowInsets.right),
                    MAX(0, NSHeight(window) - ICPanelShadowInsets.top - ICPanelShadowInsets.bottom));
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
- (BOOL)acceptsFirstMouse:(NSEvent *)__unused event {
  return YES;
}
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

// The window's whole area, the panel and the shadow around it. Clicks in the
// shadow find no view.
@interface ICPanelRootView : NSView
@end

@implementation ICPanelRootView
- (NSView *)hitTest:(NSPoint)point {
  NSPoint local = [self convertPoint:point fromView:self.superview];
  return NSPointInRect(local, ICPanelRectInWindow(self.bounds)) ? [super hitTest:point] : nil;
}
@end

@implementation ICFloatingPanel {
  NSView *_content, *_backing;
  ICPanelShadowView *_shadow;
  NSTextField *_titleLabel;
  NSPoint _grab;
  BOOL _dragging;
  id _dragLocalMonitor, _dragGlobalMonitor, _keyMonitor;
}

// Final Cut Pro draws some inspector rules in an overlay above its inspector
// window, which would show through a panel at the inspector's level.
static const NSWindowLevel ICFloatingPanelLevel = NSPopUpMenuWindowLevel - 1;

- (instancetype)initWithSize:(NSSize)size {
  if (!(self = [super initWithContentRect:ICPanelWindowFrame(NSMakeRect(0, 0, size.width, size.height))
                                styleMask:NSWindowStyleMaskBorderless | NSWindowStyleMaskNonactivatingPanel
                                  backing:NSBackingStoreBuffered
                                    defer:YES]))
    return nil;
  // The panel takes the keyboard only to type into a field. Clicks, drags and
  // the colour well leave it with the host, so its shortcuts and its own
  // windows keep working from the first click; a panel that took the keyboard
  // on every click left the host a click short each time the user went back
  // to it, and the first click on many of the panel's controls went to making
  // it key.
  self.becomesKeyOnlyIfNeeded = YES;
  // In the plug-in's process activation changes constantly, and a panel that
  // hid on each deactivation would also lose its link to the inspector.
  self.hidesOnDeactivate = NO;
  self.releasedWhenClosed = NO;
  self.level = ICFloatingPanelLevel;
  // The window server's shadow for this panel squares off at its bottom
  // corners in Final Cut Pro once the host is in front, whatever the panel
  // draws there and however often the shadow is rebuilt
  // (docs/host/inspector.md), so the panel draws its own.
  self.hasShadow = NO;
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
  self.contentView = [[ICPanelRootView alloc] initWithFrame:ICPanelWindowFrame(NSMakeRect(0, 0, size.width, size.height))];
  self.contentView.clipsToBounds = NO;
  _shadow = [[ICPanelShadowView alloc] initWithFrame:NSZeroRect];
  [self.contentView addSubview:_shadow];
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
    _backing = glass;
    [self.contentView addSubview:glass];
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
  _backing = effect;
  [self.contentView addSubview:effect];
}

- (NSRect)panelFrame {
  return ICPanelRectInWindow(self.frame);
}

- (void)setBodyHeight:(CGFloat)height {
  NSRect panel = self.panelFrame;
  CGFloat total = ceil(height) + ICPanelHeaderHeight;
  if (fabs(NSHeight(panel) - total) < 0.5) return;
  panel.origin.y += NSHeight(panel) - total;
  panel.size.height = total;
  [self setFrame:ICPanelWindowFrame(panel) display:self.visible];
  [self layOutContent];
}

- (void)layOutContent {
  NSRect panel = ICPanelRectInWindow(self.contentView.bounds);
  _shadow.frame = self.contentView.bounds;
  [_shadow shadePanel:panel cornerRadius:ICPanelCornerRadius];
  _backing.frame = panel;
  // Under glass the content is the glass's, which leaves its size to us.
  _content.frame = _backing.bounds;
  NSRect bounds = _content.bounds;
  CGFloat width = NSWidth(bounds), top = NSHeight(bounds);
  _headerView.frame = NSMakeRect(0, top - ICPanelHeaderHeight, width, ICPanelHeaderHeight);
  _closeButton.frame = NSMakeRect(width - 12 - 18, (ICPanelHeaderHeight - 18) / 2, 18, 18);
  _titleLabel.frame = NSMakeRect(14, (ICPanelHeaderHeight - 17) / 2, MAX(0, NSMinX(_closeButton.frame) - 22), 17);
  _bodyView.frame = NSMakeRect(0, 0, width, MAX(0, top - ICPanelHeaderHeight));
}

// Shown with orderFront, so opening leaves the host the keyboard; typing into
// a field makes the panel key (becomesKeyOnlyIfNeeded).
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

// AppKit gives a child window its parent's level when it is attached, and
// again when the parent is ordered, which Final Cut Pro does to the
// inspector's windows as the user works; it also sets a window to the normal
// level after a modal session. At the inspector's level the panel still
// shows, but the window server addresses clicks to it without a location, so
// they reach none of its controls. It never goes below its own level.
- (void)setLevel:(NSWindowLevel)level {
  [super setLevel:MAX(level, ICFloatingPanelLevel)];
}

- (BOOL)isShowing {
  return self.visible && self.parentWindow != nil;
}

- (void)showBesideRect:(NSRect)anchor ofWindow:(NSWindow *)parent rememberedTopLeft:(NSValue *)rememberedTopLeft {
  NSMutableArray<NSValue *> *visible = [NSMutableArray array];
  for (NSScreen *screen in NSScreen.screens) [visible addObject:[NSValue valueWithRect:screen.visibleFrame]];
  [self setFrame:ICPanelWindowFrame(ICFloatingPanelFrame(self.panelFrame.size, anchor, rememberedTopLeft, visible)) display:NO];
  if (self.parentWindow != parent) {
    [self.parentWindow removeChildWindow:self];
    [parent addChildWindow:self ordered:NSWindowAbove];
  }
  [self orderFront:nil];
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
  NSRect panel = self.panelFrame;
  _grab = NSMakePoint(point.x - NSMinX(panel), point.y - NSMinY(panel));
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
  [self setFrameOrigin:NSMakePoint(point.x - _grab.x - ICPanelShadowInsets.left, point.y - _grab.y - ICPanelShadowInsets.bottom)];
}

- (void)endDrag {
  if (!_dragging) return;
  [self endDragQuietly];
  NSRect panel = self.panelFrame;
  if (self.onMoved) self.onMoved(NSMakePoint(NSMinX(panel), NSMaxY(panel)));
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
