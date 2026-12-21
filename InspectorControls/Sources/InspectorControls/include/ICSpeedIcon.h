/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#pragma once

#import <AppKit/AppKit.h>

NS_ASSUME_NONNULL_BEGIN

// The icons of Final Cut Pro's keyframe Speed menu, drawn to its measures:
// the move around a keyframe, a dot, as a curve; and, in the same style,
// moves Final Cut Pro has no icon for, arriving at the dot, and motion during
// a hold, leaving it.
typedef NS_ENUM(NSInteger, ICSpeedIcon) {
  // A sharp turn at the keyframe.
  ICSpeedIconLinear,
  // Slowing into the keyframe.
  ICSpeedIconEaseIn,
  // Leaving the keyframe slowly.
  ICSpeedIconEaseOut,
  // Slowing into it and leaving it slowly, a rounded top.
  ICSpeedIconEaseBoth,
  // Staying at the keyframe's value.
  ICSpeedIconHold,
  // Starting slowly and arriving fast.
  ICSpeedIconSlowStart,
  // Holding, then moving into the keyframe's value over the icon's last
  // third, last half or most of it, or jumping to it at once.
  ICSpeedIconQuick,
  ICSpeedIconMedium,
  ICSpeedIconSlow,
  ICSpeedIconCut,
  // Overshooting the keyframe's value and ringing into it.
  ICSpeedIconSpring,
  // Reaching the keyframe's value and rebounding from it, smaller each time.
  ICSpeedIconBounce,
  // Holding with a smooth wave, an even wiggle, or a handheld wander.
  ICSpeedIconWave,
  ICSpeedIconWiggle,
  ICSpeedIconHandheld,
};

// A 20-point template image of `icon`, which a menu tints as it does its text.
NSImage *ICSpeedIconImage(ICSpeedIcon icon);

// `title` led by `icon`, a template image, drawn up to 20 points in the dark
// appearance's text colour: for a menu a plug-in shows in Final Cut Pro, where
// item images do not reach the screen.
NSAttributedString *ICMenuIconTitle(NSImage *icon, NSString *title);

NS_ASSUME_NONNULL_END
