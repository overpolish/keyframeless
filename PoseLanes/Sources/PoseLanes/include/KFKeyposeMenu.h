/* SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0 */
#pragma once
#import <AppKit/AppKit.h>
@import InspectorControls;
#import "KFPose.h"

NS_ASSUME_NONNULL_BEGIN

// Transition lengths the menu offers, in seconds. Medium is the length a new
// keypose takes.
extern const double KFTransitionQuick, KFTransitionMedium, KFTransitionSlow;

// A choice from the menu: the name of its undo step and how it changes the
// keypose, applied to the keypose as the host then holds it
// (KFSlotChangeKeypose). Called while the menu is still open, from the
// ViewBridge button callback, so the caller applies it from the main queue
// (docs/host/inspector.md).
typedef void (^KFKeyposeMenuChoice)(NSString *undoName, KFPose *_Nullable (^change)(KFPose *keypose));

// A keypose's menu: In, the type of move, Cut, which changes the value at the
// keypose, or a curve, and its length, greyed out on a
// lane's first keypose, which nothing moves into, and on a switch's; and Out,
// the Added Motion during the hold after it with its amount and speed and
// Randomize, which gives it other phases, left out for a switch. Each choice
// keeps the menu open and shows at once, so several can be made in one
// visit; the menu closes on a click outside it. The caller adds its own items,
// such as Delete Keyframe. Items enable themselves, so the menu does not
// auto-enable them.
NSMenu *KFKeyposeMenu(KFPose *keypose, BOOL first, BOOL isSwitch, KFKeyposeMenuChoice onChoice);

// The halves of a keypose's diamond: how the value arrives, a point for a
// steady move or none before the first keypose, round for a slowing curve,
// a spring's bulge, a bounce's steps, or square for a cut; and how it holds,
// square, or waving, wiggling or wandering with Added Motion.
void KFKeyposeEdges(KFPose *keypose, BOOL first, BOOL isSwitch, ICKeyframeEdge *arrival, ICKeyframeEdge *departure);

NS_ASSUME_NONNULL_END
