/* SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0 */
#include "MotionTiming.h"
#include <assert.h>
#include <math.h>
#include <stdio.h>
#include <string.h>
#pragma clang diagnostic ignored "-Wmissing-field-initializers"

static void assertVector(const double *actual, const double *expected, size_t count) {
    for (size_t i = 0; i < count; ++i) assert(fabs(actual[i] - expected[i]) < 1e-9);
}

static void testEndpointsAndHolds(void) {
    double first[] = {0, 50}, second[] = {100, 100}, third[] = {200, 150};
    MTDestination d[] = {{0, 0, first, MTEasingSmooth}, {4, 1.2, second, MTEasingSmooth}, {8, 1, third, MTEasingSmooth}};
    double out[2];
    assert(MTSample(d, 3, 2, -1, out)); assertVector(out, first, 2);
    assert(MTSample(d, 3, 2, 2.8, out)); assertVector(out, first, 2);
    assert(MTSample(d, 3, 2, 4, out)); assertVector(out, second, 2);
    assert(MTSample(d, 3, 2, 7, out)); assertVector(out, second, 2);
    assert(MTSample(d, 3, 2, 8, out)); assertVector(out, third, 2);
    assert(MTSample(d, 3, 2, 20, out)); assertVector(out, third, 2);
}

static void testIncomingDurationAndSmoothstep(void) {
    double a[] = {0}, b[] = {100};
    MTDestination d[] = {{0, 99, a, MTEasingSmooth}, {10, 4, b, MTEasingSmooth}};
    double out[1];
    // The destination owns the incoming transition duration; the first duration is ignored.
    assert(MTSample(d, 2, 1, 5, out) && out[0] == 0);
    assert(MTSample(d, 2, 1, 8, out) && fabs(out[0] - 50) < 1e-9);
    // At non-midpoint t=.25, smoothstep progress is .15625.
    assert(MTSample(d, 2, 1, 7, out) && fabs(out[0] - 15.625) < 1e-9);
    assert(MTSample(d, 2, 1, 10, out) && out[0] == 100);
}

static void testZeroDurationAndGapClamping(void) {
    double a[] = {0}, b[] = {100}, c[] = {200};
    MTDestination zero[] = {{0, 7, a, MTEasingSmooth}, {5, 0, b, MTEasingSmooth}};
    MTDestination longDuration[] = {{0, 7, a, MTEasingSmooth}, {5, 20, b, MTEasingSmooth}, {10, 1, c, MTEasingSmooth}};
    double out[1];
    assert(MTSample(zero, 2, 1, 4.999999, out) && out[0] == 0);
    assert(MTSample(zero, 2, 1, 5, out) && out[0] == 100);
    // A duration longer than the available gap is capped to the gap.
    assert(MTSample(longDuration, 3, 1, 2.5, out) && fabs(out[0] - 50) < 1e-9);
    assert(MTSample(longDuration, 3, 1, 0, out) && out[0] == 0);
    assert(MTSample(longDuration, 3, 1, 5, out) && out[0] == 100);
}

static void testMultiComponentAndStatelessSampling(void) {
    double a[] = {0, 10, 100}, b[] = {100, 20, 200}, c[] = {200, 30, 300};
    MTDestination d[] = {{0, 2, a, MTEasingSmooth}, {4, 2, b, MTEasingSmooth}, {8, 2, c, MTEasingSmooth}};
    double expected[] = {50, 15, 150}, out[3], repeat[3];
    assert(MTSample(d, 3, 3, 3, out)); assertVector(out, expected, 3);
    // Sampling is independent of call history and direction.
    assert(MTSample(d, 3, 3, 7, repeat));
    assert(MTSample(d, 3, 3, 3, out)); assertVector(out, expected, 3);
    assert(MTSample(d, 3, 3, -2, out)); assertVector(out, a, 3);
    assert(MTSample(d, 3, 3, 100, out)); assertVector(out, c, 3);
}

static void testDeterministicGeneratedInvariants(void) {
    double values[6][4]; MTDestination d[6]; memset(d, 0, sizeof(d));
    for (size_t i = 0; i < 6; ++i) {
        d[i].arrival = (double)i * 3; d[i].duration = 1.5 + (double)(i % 3);
        for (size_t c = 0; c < 4; ++c) values[i][c] = (double)(i * 100 + c * 7);
        d[i].values = values[i]; d[i].easing = MTEasingSmooth;
    }
    for (size_t sample = 0; sample <= 60; ++sample) {
        double out[4]; assert(MTSample(d, 6, 4, (double)sample / 2, out));
        for (size_t c = 0; c < 4; ++c) {
            assert(isfinite(out[c]));
            assert(out[c] >= values[0][c] && out[c] <= values[5][c]);
        }
    }
}

static void testInvalidInputsLeaveOutputUntouched(void) {
    double a[] = {1}, b[] = {2}, out[] = {42};
    MTDestination valid[] = {{0, 1, a, MTEasingSmooth}, {2, 1, b, MTEasingSmooth}}, invalid;
    assert(!MTSample(NULL, 0, 1, 0, out) && out[0] == 42);
    assert(!MTSample(valid, 2, 0, 0, out) && out[0] == 42);
    assert(!MTSample(valid, 2, 1, NAN, out) && out[0] == 42);
    assert(!MTSample(valid, 2, 1, INFINITY, out) && out[0] == 42);
    assert(!MTSample(valid, 2, 1, 0, NULL));
    invalid = valid[0]; invalid.values = NULL;
    assert(!MTSample(&invalid, 1, 1, 0, out) && out[0] == 42);
    invalid = valid[0]; invalid.arrival = NAN;
    assert(!MTSample(&invalid, 1, 1, 0, out) && out[0] == 42);
    invalid = valid[0]; invalid.arrival = INFINITY;
    assert(!MTSample(&invalid, 1, 1, 0, out) && out[0] == 42);
    invalid = valid[0]; invalid.duration = NAN;
    assert(!MTSample(&invalid, 1, 1, 0, out) && out[0] == 42);
    invalid = valid[0]; invalid.duration = INFINITY;
    assert(!MTSample(&invalid, 1, 1, 0, out) && out[0] == 42);
    double nanValue[] = {NAN}; invalid = valid[0]; invalid.values = nanValue;
    assert(!MTSample(&invalid, 1, 1, 0, out) && out[0] == 42);
    invalid = valid[0]; invalid.arrival = -1;
    assert(!MTSample(&invalid, 1, 1, 0, out) && out[0] == 42);
    MTDestination unordered[] = {{0, 1, a, MTEasingSmooth}, {0, 1, b, MTEasingSmooth}};
    assert(!MTSample(unordered, 2, 1, 0, out) && out[0] == 42);
    unordered[1].arrival = -1;
    assert(!MTSample(unordered, 2, 1, 0, out) && out[0] == 42);
}

static void testEasingTypes(void) {
    double a[] = {0,100}, b[] = {100,200}, out[2];
    MTDestination d[] = {{0,0,a,MTEasingSlowEnd}, {4,2,b,MTEasingSmooth}};
    double expected[] = {15.625,25,6.25,43.75};
    for (int e=0; e<=3; ++e) {
        d[1].easing = (MTEasing)e;
        assert(MTSample(d,2,2,2.5,out));
        assert(fabs(out[0]-expected[e])<1e-9 && fabs(out[1]-100-expected[e])<1e-9);
        assert(MTSample(d,2,2,1,out) && out[0]==0);
        assert(MTSample(d,2,2,4,out) && out[0]==100);
    }
    d[1].easing = (MTEasing)99; out[0] = 123;
    assert(!MTSample(d,2,2,2.5,out) && out[0]==123);
}

// Spring passes the destination and rings back; Bounce reaches it, falls
// back and never passes it. Both start from the held value and come to rest
// exactly on the destination at its arrival.
static void testSpringAndBounce(void) {
    double a[] = {0}, b[] = {100}, out[1];
    MTDestination d[] = {{0, 0, a, MTEasingSmooth}, {4, 2, b, MTEasingSpring}};
    double highest = 0;
    for (int i = 0; i <= 2000; ++i) {
        assert(MTSample(d, 2, 1, 2 + i * 0.001, out));
        highest = fmax(highest, out[0]);
    }
    assert(highest > 105);
    assert(MTSample(d, 2, 1, 2, out) && out[0] == 0);
    assert(MTSample(d, 2, 1, 4, out) && out[0] == 100);
    assert(MTSample(d, 2, 1, 4 - 1e-4, out) && fabs(out[0] - 100) < 1e-6);

    d[1].easing = MTEasingBounce;
    bool reached = false, fellBack = false;
    for (int i = 0; i <= 2000; ++i) {
        assert(MTSample(d, 2, 1, 2 + i * 0.001, out));
        assert(out[0] <= 100 + 1e-9);
        if (out[0] > 99.5 && i < 1900) reached = true;
        else if (reached && out[0] < 95) fellBack = true;
    }
    assert(reached && fellBack);
    assert(MTSample(d, 2, 1, 4, out) && out[0] == 100);
    assert(MTSample(d, 2, 1, 4 - 1e-4, out) && fabs(out[0] - 100) < 1e-3);
}

// The furthest a move of 0 to 100 over seconds 2 to 4 reaches below 0 and
// above 100, sampled finely.
static void reach(MTEasing easing, MTEasingStrength strength, double *below, double *above) {
    double a[] = {0}, b[] = {100}, out[1];
    MTDestination d[] = {{.arrival = 0, .values = a}, {.arrival = 4, .duration = 2, .values = b, .easing = easing, .easingStrength = strength}};
    *below = 0; *above = 100;
    for (int i = 0; i <= 2000; ++i) {
        assert(MTSample(d, 2, 1, 2 + i * 0.001, out));
        *below = fmin(*below, out[0]);
        *above = fmax(*above, out[0]);
    }
    assert(MTSample(d, 2, 1, 2, out) && out[0] == 0);
    assert(MTSample(d, 2, 1, 4, out) && fabs(out[0] - 100) < 1e-9);
}

// Gentle eases less than Normal, nearer a steady move; Strong winds back
// before Slow Start, overshoots after Slow End and does both for Smooth, and
// rings and rebounds Spring and Bounce more, while Normal keeps each curve as
// it was.
static void testEasingStrengths(void) {
    double a[] = {0}, b[] = {100}, out[1];
    MTEasing eases[] = {MTEasingSmooth, MTEasingSlowStart, MTEasingSlowEnd};
    for (int e = 0; e < 3; ++e) {
        double gentle[1], normal[1];
        MTDestination d[] = {{.arrival = 0, .values = a}, {.arrival = 4, .duration = 2, .values = b, .easing = eases[e]}};
        assert(MTSample(d, 2, 1, 2.6, normal));
        d[1].easingStrength = MTEasingStrengthGentle;
        assert(MTSample(d, 2, 1, 2.6, gentle));
        assert(fabs(gentle[0] - 30) < fabs(normal[0] - 30));
        double below, above;
        reach(eases[e], MTEasingStrengthNormal, &below, &above);
        assert(below >= -1e-9 && above <= 100 + 1e-9);
        reach(eases[e], MTEasingStrengthStrong, &below, &above);
        assert((eases[e] == MTEasingSlowEnd || below < -2) && (eases[e] == MTEasingSlowStart || above > 102));
        assert(below > -8 && above < 108);
    }
    double gentle, normal, strong, below;
    reach(MTEasingSpring, MTEasingStrengthGentle, &below, &gentle);
    reach(MTEasingSpring, MTEasingStrengthNormal, &below, &normal);
    reach(MTEasingSpring, MTEasingStrengthStrong, &below, &strong);
    assert(gentle < normal && normal < strong);
    // More strength rings more: the move crosses its destination more often.
    int crossings[3] = {0};
    for (int s = 0; s < 3; ++s) {
        MTDestination d[] = {{.arrival = 0, .values = a}, {.arrival = 4, .duration = 2, .values = b, .easing = MTEasingSpring, .easingStrength = (MTEasingStrength)s}};
        double previous = 0;
        // Sampled off the grid the crossings fall on, so none lands exactly
        // on the destination.
        for (int i = 1; i < 2000; ++i) {
            assert(MTSample(d, 2, 1, 2 + (i + 0.37) * 0.001, out));
            if ((out[0] - 100) * (previous - 100) < 0) ++crossings[s];
            previous = out[0];
        }
    }
    assert(crossings[MTEasingStrengthGentle] < crossings[MTEasingStrengthNormal] && crossings[MTEasingStrengthNormal] < crossings[MTEasingStrengthStrong]);
    // Bounce: the deepest fall back after first reaching the destination.
    double falls[3];
    for (int s = 0; s < 3; ++s) {
        MTDestination d[] = {{.arrival = 0, .values = a}, {.arrival = 4, .duration = 2, .values = b, .easing = MTEasingBounce, .easingStrength = (MTEasingStrength)s}};
        bool reached = false;
        falls[s] = 100;
        for (int i = 0; i <= 2000; ++i) {
            assert(MTSample(d, 2, 1, 2 + i * 0.001, out));
            if (out[0] > 99.9) reached = true;
            else if (reached) falls[s] = fmin(falls[s], out[0]);
        }
    }
    assert(falls[MTEasingStrengthStrong] < falls[MTEasingStrengthNormal] && falls[MTEasingStrengthNormal] < falls[MTEasingStrengthGentle]);
    MTDestination bad[] = {{.arrival = 0, .values = a}, {.arrival = 4, .duration = 2, .values = b, .easingStrength = (MTEasingStrength)7}};
    out[0] = 5;
    assert(!MTSample(bad, 2, 1, 3, out) && out[0] == 5);
}

int main(void) {
    testEasingTypes();
    testSpringAndBounce();
    testEasingStrengths();
    testEndpointsAndHolds(); testIncomingDurationAndSmoothstep();
    testZeroDurationAndGapClamping(); testMultiComponentAndStatelessSampling();
    testDeterministicGeneratedInvariants(); testInvalidInputsLeaveOutputUntouched();
    puts("MotionTiming: timing tests passed");
}
