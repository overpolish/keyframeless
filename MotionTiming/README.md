# MotionTiming

A C library for keyframe timing and Added Motion. It has no dependency on Foundation, FxPlug, or UI code.

Each destination contains an arrival time, an incoming duration, an easing type, and a vector of values. The values move together. The evaluator holds the previous value until the transition begins, so a hold does not need an extra keyframe. Easing options are Smooth (smoothstep), Linear, Slow Start and Slow End (quadratic), which Final Cut Pro calls Ease Out from the keyframe before and Ease In into this one, Spring, which overshoots the destination and rings back, and Bounce, which reaches it, falls back and settles without passing it. Each eases at a strength: Normal is the curve as described, at Mirage's default strength for Spring and Bounce; Gentle leans towards a steady move; Strong takes Slow Start, Slow End and Smooth slightly past their ends, as Mirage's Back curves do, winding back before the start or overshooting the destination, and gives Spring more rings and Bounce higher rebounds.

A destination's Added Motion (Wave, Wiggle or Handheld) plays during the hold that follows it and hands over to the next transition through a Hermite blend, so the value keeps moving into the transition instead of stopping. It is timed in seconds from the arrival, so its pace does not depend on how long the hold is: at speed 1 Wave sways once a second, Wiggle mixes four quicker sines from 1.5 cycles a second, and Handheld five octaves from 0.4 cycles a second, each half as strong as the last. Its swing at its peak is `motionAmount` times the component's range, or its value when it has no range, and it fades in and out over a quarter second, or a quarter of a shorter hold. `motionSeed` sets its phases, each component's out of step with the others. Motion after the last destination needs a final destination at the end of the clip with the same values.

The caller supplies times in seconds and can sample in any order. The same inputs always produce the same result. Saving values, handling undo, and converting host time are the caller's responsibility. See [MotionTiming.h](Sources/MotionTiming/include/MotionTiming.h) for input requirements and behavior at keyframe boundaries.

## Build and test

From the repository root:

```sh
swift build --package-path MotionTiming
MotionTiming/Tests/run.sh
```

Tests run with AddressSanitizer and UndefinedBehaviorSanitizer. Plugins link the library as a static Swift package.
