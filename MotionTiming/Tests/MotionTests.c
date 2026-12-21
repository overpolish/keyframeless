/* SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0 */
// Added Motion: its hold and handoff into the transition, its pace in seconds,
// its size, fades and seeds, and the validation of its settings.
#include "MotionTiming.h"
#include <assert.h>
#include <math.h>
#include <stdio.h>
#pragma clang diagnostic ignored "-Wmissing-field-initializers"

static void assertVector(const double *actual, const double *expected, size_t count) {
    for (size_t i = 0; i < count; ++i) assert(fabs(actual[i] - expected[i]) < 1e-9);
}

static void testAddedMotion(void) {
    double a[] = {0.0, 0.0}, b[] = {100.0, 0.0}, c[] = {200.0, 50.0};
    double mins[] = {-100.0, -100.0}, maxs[] = {100.0, 100.0};
    MTDestination d[] = {
        {0, 1, a, MTEasingSmooth, MTAddedMotionWave, mins, maxs, 2, 0.05, 1.0, 0},
        {4, 1, b, MTEasingSmooth, MTAddedMotionNone, mins, maxs, 2},
        {8, 1, c, MTEasingSmooth, MTAddedMotionNone, mins, maxs, 2}
    };
    double out[2];
    // The outgoing owner modulates the hold and hands off to the transition.
    assert(MTSample(d, 3, 2, 0, out) && out[0] == 0 && out[1] == 0);
    assert(MTSample(d, 3, 2, 1.1, out));
    assert(fabs(out[0]) > 1e-6); // wave is visible during the hold
    // The next pose remains exact, and a None interval preserves ordinary timing.
    assert(MTSample(d, 3, 2, 4, out) && out[0] == 100 && out[1] == 0);
    assert(MTSample(d, 3, 2, 7.5, out) && fabs(out[0] - 150.0) < 1e-9);
    // Every built-in effect is finite and lands exactly on the keypose.
    for (int motion = MTAddedMotionWave; motion <= MTAddedMotionHandheld; ++motion) {
        d[0].addedMotion = (MTAddedMotion)motion;
        for (int i = 0; i <= 20; ++i) {
            assert(MTSample(d, 3, 2, i * 0.2, out));
            assert(isfinite(out[0]) && isfinite(out[1]));
        }
        assert(MTSample(d, 3, 2, 4, out) && out[0] == 100 && out[1] == 0);
        double forward[2], backward[2];
        assert(MTSample(d, 3, 2, 1.1, forward));
        assert(MTSample(d, 3, 2, 3.25, backward));
        assert(MTSample(d, 3, 2, 1.1, out));
        assertVector(out, forward, 2);
        assert(MTSample(d, 3, 2, 3.25, out));
        assertVector(out, backward, 2);
    }
    d[0].addedMotion = (MTAddedMotion)99; out[0] = 7;
    assert(!MTSample(d, 3, 2, 1, out) && out[0] == 7);
}

// Wave's sign changes between `from` and `to` seconds, sampled finely.
static int waveCrossings(const MTDestination *d, size_t count, double from, double to) {
    double previous[1], out[1];
    int crossings = 0;
    assert(MTSample(d, count, 1, from, previous));
    for (double t = from + 0.001; t <= to; t += 0.001) {
        assert(MTSample(d, count, 1, t, out));
        if ((out[0] - 50.0) * (previous[0] - 50.0) < 0) ++crossings;
        previous[0] = out[0];
    }
    return crossings;
}

// The largest swing from `centre` between `from` and `to` seconds.
static double peakSwing(const MTDestination *d, size_t count, double centre, double from, double to) {
    double out[1], peak = 0.0;
    for (double t = from; t <= to; t += 0.001) {
        assert(MTSample(d, count, 1, t, out));
        peak = fmax(peak, fabs(out[0] - centre));
    }
    return peak;
}

// Motion keeps its pace in seconds whatever the hold's length, Wave once a
// second at speed 1 and twice at 2; at its peak it swings by its amount's
// share of the range, or of the value without one; and it fades in and out
// over a quarter second, or a quarter of a short hold.
static void testMotionRunsInSeconds(void) {
    double mid[] = {50.0}, low[] = {0.0}, big[] = {200.0}, mins[] = {0.0}, maxs[] = {100.0}, out[1];
    MTDestination shortHold[] = {
        {.arrival = 0, .values = mid, .addedMotion = MTAddedMotionWave, .modulationMins = mins, .modulationMaxs = maxs,
         .modulationRangeCount = 1, .motionAmount = 0.05, .motionSpeed = 1.0},
        {.arrival = 10, .duration = 1, .values = low}};
    MTDestination longHold[2] = {shortHold[0], shortHold[1]};
    longHold[1].arrival = 40;
    int crossings = waveCrossings(shortHold, 2, 2.0, 6.0);
    assert(crossings >= 7 && crossings <= 9 && waveCrossings(longHold, 2, 2.0, 6.0) == crossings);
    double peak = peakSwing(shortHold, 2, 50.0, 1.0, 8.0);
    assert(peak > 4.95 && peak <= 5.0 + 1e-9);
    shortHold[0].motionSpeed = 2.0;
    crossings = waveCrossings(shortHold, 2, 2.0, 6.0);
    assert(crossings >= 15 && crossings <= 17);
    shortHold[0].motionSpeed = 1.0;
    // Fading in: still at the arrival, under the eased share a tenth in.
    assert(MTSample(shortHold, 2, 1, 0, out) && out[0] == 50.0);
    assert(peakSwing(shortHold, 2, 50.0, 0.0, 0.1) <= 5.0 * 0.352 + 1e-6);
    assert(peakSwing(shortHold, 2, 50.0, 0.3, 1.3) > 4.9);
    // A 0.4 second hold fades over a tenth of a second.
    MTDestination brief[2] = {shortHold[0], shortHold[1]};
    brief[1].arrival = 0.4; brief[1].duration = 0;
    assert(peakSwing(brief, 2, 50.0, 0.0, 0.025) <= 5.0 * 0.16 + 1e-6);
    // No range: a share of the value.
    MTDestination unranged[] = {
        {.arrival = 0, .values = big, .addedMotion = MTAddedMotionWave, .motionAmount = 0.05, .motionSpeed = 1.0},
        {.arrival = 10, .duration = 1, .values = low}};
    peak = peakSwing(unranged, 2, 200.0, 1.0, 8.0);
    assert(peak > 9.9 && peak <= 10.0 + 1e-9);
}

// A seed gives the same motion every time and another seed a different one;
// components sway out of step; amount and speed must be usable when there is
// motion, and invalid input leaves the output untouched.
static void testMotionSeedsAndValidation(void) {
    double values[] = {50, 50, 50}, low[] = {0, 0, 0}, mins[] = {0, 0, 0}, maxs[] = {100, 100, 100};
    double out[3], repeat[3];
    MTDestination d[] = {
        {.arrival = 0, .values = values, .modulationMins = mins, .modulationMaxs = maxs, .modulationRangeCount = 3,
         .motionAmount = 0.05, .motionSpeed = 1.0, .motionSeed = 17},
        {.arrival = 6, .duration = 1, .values = low}};
    for (int type = MTAddedMotionWave; type <= MTAddedMotionHandheld; type++) {
        d[0].addedMotion = (MTAddedMotion)type;
        assert(MTSample(d, 2, 3, 1.73, out));
        assert(MTSample(d, 2, 3, 1.73, repeat)); assertVector(out, repeat, 3);
        assert(fabs(out[0] - out[1]) > 1e-6 && fabs(out[1] - out[2]) > 1e-6);
        d[0].motionSeed = 18;
        assert(MTSample(d, 2, 3, 1.73, repeat)); assert(fabs(out[0] - repeat[0]) > 1e-6);
        d[0].motionSeed = 17;
    }
    d[0].motionAmount = 0;
    assert(MTSample(d, 2, 3, 1.73, out)); assertVector(out, values, 3);
    double held[3] = {73, 73, 73};
    d[0].motionAmount = NAN;
    assert(!MTSample(d, 2, 3, 1.73, held) && held[0] == 73);
    d[0].motionAmount = -1;
    assert(!MTSample(d, 2, 3, 1.73, held) && held[0] == 73);
    d[0].motionAmount = 0.05; d[0].motionSpeed = 0;
    assert(!MTSample(d, 2, 3, 1.73, held) && held[0] == 73);
    d[0].motionSpeed = INFINITY;
    assert(!MTSample(d, 2, 3, 1.73, held) && held[0] == 73);
    // Without motion, amount and speed are not read.
    d[0].addedMotion = MTAddedMotionNone;
    assert(MTSample(d, 2, 3, 1.73, out)); assertVector(out, values, 3);
}

static void testAddedMotionTransitionContinuity(void) {
    double cases[][2]={{0,100},{100,0},{-100,100},{100,200}};
    double mins[]={-100,-100},maxs[]={100,100};
    for (int motion=MTAddedMotionWave;motion<=MTAddedMotionHandheld;motion++)
    for (int easing=MTEasingSmooth;easing<=MTEasingBounce;easing++)
    for (size_t scenario=0;scenario<4;scenario++) {
        double a[]={cases[scenario][0],cases[scenario][0]},b[]={cases[scenario][1],cases[scenario][1]};
        MTDestination d[]={
            {.arrival=0,.values=a,.addedMotion=(MTAddedMotion)motion,.modulationMins=mins,.modulationMaxs=maxs,.modulationRangeCount=2,.motionAmount=0.05,.motionSpeed=1},
            {.arrival=4,.duration=1.2,.values=b,.easing=(MTEasing)easing}
        };
        double left[2],middle[2],right[2],epsilon=1e-6;
        assert(MTSample(d,2,2,2.8-epsilon,left));
        assert(MTSample(d,2,2,2.8,middle));
        assert(MTSample(d,2,2,2.8+epsilon,right));
        for (size_t c=0;c<2;c++) {
            assert(fabs(right[c]-left[c])<0.01);
            double incoming=(middle[c]-left[c])/epsilon,outgoing=(right[c]-middle[c])/epsilon;
            assert(fabs(incoming-outgoing)<0.05);
        }
        // The old zero threshold triggered just AFTER the transition started.
        assert(MTSample(d,2,2,2.8001,right));
        for (size_t c=0;c<2;c++) assert(fabs(right[c]-middle[c])<0.1);
        assert(MTSample(d,2,2,0,left)); assertVector(left,a,2);
        assert(MTSample(d,2,2,4,right)); assertVector(right,b,2);
        MTDestination plain[2]={d[0],d[1]}; plain[0].addedMotion=MTAddedMotionNone;
        // Beyond the handoff window, every transition sample equals plain easing.
        for (int i=0;i<=100;i++) {
            double t=3.31+0.69*i/100;
            assert(MTSample(d,2,2,t,left) && MTSample(plain,2,2,t,right));
            assertVector(left,right,2);
        }
        // Available-time transitions have no hold in which to add motion.
        d[1].duration=4; plain[1].duration=4;
        for (int i=0;i<=100;i++) {
            assert(MTSample(d,2,2,i*0.04,left) && MTSample(plain,2,2,i*0.04,right));
            assertVector(left,right,2);
        }
        d[1].duration=1.2;
        // Dense samples also catch fallback jumps during zero-crossing moves.
        assert(MTSample(d,2,2,0,left));
        for (int i=1;i<=40000;i++) {
            assert(MTSample(d,2,2,i*0.0001,right));
            for (size_t c=0;c<2;c++) assert(fabs(right[c]-left[c])<1.0);
            left[0]=right[0];left[1]=right[1];
        }
    }
}

int main(void) {
    testAddedMotion();
    testAddedMotionTransitionContinuity();
    testMotionRunsInSeconds();
    testMotionSeedsAndValidation();
    puts("MotionTiming: Added Motion tests passed");
}
