/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#pragma once

#import <FxPlug/FxPlugSDK.h>

#import "OSCHandle.h"

NS_ASSUME_NONNULL_BEGIN

// Frame space is the layer's own pixels: origin at its bottom-left corner, y
// up, as wide and high as the host's object. Object space, which the host
// converts to the canvas, is the same frame normalized to 0...1.

// A box a control draws around content, in frame space, the part number it
// stands for, and the handles it shows. Part numbers start at 1; 0 means no
// part.
typedef struct {
  CGRect rect;
  NSInteger part;
  OSCHandles handles;
} OSCBox;

enum { OSCPartNone = 0, OSCMaximumBoxes = 8, OSCMaximumMarks = 32 };

// A drag of a box's body or one of its handles. `press` is where the pointer
// went down and `point` where it is now, both in frame space; `modifiers` are
// the keys held now, so a subclass can change mode mid-drag. `clickCount` is
// 2 for the second press of a double-click on the same target, 3 for a
// triple, and 1 otherwise; the host reports none, so the control counts them.
typedef struct {
  NSInteger part;
  OSCHandle handle;
  CGPoint press;
  CGPoint point;
  CGSize frame;
  FxModifierKeys modifiers;
  NSInteger clickCount;
} OSCDrag;

// What a mark shows while content is edited in place.
typedef NS_ENUM(NSInteger, OSCMarkKind) {
  // A selected span, filled in the selection colour.
  OSCMarkSelection,
  // The insertion point: a bar from the rect's bottom to its top at its
  // left edge, drawn OSCCaretWidth wide on screen whatever the rect's width.
  OSCMarkCaret,
};

// A mark in frame space, drawn over the boxes and handles.
typedef struct {
  CGRect rect;
  OSCMarkKind kind;
} OSCMark;

// The FxPlug side of a plugin's on-screen control. It handles everything a
// control repeats: host API access, frame and canvas conversion, drawing each
// box and its handles with the shared look (OSCTokens.h) and margin, hit
// testing, click counting, the hover and drag states with their cursors, one
// undo group per drag tick, and keys for editing in place. A plugin
// subclasses it, lists its boxes and writes its parameters; it never handles
// host callbacks itself.
@interface OSCControl : NSObject <FxOnScreenControl_v4>
- (instancetype)initWithAPIManager:(id<PROAPIAccessing>)apiManager;
@property(nonatomic, weak, readonly) id<PROAPIAccessing> apiManager;

#pragma mark For subclasses to override

// The boxes around content at `time`, in frame space without the margin,
// which the control adds on screen. Writes at most `capacity` and returns how
// many. The default has none.
- (NSUInteger)boxes:(OSCBox *)boxes capacity:(NSUInteger)capacity atTime:(CMTime)time;
// A press on a box or handle starts a drag: capture what the drag changes
// from. NO declines it. The default declines.
- (BOOL)beginDrag:(OSCDrag)drag atTime:(CMTime)time;
// The pointer moved: write the parameters for `drag`, measured from the
// press. Runs inside an undo group named by undoNameForDrag:, when that names
// one. Returns whether the control changed, so the host redraws it. The
// default changes nothing.
- (BOOL)continueDrag:(OSCDrag)drag atTime:(CMTime)time;
// Nil for a drag that writes nothing, such as one that only selects.
- (nullable NSString *)undoNameForDrag:(OSCDrag)drag;
// The marks to draw at `time`, in frame space. Writes at most `capacity` and
// returns how many. The default has none.
- (NSUInteger)marks:(OSCMark *)marks capacity:(NSUInteger)capacity atTime:(CMTime)time;
// Whether the control takes presses anywhere on the canvas, as one editing in
// place does so a press away from its content can end the edit. The host
// passes a control only presses its hit test claims, so without this a press
// outside the boxes never reaches it. The default is NO.
- (BOOL)capturesPressesAtTime:(CMTime)time;
// A press landed on none of the boxes. It reaches the control only while
// capturesPressesAtTime: is YES, and the host then does not act on it.
// Returns whether the control changed. The default does nothing.
- (BOOL)pressedOutsideAtTime:(CMTime)time;
// A key reached the control: `key` is the event's first character (AppKit's
// function-key codes for arrows), and only some keys arrive at all
// (docs/host/on-screen-controls.md). Returning YES claims it, so the host
// does not act on it, and redraws the control. The default claims nothing.
- (BOOL)keyDown:(unichar)key modifiers:(FxModifierKeys)modifiers atTime:(CMTime)time;
// The cursor over a box's body, and while it is pressed. The default is an
// open hand, closed while pressed; a control editing in place shows an I-beam.
- (NSCursor *)cursorForBodyOfPart:(NSInteger)part pressed:(BOOL)pressed;

#pragma mark For subclasses to call

// Runs `edit` inside one undo group named `name`, for writes outside a drag,
// such as a key's. Returns what `edit` returns.
- (BOOL)inUndoGroup:(NSString *)name edit:(BOOL (^)(void))edit;

#pragma mark Host geometry for subclasses

// Fetched again on every call: the host's API objects last only the callback
// they were fetched in (docs/host/on-screen-controls.md).
- (nullable id<FxOnScreenControlAPI_v4>)oscAPI;
// The frame the control's geometry is laid out in: the object's size. A
// subclass whose render lays out in another size overrides it.
- (CGSize)frameSize;
- (CGPoint)canvasFromFrame:(CGPoint)point frame:(CGSize)frame;
- (CGPoint)frameFromCanvas:(CGPoint)canvas frame:(CGSize)frame;
@end

NS_ASSUME_NONNULL_END
