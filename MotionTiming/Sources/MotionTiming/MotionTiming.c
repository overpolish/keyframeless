/* SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0 */
#include "MotionTiming.h"
#include <math.h>

#ifndef M_PI
#define M_PI 3.14159265358979323846
#endif

static double mt_seed_hash(uint32_t seed, uint32_t index) {
    uint32_t v = seed * 2654435761u + index * 2246822519u;
    v ^= v >> 16; v *= 0x45d9f3bu; v ^= v >> 16;
    return (double)(v & 0xFFFF) / 65535.0;
}

// Each component sways out of step with the others, its phases drawn from the
// destination's seed and its index, so a seed gives the same motion on every
// evaluation and another seed a different one.
static uint32_t mt_component_seed(uint32_t seed, size_t component) {
    return seed ^ ((uint32_t)component * 0x9E3779B9u);
}

// The shape of the hold motion between -1 and 1, `seconds` into the hold, at
// rates in cycles per second scaled by `speed`. Wave is one sine at 1 cycle a
// second; Wiggle mixes four quicker ones, weighted towards the slowest; and
// Handheld five octaves from 0.4 cycles a second, each half the last, as a
// held camera drifts slowly and shakes a little. The seed sets each sine's
// phase and detunes Wiggle and Handheld slightly.
static double mt_motion_shape(MTAddedMotion motion, double seconds, double speed, uint32_t seed) {
    double turn = 2.0 * M_PI * seconds * speed;
    if (motion == MTAddedMotionWave) return sin(turn + mt_seed_hash(seed, 0) * 2.0 * M_PI);
    if (motion == MTAddedMotionWiggle) {
        static const double rates[4] = {1.5, 2.7, 5.2, 8.6}, weights[4] = {0.4, 0.3, 0.2, 0.1};
        double sum = 0.0;
        for (uint32_t k = 0; k < 4; ++k) {
            double detune = 1.0 + 0.2 * (mt_seed_hash(seed, k + 8) - 0.5);
            sum += weights[k] * sin(turn * rates[k] * detune + mt_seed_hash(seed, k) * 2.0 * M_PI);
        }
        return sum;
    }
    if (motion == MTAddedMotionHandheld) {
        double sum = 0.0, norm = 0.0, weight = 1.0;
        for (uint32_t k = 0; k < 5; ++k) {
            double detune = 1.0 + 0.06 * (mt_seed_hash(seed, k + 16) - 0.5);
            sum += weight * sin(turn * 0.4 * pow(2.0, k) * detune + mt_seed_hash(seed, k) * 2.0 * M_PI);
            norm += weight; weight *= 0.5;
        }
        return sum / norm;
    }
    return 0.0;
}

// Rises from nothing over the hold's first quarter second, or its first
// quarter when shorter, and falls the same way at its end, so the motion
// starts and stops still and keeps a steady strength between.
static double mt_motion_envelope(double seconds, double hold) {
    double fade = fmin(0.25, hold / 4.0);
    if (fade <= 0.0) return 0.0;
    double edge = fmax(0.0, fmin(1.0, fmin(seconds, hold - seconds) / fade));
    return edge * edge * (3.0 - 2.0 * edge);
}

// The swing's full size for a component: its range when it has one, else the
// size of its value, so a share of it means the same on any control.
static double mt_motion_scale(double value, const MTDestination *d, size_t component) {
    if (d->modulationMins && d->modulationMaxs && component < d->modulationRangeCount) {
        double range = d->modulationMaxs[component] - d->modulationMins[component];
        if (range > 0.0) return range;
    }
    return fabs(value);
}

static bool mt_motion_enabled(const MTDestination *d) {
    return d->addedMotion != MTAddedMotionNone && d->motionAmount > 0.0;
}

// Adapted from KKEasing's Elastic: (1-t)^decay brings value and speed to rest
// at the arrival through `rings` rings, 4.5 and 2.5 at its default intensity
// and frequency.
static double mt_spring(double t, MTEasingStrength strength) {
    if (t <= 0.0) return 0.0;
    if (t >= 1.0) return 1.0;
    double decay = strength == MTEasingStrengthGentle ? 6.0 : strength == MTEasingStrengthStrong ? 3.5 : 4.5;
    double rings = strength == MTEasingStrengthGentle ? 1.5 : strength == MTEasingStrengthStrong ? 3.5 : 2.5;
    return 1.0 - pow(1.0 - t, decay) * cos(2.0 * M_PI * rings * t);
}

// Adapted from KKEasing's Bounce: a fall, then rebounds each keeping
// `restitution` of the speed, 0.525 at its default intensity, timed as a
// ball's air time, the last settling on the destination with no speed.
static double mt_bounce(double t, MTEasingStrength strength) {
    enum { bounces = 6 };
    const double restitution = strength == MTEasingStrengthGentle ? 0.4 : strength == MTEasingStrengthStrong ? 0.65 : 0.525;
    if (t <= 0.0) return 0.0;
    if (t >= 1.0) return 1.0;
    double durations[bounces + 1] = {1.0}, total = 1.0;
    for (int i = 1; i <= bounces; ++i) total += durations[i] = 2.0 * pow(restitution, i);
    double start = 0.0;
    for (int i = 0; i <= bounces; ++i) {
        double length = durations[i] / total;
        if (t > start + length && i < bounces) { start += length; continue; }
        double local = (t - start) / length;
        if (i == 0) return local * local;
        double depth = pow(restitution, 2.0 * i);
        if (i == bounces) return 1.0 - depth * 8.0 * local * (1.0 - local) * (1.0 - local);
        return 1.0 - depth * 4.0 * local * (1.0 - local);
    }
    return 1.0;
}

// KKEasing's Back at a lighter swing than its default 1.70158: about 5% back
// before the start or past the end.
static const double mtBackSwing = 1.2;

static double mt_slow_start(double t, MTEasingStrength strength) {
    if (strength == MTEasingStrengthGentle) return pow(t, 1.5);
    // (s + 1)t - s written as t + s(t - 1), which is exactly 1 at t = 1, so the
    // move ends on its destination and a mirrored one starts on its origin.
    if (strength == MTEasingStrengthStrong) return t * t * (t + mtBackSwing * (t - 1.0));
    return t * t;
}

static double mt_smooth(double t, MTEasingStrength strength) {
    double smooth = t * t * (3.0 - 2.0 * t);
    if (strength == MTEasingStrengthGentle) return 0.5 * (t + smooth);
    if (strength != MTEasingStrengthStrong) return smooth;
    double swing = mtBackSwing * 1.525, u = 2.0 * t;
    if (u < 1.0) return u * u * ((swing + 1.0) * u - swing) / 2.0;
    u -= 2.0;
    return (u * u * ((swing + 1.0) * u + swing) + 2.0) / 2.0;
}

static double mt_base_progress(double t, MTEasing easing, MTEasingStrength strength) {
    switch (easing) {
        case MTEasingLinear: return t;
        case MTEasingSlowStart: return mt_slow_start(t, strength);
        case MTEasingSlowEnd: return 1.0 - mt_slow_start(1.0 - t, strength);
        case MTEasingSpring: return mt_spring(t, strength);
        case MTEasingBounce: return mt_bounce(t, strength);
        default: return mt_smooth(t, strength);
    }
}

static double mt_raw_component(const MTDestination *d, size_t count, size_t c, double seconds) {
    size_t next = 0;
    while (next < count && seconds >= d[next].arrival) ++next;
    if (next == 0) return d[0].values[c];
    if (next == count) return d[count - 1].values[c];
    const MTDestination *a = &d[next - 1], *b = &d[next];
    double span = b->arrival - a->arrival;
    double duration = fmin(b->duration, span);
    double start = b->arrival - duration;
    double hold = span-duration;
    double progress = duration > 0.0 ? mt_base_progress(fmax(0.0, fmin(1.0, (seconds - start) / duration)), b->easing, b->easingStrength) : 0.0;
    double value = (1.0 - progress) * a->values[c] + progress * b->values[c];
    if (mt_motion_enabled(a) && hold>0.0 && seconds<start) {
        double into = fmax(0.0, seconds - a->arrival);
        value += a->motionAmount * mt_motion_scale(a->values[c], a, c) *
                 mt_motion_shape(a->addedMotion, into, a->motionSpeed, mt_component_seed(a->motionSeed, c)) *
                 mt_motion_envelope(into, hold);
    }
    return value;
}

static double mt_hermite(const MTDestination *d, size_t count, size_t c,
                         double x, double boundary, double window,
                         double (*sample)(const MTDestination *, size_t, size_t, double)) {
    if (window <= 0.0 || x <= boundary - window || x >= boundary + window)
        return sample(d, count, c, x);
    double h = fmax(window * 0.05, 1.0e-5);
    double pB = sample(d, count, c, boundary);
    double mB = (sample(d,count,c,boundary+h)-sample(d,count,c,boundary-h))/(2.0*h);
    bool left = x < boundary;
    double lo = left ? boundary-window : boundary;
    double hi = left ? boundary : boundary+window;
    double p0 = left ? sample(d,count,c,lo) : pB;
    double p1 = left ? pB : sample(d,count,c,hi);
    double m0 = left ? (sample(d,count,c,lo+h)-sample(d,count,c,lo-h))/(2.0*h) : mB;
    double m1 = left ? mB : (sample(d,count,c,hi+h)-sample(d,count,c,hi-h))/(2.0*h);
    double u=(x-lo)/(hi-lo), u2=u*u, u3=u2*u;
    return (2*u3-3*u2+1)*p0 + (u3-2*u2+u)*m0*(hi-lo) +
           (-2*u3+3*u2)*p1 + (u3-u2)*m1*(hi-lo);
}

// Hermite blend adapted from KKEasing keypose joins. Keep the blend window
// clear of both keys so their authored values remain exact.
static double mt_transition_component(const MTDestination *d,size_t count,size_t c,double seconds) {
    for (size_t i=1;i<count;i++) {
        if (!mt_motion_enabled(&d[i-1])) continue;
        double span=d[i].arrival-d[i-1].arrival;
        double duration=fmin(d[i].duration,span), hold=span-duration;
        double window=0.42*fmin(hold,duration);
        double boundary=d[i].arrival-duration;
        if (window>0.0 && fabs(seconds-boundary)<window)
            return mt_hermite(d,count,c,seconds,boundary,window,mt_raw_component);
    }
    return mt_raw_component(d,count,c,seconds);
}

bool MTSample(const MTDestination *d, size_t count, size_t components,
              double seconds, double *output) {
    if (!d || !count || !components || !output || !isfinite(seconds)) return false;
    for (size_t i = 0; i < count; ++i) {
        if (!d[i].values || d[i].easing < MTEasingSmooth || d[i].easing > MTEasingBounce ||
            d[i].easingStrength < MTEasingStrengthNormal || d[i].easingStrength > MTEasingStrengthStrong || d[i].addedMotion < MTAddedMotionNone || d[i].addedMotion > MTAddedMotionHandheld || !isfinite(d[i].arrival) || d[i].arrival < 0 ||
            !isfinite(d[i].duration) || d[i].duration < 0 ||
            (i && d[i].arrival <= d[i-1].arrival)) return false;
        for (size_t c = 0; c < components; ++c)
            if (!isfinite(d[i].values[c])) return false;
        if ((d[i].modulationMins == NULL) != (d[i].modulationMaxs == NULL) ||
            (d[i].modulationRangeCount > 0 && (!d[i].modulationMins || !d[i].modulationMaxs))) return false;
        for (size_t c = 0; c < d[i].modulationRangeCount; ++c)
            if (!isfinite(d[i].modulationMins[c]) || !isfinite(d[i].modulationMaxs[c]) ||
                d[i].modulationMaxs[c] < d[i].modulationMins[c]) return false;
        if (d[i].addedMotion != MTAddedMotionNone &&
            (!isfinite(d[i].motionAmount) || d[i].motionAmount < 0.0 ||
             !isfinite(d[i].motionSpeed) || d[i].motionSpeed <= 0.0)) return false;
    }
    for (size_t c = 0; c < components; ++c) {
        output[c] = mt_transition_component(d, count, c, seconds);
        for (size_t i = 1; i + 1 < count; ++i) {
            double previousSpan=d[i].arrival-d[i-1].arrival;
            double nextSpan=d[i+1].arrival-d[i].arrival;
            double previousTransition=fmin(d[i].duration,previousSpan);
            double nextHold=nextSpan-fmin(d[i+1].duration,nextSpan);
            bool incomingHold=mt_motion_enabled(&d[i-1]) && previousTransition==0.0;
            bool outgoingHold=mt_motion_enabled(&d[i]) && nextHold>0.0;
            if (!incomingHold && !outgoingHold) continue;
            // Preserve explicit zero-duration cuts instead of rounding them.
            if (previousTransition==0.0 && d[i-1].values[c]!=d[i].values[c]) continue;
            // Blend only the adjacent phases, so an earlier hold cannot reshape
            // the whole incoming transition after its own handoff is complete.
            double left=previousTransition>0.0 ? previousTransition : previousSpan;
            double right=nextHold>0.0 ? nextHold : nextSpan;
            double w = 0.42 * fmin(left,right);
            if (fabs(seconds-d[i].arrival) < w) { output[c] = mt_hermite(d,count,c,seconds,d[i].arrival,w,mt_transition_component); break; }
        }
    }
    return true;
}
