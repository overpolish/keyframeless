# PoseLanes

Keyframed values that a plugin keeps in its own custom parameters and moves itself, with each move's timing stored in the keyframe it arrives at. It depends on `MotionTiming` for sampling and on the FxPlug SDK headers; it never links FxPlug.

A keyframe's value is a `KFPose` (`KFPose.h`): a keypose, the values the user set there, and the transition into it, an easing and a duration in seconds, with the Added Motion that plays during the hold after it (`KFPoseTiming`). The host's timeline shows only keyposes, and moving or stretching keyframes there keeps every transition's length, as the length is stored rather than read from where keyframes sit.

Slots (`KFSlots.h`) hold the keyframes of controls a plugin defines at run time, such as a template's shader uniforms:

- The plugin registers a pool once with `KFRegisterSlotTable`: a hidden string listing the claimed slots, such as `31=1:uColor`, and the custom parameters that serve as slots, registered hidden and published in its Motion template.
- `KFSlotControl` describes a control: its key, the name its slot shows, its component count, whether it is a switch, which changes at a keypose with no transition, and optionally each component's range.
- `KFSlotKey` keys a control at a time. The first keyframe claims a free slot, named and shown so it has its own entry in the host's timeline; a value on a keypose keeps its timing; a new keypose eases in over half a second with Smooth easing. `KFSlotDeleteKeypose` removes one.
- The lane writes keyframes only when asked. The host undoes each keyframe write as a step of its own, outside the plugin's undo group, so a lane that answered changes in the host's timeline with writes of its own would fight undo.
- Listing keyframes from the inspector can stall the host, so the renderer calls `KFSlotsRecordKeyframes`, which lists each claimed slot's keyframes with their poses, and everything else reads that record. A record begun within a second of the lane's last write is ignored, as the host shows new keyframes a little late.
- `KFSlotSample` evaluates a slot at a time through MotionTiming, holding before the first keypose and after the last.
- `KFSlotLostKeyframes` and `KFSlotRelease` free a slot whose keyframes were all removed, and `KFSlotsFollow` hides slots whose controls the plugin no longer offers, keeping their keyframes, and shows and names the rest.

Slot state lives per effect instance in memory, keyed by the API manager, so it costs no host traffic and is rebuilt from the first record after a project opens.

## Tests

```sh
PoseLanes/Tests/run.sh
```

Against a host double that keeps custom parameters' keyframes as the host does (`Tests/SlotHost.m`), the suite checks that poses keep their values and timing through saving and that damaged ones read as empty; keying, a value on a keypose keeping its timing and a switch's keypose changing at once; sampling through MotionTiming, switches included; keyposes moved or stretched in the host's timeline keeping their transitions; deleting; a record taken just after a write being ignored; and freeing and following slots. It runs with AddressSanitizer and UndefinedBehaviorSanitizer and needs the FxPlug SDK at `/Library/Developer/SDKs/FxPlug.sdk`.
