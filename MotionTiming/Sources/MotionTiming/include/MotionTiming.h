/* SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0 */
#ifndef MOTION_TIMING_H
#define MOTION_TIMING_H
#include <stdbool.h>
#include <stddef.h>
#include <stdint.h>
#ifdef __cplusplus
extern "C" {
#endif

// How a value moves into its destination. Slow Start and Slow End begin and
// end the move slowly, as Final Cut Pro's Ease Out from the keyframe before
// and Ease In into this one do; Smooth does both. Spring and Bounce arrive
// past or short of the destination and settle on it by the arrival: Spring
// overshoots and rings, Bounce falls and rebounds without passing it.
typedef enum {
    MTEasingSmooth = 0,
    MTEasingLinear,
    MTEasingSlowStart,
    MTEasingSlowEnd,
    MTEasingSpring,
    MTEasingBounce
} MTEasing;
// How strongly a curve eases. Gentle leans towards a steady move and Normal
// is each curve as it is; Strong takes Slow Start, Slow End and Smooth past
// their ends, winding back before the start and overshooting the
// destination slightly, and gives Spring more rings and Bounce higher
// rebounds.
typedef enum {
    MTEasingStrengthNormal = 0,
    MTEasingStrengthGentle,
    MTEasingStrengthStrong
} MTEasingStrength;
typedef enum {
    MTAddedMotionNone = 0,
    MTAddedMotionWave,
    MTAddedMotionWiggle,
    MTAddedMotionHandheld
} MTAddedMotion;

/// All components of a destination share arrival and transition duration.
/// Times are seconds on the caller's clip-relative clock, never frame indices.
/// The first destination is the initial state; its duration is ignored.
typedef struct {
    double arrival;
    double duration;
    const double *values;
    MTEasing easing;
    MTAddedMotion addedMotion; // Motion during the hold after this destination.
    const double *modulationMins; // Optional per-component range for the motion's size.
    const double *modulationMaxs;
    size_t modulationRangeCount;
    // With added motion: the swing at its peak as a share of the component's
    // range, or of its value without one, finite and nonnegative; a multiplier
    // on the motion's rates in cycles per second, finite and positive; and the
    // seed its phases come from.
    double motionAmount;
    double motionSpeed;
    uint32_t motionSeed;
    MTEasingStrength easingStrength; // How strongly `easing` eases; Normal when zeroed.
} MTDestination;

/// Holds the preceding destination until arrival-duration, then smoothly
/// transitions. Durations longer than the gap are capped to that gap; zero
/// duration cuts at arrival. Before/after the sequence, endpoint values hold.
/// Destinations must have finite, nonnegative times/durations, strictly
/// increasing arrivals, and componentCount finite values each. Returns false
/// for invalid input and leaves output untouched. No allocation or host state.
/// Added motion runs during the hold after its destination, timed in seconds
/// from the arrival so its pace does not depend on the hold's length; Wave
/// sways once a second at speed 1. It fades in and out over a quarter second,
/// or a quarter of a shorter hold, with a 0.42-span Hermite handoff into the
/// plain transition. Available-time transitions have no hold and no added motion.
/// Joins touching motion pass through each key exactly; zero-duration cuts stay exact.
/// Optional modulation ranges have modulationRangeCount entries in both arrays
/// and give the motion its size.
/// Output must not overlap the input values.
bool MTSample(const MTDestination *destinations, size_t count,
              size_t componentCount, double seconds, double *output);
#ifdef __cplusplus
}
#endif
#endif
