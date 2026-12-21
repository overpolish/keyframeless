# Host behaviour

What Final Cut Pro, Motion and the FxPlug SDK actually do, as found while building the plugins. The SDK headers leave a lot unsaid and some of it is wrong in practice, so this is the place to check before relying on an assumption, and the place to record what you learn.

| Topic | Covers |
| --- | --- |
| [Coordinates](coordinates.md) | Pixel space, image and tile bounds, texture row order, reduced-resolution renders |
| [On-screen controls](on-screen-controls.md) | Canvas and object space, drawing into the viewer, writes and undo from a control, redraws |
| [Rendering](rendering.md) | Threads, plugin state, tiling, GPU selection, output formats |
| [Parameters](parameters.md) | Identifiers, string parameters, reading values, FCPXML import and export, keyframes, what Video Animation lists, hiding, renaming, flags |
| [Keyframe speed](keyframes.md) | What a custom parameter's keyframes offer, Final Cut Pro's Speed menu, its ease curves, speeds as keyframes are added and deleted |
| [Inspector](inspector.md) | Custom views, host actions from a view, polling, menus, hidden values |
| [Time](time.md) | Render time, timeline time, project start timecode, moving the playhead, where a title's keyframes sit, when a new keyframe counts |
| [Registration](registration.md) | PlugInKit, where plugins appear in Motion, Motion templates for Final Cut Pro |

## Recording a finding

Add a finding to the topic it belongs to, in the same change as the code that depends on it. Each entry states the behaviour in one or two sentences, then how it is known:

- **Verified** names what was observed, in which host and version, on which macOS, and when. An observation in the host, a reproduction, or a test against the real SDK counts.
- **From the SDK** cites the header that says so, for behaviour not yet checked in a host.
- **Unverified** marks an assumption the code currently relies on. Say what would confirm it.

When a later observation contradicts an entry, correct the entry rather than adding a second one, and say what changed. Keep entries about host behaviour; how our own code works belongs with that code.
