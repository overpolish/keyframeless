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

enum { OSCPartNone = 0, OSCMaximumBoxes = 8 };

// A drag of a box's body or one of its handles. `press` is where the pointer
// went down and `point` where it is now, both in frame space; `modifiers` are
// the keys held now, so a subclass can change mode mid-drag.
typedef struct {
  NSInteger part;
  OSCHandle handle;
  CGPoint press;
  CGPoint point;
  CGSize frame;
  FxModifierKeys modifiers;
} OSCDrag;

// The FxPlug side of a plugin's on-screen control. It handles everything a
// control repeats: host API access, frame and canvas conversion, drawing each
// box and its handles with the shared look (OSCTokens.h) and margin, hit
// testing, the hover and drag states with their cursors, and one undo group
// per drag tick. A plugin subclasses it, lists its boxes and writes its
// parameters when one is dragged; it never handles host callbacks itself.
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
// press. Runs inside an undo group named by undoNameForDrag:. Returns whether
// anything was written. The default writes nothing.
- (BOOL)continueDrag:(OSCDrag)drag atTime:(CMTime)time;
- (NSString *)undoNameForDrag:(OSCDrag)drag;

#pragma mark Host geometry for subclasses

// Fetched again on every call: the host's API objects last only the callback
// they were fetched in (docs/host/on-screen-controls.md).
- (nullable id<FxOnScreenControlAPI_v4>)oscAPI;
- (CGSize)frameSize;
- (CGPoint)canvasFromFrame:(CGPoint)point frame:(CGSize)frame;
- (CGPoint)frameFromCanvas:(CGPoint)canvas frame:(CGSize)frame;
@end

NS_ASSUME_NONNULL_END
