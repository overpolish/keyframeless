/* SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0 */
#pragma once
#import <AppKit/AppKit.h>
#import "KFSlots.h"

NS_ASSUME_NONNULL_BEGIN

static const CGFloat KFTimingStripHeight = 18;

// One lane's timing across the clip, to scale, drawn as Mirage's timelines
// draw a lane: each of its values as one continuous line, sampled as the lane
// moves (KFKeyposeSampler) and scaled to the values it reaches, so a move
// fills the strip's height whatever its size and shows its curve, a hold lies flat and Added Motion
// sways on it, the last keypose's until the clip ends. A transition that
// changes the value is drawn in the warning yellow, a hold, with any motion
// on it, in the host's accent, and before the first keypose and after the
// last in grey; given
// `componentColors`, each value takes its own colour, as a colour's red, green
// and blue do. The keyposes sit on it as keyframe glyphs, amber on the
// playhead, which is a line in the inspector's label grey.
//
// A click on a keypose seeks to it and a press elsewhere scrubs; dragging a
// keypose moves it, keeping its transition's length, past its neighbours if
// need be; dragging the start of a ramp sets the transition's length. Times
// land on frames, and with Command held snap to the playhead, keyposes, ramp
// starts and `snapTimes` near the pointer. A right click or Control-click on a
// keypose opens `keyposeMenu`. The strip shows a drag while it lasts and
// reports it when the mouse is released; what it does is the owner's.
//
// Times are seconds on the clock keyframes sit on.
@interface KFTimingStrip : NSView
@property(nonatomic, copy) NSArray<KFKeypose *> *keyposes;
// The clip's span, the length of its frames, and the playhead.
@property(nonatomic) double clipStart, clipEnd, frameDuration, playhead;
// The control the lane animates: its values, their range, and whether it is
// a switch, which changes at its keyposes with no ramps or motion.
@property(nonatomic, nullable) KFSlotControl *control;
// A colour for each value drawn, which draws only that many, such as a
// colour's red, green and blue without its alpha.
@property(nonatomic, copy, nullable) NSArray<NSColor *> *componentColors;
// Other times a Command-drag snaps to, such as other lanes' keyposes.
@property(nonatomic, copy) NSArray<NSNumber *> *snapTimes;
@property(nonatomic, copy, nullable) void (^onSeek)(double seconds);
@property(nonatomic, copy, nullable) void (^onMove)(double from, double to);
@property(nonatomic, copy, nullable) void (^onLength)(double keypose, double seconds);
@property(nonatomic, copy, nullable) NSMenu *_Nullable (^keyposeMenu)(NSUInteger index);
// Where `seconds` falls across the strip, and back.
- (CGFloat)xForTime:(double)seconds;
- (double)timeForX:(CGFloat)x;
// The keypose drawn at `point`, or -1.
- (NSInteger)keyposeAtPoint:(NSPoint)point;
// The keypose whose ramp starts at `point`, or -1.
- (NSInteger)rampStartAtPoint:(NSPoint)point;
// The keypose whose ramp start the pointer is over, drawn lit, or -1, and the
// cursor shown at `point`: the host's keyframe cursor over a keypose, its
// cursor for dragging an edge over a ramp start, which a keypose over it
// takes first, and nil elsewhere.
@property(nonatomic, readonly) NSInteger hoverRamp;
- (nullable NSCursor *)cursorAtPoint:(NSPoint)point;
// Where the transition into keypose `index` starts, or its own time for the
// first and on a switch.
- (double)rampStartOf:(NSUInteger)index;
@end

NS_ASSUME_NONNULL_END
