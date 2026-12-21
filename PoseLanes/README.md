# PoseLanes

Keyframed values that a plugin keeps in its own custom parameters and moves itself, with each move's timing stored in the keyframe it arrives at. It depends on `MotionTiming` for sampling, `InspectorControls` for the keyframe glyph's shapes, and the FxPlug SDK headers; it never links FxPlug.

A keyframe's value is a `KFPose` (`KFPose.h`): a keypose, the values the user set there, and the transition into it, an easing and a duration in seconds, with the Added Motion that plays during the hold after it (`KFPoseTiming`). The host's timeline shows only keyposes, and moving or stretching keyframes there keeps every transition's length, as the length is stored rather than read from where keyframes sit.

Slots (`KFSlots.h`) hold the keyframes of controls a plugin defines at run time, such as a template's shader uniforms:

- The plugin registers a pool once with `KFRegisterSlotTable`: a hidden string listing the claimed slots, such as `31=1:uColor`, and the custom parameters that serve as slots, registered hidden and published in its Motion template.
- `KFSlotControl` describes a control: its key, the name its slot shows, its component count, whether it is a switch, which changes at a keypose with no transition, and optionally each component's range.
- `KFSlotKey` keys a control at a time. The first keyframe claims a free slot, named and shown so it has its own entry in the host's timeline; a value on a keypose keeps its timing; a new keypose eases in over half a second with Smooth easing. `KFSlotChangeKeypose` rewrites a keypose at its own time, as a menu choice does, and `KFSlotDeleteKeypose` removes one.
- The lane writes keyframes only when asked. The host undoes each keyframe write as a step of its own, outside the plugin's undo group, so a lane that answered changes in the host's timeline with writes of its own would fight undo.
- Listing keyframes from the inspector can stall the host, so the renderer calls `KFSlotsRecordKeyframes`, which lists each claimed slot's keyframes with their poses, and everything else reads that record. A record begun within a second of the lane's last write is ignored, as the host shows new keyframes a little late.
- `KFSlotSample` evaluates a slot at a time through MotionTiming, holding before the first keypose. Added Motion plays during the hold after a keypose, the last one's until the clip's last frame, read from the host's timing on the media clock keyframes sit on.
- `KFSlotLostKeyframes` and `KFSlotRelease` free a slot whose keyframes were all removed, and `KFSlotsFollow` hides slots whose controls the plugin no longer offers, keeping their keyframes, and shows and names the rest.

The keypose menu (`KFKeyposeMenu.h`) is the same wherever a keypose is shown. Every choice in it keeps the menu open and shows at once: each item is drawn by an `ICMenuToggleView`, its checkmark and enabled state following the keypose as it changes, so In and Out can both be set, and Randomize pressed again and again, in one visit. A click outside closes it.

- **In**: the curve, Smooth, Linear, Slow Start, Slow End, Spring or Bounce, and the length, Quick (0.25 s), Medium (0.5 s), Slow (1 s) or Cut, named without their seconds. A length set some other way shows as Custom, with its seconds. A curve chosen on a cut takes the medium length. In is greyed out on a lane's first keypose and on a switch.
- **Out**: the Added Motion during the hold after the keypose, None, Wave, Wiggle or Handheld, with its Amount, Subtle, Medium or Strong, a swing of 2, 5 or 10% of the control's range (`KFMotionShare` at Medium), and its Speed, Slow, Medium or Fast, half, once or twice MotionTiming's pace; and **Randomize**, which gives the motion new phases, a different seed each press. Amount, Speed and Randomize are greyed out without motion. A switch has no Out.
- Each curve, length and motion shows its icon (`ICSpeedIcon.h`), drawn by its item's view: Final Cut Pro's Linear, Ease In for Slow End, Ease Both for Smooth and Hold for None, and icons in the same style for the rest.
- Each choice comes back as an undo name, Set In, Set Out or Randomize Out, and a change to the keypose, which the plugin applies with `KFSlotChangeKeypose` from the main queue while the menu stays open (docs/host/inspector.md).
- `KFKeyposeEdges` gives a keypose's diamond halves (`ICKeyframeEdge`): a point before the first keypose and for Linear, round for the slowing curves, the spring's and bounce's own shapes, square for a cut or a switch; square for a plain hold, and wave, wiggle or handheld edges for motion.

Slot state lives per effect instance in memory, keyed by the API manager, so it costs no host traffic and is rebuilt from the first record after a project opens.

## Tests

```sh
PoseLanes/Tests/run.sh
```

Against a host double that keeps custom parameters' keyframes as the host does (`Tests/SlotHost.m`), `SlotTests` checks that poses keep their values and timing through saving and that damaged ones read as empty; keying, a value on a keypose keeping its timing and a switch's keypose changing at once; sampling through MotionTiming, switches included; keyposes moved or stretched in the host's timeline keeping their transitions; changing a keypose at its own time in one write; the last keypose's motion playing until the clip's last frame; deleting; a record taken just after a write being ignored; and freeing and following slots. `SlotTests` also checks that a keypose's amount sizes its motion by the control's range and its seed sets the phases. `MenuTests` checks that the menu offers In and Out where they apply with the keypose's settings checked and icons shown, that each choice changes only its own setting and is named for its undo step, that every choice keeps the menu open and the menu follows it, its checkmarks moving and Amount, Speed and Randomize lighting up with motion, that Randomize draws a new seed each press and the same one each time that press's change is applied, and the diamond halves for every setting. Both run with AddressSanitizer and UndefinedBehaviorSanitizer and needs the FxPlug SDK at `/Library/Developer/SDKs/FxPlug.sdk`.
