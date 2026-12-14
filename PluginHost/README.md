# PluginHost

The FxPlug side of a plugin's own inspector views, with no knowledge of any plugin's parameters. It holds what every custom view needs from the host and the registration shapes for the parameters behind them. Host behaviour it relies on is recorded in [inspector](../docs/host/inspector.md).

- `KFHostAction` runs a view's reads and writes inside a host action: `KFInHostAction` with the host's current time, and `KFHostEdit` with the writes in one named undo group. Both close everything they open, even when the body throws, and do nothing when the host offers no action API or no numeric time. `KFPerformHostCommand` asks the host to run one of its commands, such as Undo or play and pause, through `FxCommandAPI_v2` in a host action once the current event is handled, for a plug-in window that has the keyboard and so keeps the host's shortcuts from the host.
- `KFInspectorClock` refreshes every registered view of a plugin instance from one host action every 0.1 s, because the host does not report parameter changes made elsewhere, such as Undo. Registrations are weak, and the timer runs only while views are registered.
- `KFParameters` registers a full-width custom view that saves nothing (`KFAddCustomView`), a keyframed custom parameter drawn by a full-width view of the plugin's own, unnamed so the host keeps its keyframe controls on the view's line (`KFAddCustomUIParameter`), and the hidden values a custom view edits: a string (`KFAddHiddenString`), as Text's font, and a whole number in a range (`KFAddHiddenInt`), as Text's alignment and anchor.

Views themselves come from [InspectorControls](../InspectorControls/README.md); PluginHost binds nothing to AppKit controls. The package imports the FxPlug SDK's headers but never links FxPlug; the plugin carries the framework.

## Tests

```sh
PluginHost/Tests/run.sh
```

Runs against `Tests/TestHost.m`, a host double with the action and undo APIs. `HostTests.m` covers the action and undo nesting, closing on a throwing body, a host without an action or undo API or without a numeric time, and the flags each registration uses. `ClockTests.m` covers one action per tick for every view, the timer stopping when idle, weak registrations and a host without an action API.
