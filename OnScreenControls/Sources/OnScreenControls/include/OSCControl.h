/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#pragma once

#import <FxPlug/FxPlugSDK.h>

NS_ASSUME_NONNULL_BEGIN

// Frame space is the layer's own pixels: origin at its bottom-left corner, y
// up, as wide and high as the host's object. Object space, which the host
// converts to the canvas, is the same frame normalized to 0...1.

// A box a control draws around content, in frame space, and the part number
// the host reports for it. Part numbers start at 1; 0 means no part.
typedef struct {
  CGRect rect;
  NSInteger part;
} OSCBox;

enum { OSCPartNone = 0, OSCMaximumBoxes = 8 };

// The FxPlug side of a plugin's on-screen control. It handles everything a
// control repeats: host API access, frame and canvas conversion, drawing each
// box with the shared look (OSCTokens.h) and its margin, hit testing, the
// hover and drag states with their cursors, and one undo group per drag
// tick. A plugin subclasses it, lists its boxes and writes its parameters
// when one is dragged; it never handles host callbacks itself.
@interface OSCControl : NSObject <FxOnScreenControl_v4>
- (instancetype)initWithAPIManager:(id<PROAPIAccessing>)apiManager;
@property(nonatomic, weak, readonly) id<PROAPIAccessing> apiManager;

#pragma mark For subclasses to override

// The boxes around content at `time`, in frame space without the margin,
// which the control adds on screen. Writes at most `capacity` and returns how
// many. The default has none.
- (NSUInteger)boxes:(OSCBox *)boxes capacity:(NSUInteger)capacity atTime:(CMTime)time;
// A press on `part` starts a drag: capture what the drag moves from. NO
// declines it. The default declines.
- (BOOL)beginDragOfPart:(NSInteger)part atTime:(CMTime)time;
// The pointer is `delta` frame pixels from where the drag began: write the
// parameters for that. Runs inside an undo group named by undoNameForPart:.
// Returns whether anything was written. The default writes nothing.
- (BOOL)dragPart:(NSInteger)part by:(CGPoint)delta frame:(CGSize)frame atTime:(CMTime)time;
- (NSString *)undoNameForPart:(NSInteger)part;

#pragma mark Host geometry for subclasses

// Fetched again on every call: the host's API objects last only the callback
// they were fetched in (docs/host/on-screen-controls.md).
- (nullable id<FxOnScreenControlAPI_v4>)oscAPI;
- (CGSize)frameSize;
- (CGPoint)canvasFromFrame:(CGPoint)point frame:(CGSize)frame;
- (CGPoint)frameFromCanvas:(CGPoint)canvas frame:(CGSize)frame;
@end

NS_ASSUME_NONNULL_END
