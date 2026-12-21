# PoseLanes

Keyframed values that a plugin keeps in its own custom parameters and moves itself, with each move's timing stored in the keyframe it arrives at. It depends on `MotionTiming` for sampling and on the FxPlug SDK headers; it never links FxPlug.

A keyframe's value is a `KFPose` (`KFPose.h`). A keypose is a value the user set, with the transition into it: an easing, a duration and the Added Motion that plays during the hold after it (`KFPoseTiming`). The start of each transition is a keyframe of its own, placed the transition's duration before its keypose, so the transition can be retimed in the host's timeline. A start names its keypose by identifier and holds the value before it.

Slots (`KFSlots.h`) hold the keyframes of controls a plugin defines at run time, such as a template's shader uniforms:

- The plugin registers a pool once with `KFRegisterSlotTable`: a hidden string listing the claimed slots, such as `31=1:uColor`, and the custom parameters that serve as slots, registered hidden and published in its Motion template.
- `KFSlotControl` describes a control: its key, the name its slot shows, its component count, whether it is a switch, which changes at a keypose with no transition, and optionally each component's range.
- `KFSlotKey` keys a control at a time. The first keyframe claims a free slot, named and shown so it has its own entry in the host's timeline; a value on a keypose keeps its timing; a new keypose eases in over half a second with Smooth easing, and the slot's starts are placed again, writing only the keyframes that change. `KFSlotDeleteKeypose` takes a keypose's start with it.
- Listing keyframes from the inspector can stall the host, so the renderer calls `KFSlotsRecordKeyframes`, which lists each claimed slot's keyframes with their poses, and everything else reads that record. A record begun within a second of the lane's last write is ignored, as the host shows new keyframes a little late.
- `KFSlotSample` evaluates a slot at a time through MotionTiming, holding before the first keypose and after the last.
- `KFSlotsReconcile` follows edits made in the host's timeline once the mouse is up. The host undoes each keyframe removal as a step of its own, so an undo passes through half-undone keyframes; the lane remembers, in order, the keyframes each of its edits passes through on the host's side, and keyframes one step either side of where a slot is are taken as an undo or redo, with nothing written, so undo and redo are never fought. A moved keypose keeps its transition and its start moves with it; a moved start sets the transition's duration; a deleted start makes the transition a cut; a deleted keypose takes its start with it; keyframes all stretched by one ratio, as trimming a title stretches them, keep every transition's duration. The host has no call for moving a keyframe, so a start moves by being deleted and added again.
- `KFSlotLostKeyframes` and `KFSlotRelease` free a slot whose keyframes were all removed, and `KFSlotsFollow` hides slots whose controls the plugin no longer offers, keeping their keyframes, and shows and names the rest.

Slot state lives per effect instance in memory, keyed by the API manager, so it costs no host traffic and is rebuilt from the first record after a project opens.

## Tests

```sh
PoseLanes/Tests/run.sh
```

Against a host double that keeps custom parameters' keyframes as the host does (`Tests/SlotHost.m`), the suite checks that poses keep their values, timing and identity through saving and that damaged ones read as empty; keying, with starts placed, skipped where keyposes are close and kept on later edits; sampling through MotionTiming, switches included; deleting keyposes; following moved keyposes, moved and deleted starts, stretches and deleted keyposes from the record; and freeing and following slots. It runs with AddressSanitizer and UndefinedBehaviorSanitizer and needs the FxPlug SDK at `/Library/Developer/SDKs/FxPlug.sdk`.
