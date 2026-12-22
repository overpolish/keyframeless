# Inspector

How a plugin's own views behave in the Final Cut Pro and Motion inspectors.

## Custom views

A parameter registered with `kFxParameterFlag_CUSTOM_UI` gets its inspector view from the plugin's `-createViewForParameterID:` (`FxCustomParameterViewHost_v2`). With `kFxParameterFlag_USE_FULL_VIEW_WIDTH` the view spans the whole row, so it draws its own label in the inspector's label column. The host still decodes the parameter's value through `-classesForCustomParameterID:`, even when the view never stores one.

From the SDK: `FxCustomParameterViewHost.h`, `FxTypes.h`. Verified: MagicMove's rows and panels in FCP 12.3 and Motion 6.3 on macOS 26.5.1, through `KFAddCustomUIParameter` and `KFAddCustomUIPanel` in `PluginHost` on the `magicmove-next` branch.

## Custom views lay out in -layout

A custom view that places its parts only in `setFrameSize:` is never laid out in Final Cut Pro's inspector: Text's Style row showed its label and button piled at its left edge. The inspector sizes the view with constraints, which set the frame without `setFrameSize:`, so rows place their parts in `-layout` as well and report a row's height as their intrinsic size (`ICFormRow`, `ICFontRow`).

Verified: FCP 13.0 on macOS 27.2.1 (2026-12-13), the Style row laid out only in `setFrameSize:` was not laid out. That constraints are the cause is inferred: a test sizing the row with constraints reproduces it (`FloatingPanelTests.m`). Unverified: that the row now lays out in FCP.

## Reads and writes need a host action

A custom view runs outside any host callback, so it must open an action with `FxCustomParameterActionAPI_v4` `-startAction:` before reading or writing a parameter, close it with `-endAction:`, and take the time from `-currentTime` inside it. Writes inside an undo group made in the same action are one step in the host's Undo.

From the SDK: `FxCustomParameterActionAPI`. Verified: MagicMove in FCP and Motion on macOS 26; `KFInHostAction` and `KFHostEdit` in `PluginHost` follow the same pattern.

## Views have to poll

The host does not tell a view when a parameter it shows changes elsewhere, through Undo, another selection or the playhead. A view reads its values on a timer inside a host action; `KFInspectorClock` refreshes every view of an instance from one action every 0.1 s, and only while views are on screen. Opening an action inside AppKit's menu tracking loop is avoided by running the timer in the default run loop mode.

Verified: MagicMove in FCP and Motion on macOS 26 (`KFInspectorClock` on the `magicmove-next` branch).

## Pop-up menus can write from their action

A pop-up button's action is delivered once its menu has closed, so writing the parameter straight from the action works; MagicMove's timing editor did so from `ICPopUpButton`. A context menu item is delivered during tracking and has to defer its host work to the main run loop instead.

Verified: MagicMove's timing editor in FCP and Motion on macOS 26.

A context menu item drawn by a view (`ICMenuToggleView`) keeps the menu open when clicked, and its action arrives as a ViewBridge button callback. Work sent from it to the main dispatch queue runs while the menu is still open, as that queue is served in the tracking loop, so a host action there writes the parameter and the viewer shows it behind the menu; the item then shows its new state. A run-loop block in the default mode would wait for the menu to close instead. Text's keypose menu applies In and Out this way (`KFKeyposeMenu.h`).

Verified: MagicMove's property menu in FCP on macOS 26, whose Link with items stayed open and linked keyposes one after another (`KFNativePropertyMenu.m` on the `magicmove-next` branch). Unverified: Text's keypose menu in FCP 13.0, and an item view's drawn icon showing there.

## Hidden strings edited by a custom view

Text stores its font as a hidden string parameter (`kFxParameterFlag_HIDDEN`) edited through a custom view that saves nothing (`kFxParameterFlag_DONT_SAVE`), because a font menu crashes FCPXML in FCP 13.0 (parameters.md).

Verified: FCP 13.0 on macOS 27.2.1 (2026-12-11) exports FCPXML with a font picked this way, without crashing; as with Text, the string is not written. Verified: FCP 13.0 on macOS 27.2.1 (2026-12-11), with a template that does not publish the hidden parameter. A hand-written FCPXML setting `Font Name` (ID 7, `value="Courier-Bold"`) imported, the title drew in Courier Bold, the Font row showed Courier and Bold, and the value was still there after reopening the library.

Text's alignment and anchor are hidden whole numbers (`kFxParameterFlag_HIDDEN` int sliders) edited the same way. Verified: FCP 13.0 on macOS 27.2.1 (2026-12-11); a hand-written FCPXML setting Alignment (ID 10) and Anchor (ID 11) to 2, with Line Spacing and Tracking, imported as right-aligned, bottom-anchored text.

## Segmented controls for switches

A segmented control in "select any" mode, used as a row of independent switches, draws badly in Final Cut Pro's inspector: two selected segments are divided by a line in the system accent (blue), not the host's, and its bezel reaches about 4 pt past the right edge of a push button whose frame ends on the same line, though AppKit reports no alignment insets for either. Text's Animate row uses push-on-push-off push buttons instead, made like the Style row's (`ICMakeInspectorButton`), so the two line up.

A push button's `bezelColor` tints it whatever its state, so a push-on-push-off switch given the host's accent looks on while off. `ICInspectorButton` sets the colour only while the button is on, after a click as well as when the plug-in sets the state.

Verified: FCP 13.0 on macOS 27.2.1 (2026-12-14), Text's Animate row as a separated segmented control beside the Style row's push button, measured by the maintainer; and as push buttons with the accent always set, which wrote their parameters and stayed lit when off. Logged clicks in the middle of each switch reached that switch, so hit testing matches what is drawn. Unverified: that the switches now darken when off and line up with the Style button.

## The host's accent

Final Cut Pro marks a chosen control in its own accent, `#5B5BEA` in sRGB, whatever accent the user picked for macOS. A plugin's view that should match it sets that colour itself (`ICInspectorTokens.accentMatchingHost`). AppKit lightens a selected `NSSegmentedControl` segment's bezel as it draws it: `#5B5CE9` came out as `#6061EA` offscreen in dark appearance and was seen as `#5F60EA` in FCP, so the segment's bezel colour is `#5557EA`, which draws as `#5A5BEA` (`selectedSegmentBezelColor`).

Verified: FCP 13.0 on macOS 27.2.1 (2026-12-11), FCP's accent and the alignment row's chosen segment read with a colour picker by the maintainer; the lightening and the compensating colour measured by rendering the control offscreen (`ChoiceRowTests.m`).

## Remote windows

`FxRemoteWindowAPI`'s `remoteWindowOfSize:reply:`, asked for inside a host action from a custom view's button, opens a window titled with the plug-in's name and hands back a parent view for the plug-in's own AppKit views. The views run in the plug-in's process: buttons, sliders, pop-ups and text fields work, and an `NSTimer` on the main run loop fires, so a window can animate a preview of its own. Writes from the window need a host action like any custom view's, and `KFHostEdit` makes each one an undo step that FCP's Undo takes back. A window opened from a plug-in process that has since been killed and restarted does not open again until the host relaunches. Unverified: whether `NSColorPanel` opens from such a window, so the Creator edits colours as hex.

Verified: FCP 13.0 on macOS 27.2.1 (2026-12-11), with Text's Creator: opened from the Template row, a Play timer animating the preview at 30 frames a second, Apply to Clip and Save as Template writing the clip, and two Undos taking back Animate In and the applied template in turn. Also used throughout the original Keyframeless (`Legacy/KeyframelessKit/KeyframelessKit/Plugin/KKPlugin+CustomViews.m`).

The plug-in's views in such a window read and write `NSPasteboard.generalPasteboard`, the one other apps use, and a text view in one takes Command-C, V, X, A and Z only when it handles them in `performKeyEquivalent:` itself, as the host's menus do not reach it. Text's code editor does both, for its Copy Schema and Copy Code buttons and for pasting a whole style back.

Unverified for Text: from Mirage's Copy Schema button and code editor paste (`Legacy/KeyframelessKit/KeyframelessKit/Views/Controls/CodeEditor/KKCodeEditorView+Sections.m` and `KKCodeEditorSubviews.m`), which shipped in Final Cut Pro. Check by pressing Copy Schema in the Creator and pasting into another app, then copying a reply and pressing Command-V in the code editor.

## Floating panels

A plug-in's inspector view can open its own borderless `NSPanel` as a child window of the inspector's window, as Text's Style row does (`ICFloatingPanel` in InspectorControls). Three things about the plug-in's process shape it. Few of a drag's events reach the panel after the press, and `performWindowDragWithEvent:` does nothing, as the window server will not run a drag from a forwarded press, so the panel is moved by local and global `NSEvent` monitors, placed from each event's own `CGEvent` location. Activation changes constantly, so `hidesOnDeactivate` is off, or each change would hide the panel and break its link to the inspector. Final Cut Pro draws some inspector rules in an overlay above its inspector window, so the panel sits at `NSPopUpMenuWindowLevel - 1` and keeps that level (below).

Verified: FCP 13.0 on macOS 27.2.1 (2026-12-13), Text's Style panel opened beside the row, followed a drag by its header smoothly, and reopened where it was left.

AppKit gives a child window its parent's level, through `setLevel:`, when `addChildWindow:ordered:` attaches it and again when the parent is ordered out and in, and `-[NSWindow _clearModalWindowLevel]` sends `setLevel:0` to a window after a modal session. The inspector's windows sit at the normal level, so the panel ended up there. It stayed on screen, but the clicks the window server sent it carried no location (`locationInWindow` of -1, -1), so a hit test found no view and none of its controls answered. `ICFloatingPanel` overrides `setLevel:` so its level never goes below `NSPopUpMenuWindowLevel - 1`.

The panel resizes with an animated `setFrame:display:` through the window's animator, its root view laying its content out again at each step (`ICFloatingPanel`). Unverified: that the animation runs smoothly in Final Cut Pro, whose inspector windows are view-service windows.

Verified: FCP 13.0 on macOS 27.2.1 (2026-12-21), with lldb attached to Text's XPC service while the Style panel ignored clicks after Out ▸ Amount was chosen in its menu and the timeline scrubbed: the panel's level was 0, each mouse-down and mouse-up reached `-[NSWindow sendEvent:]` for the panel at (-1, -1) while `mouseLocationOutsideOfEventStream` was inside it, and setting its level back to `NSPopUpMenuWindowLevel - 1` made its clicks work at once. AppKit's attach and reorder behaviour was reproduced outside FCP on macOS 27.2.1, and `_clearModalWindowLevel` read from its disassembly. Unverified: which of these lowered the panel in FCP; a second try of the same steps did not lower it.

The window server's shadow for such a panel squares off at its bottom corners once Final Cut Pro is in front, though nothing in the window draws there: a dark square outline runs past the rounded glass at the bottom while the top corners stay round. So `ICFloatingPanel` turns `hasShadow` off and draws its own shadow, a layer shadow along the panel's rounded rect in a transparent margin around it, cut away under the translucent glass; clicks in the margin find no view. Why the system shadow squares off is not known. It does not come from content: the window, glass and content measured the same size, the content clipped to the panel's radius, and no other window of the process lay under the panel; removing the dark fill under the glass changed nothing, and neither did `invalidateShadow` after each resize nor turning `hasShadow` off and on a run-loop turn apart. A test app showing the same panel and Style panel content, active and inactive and at the inspector's window level, had round corners, so it happens only for the plug-in's panel in Final Cut Pro.

Verified: FCP 13.0 on macOS 27.2.1 (2026-12-16), with logging of the panel's views and the process's windows and screenshots by the maintainer; with `hasShadow` off and the drawn shadow, the corners stayed round with Final Cut Pro in front and the shadow looked right.

## Cursors

Final Cut Pro's interface cursors live in its LunaKit framework: `Contents/Frameworks/LunaKit.framework/Resources/LKCursor.plist` names each with its hotspot from the image's top-left corner (ResizeLeftRightCursor at 15, 14; ResizeLeftCursor, ResizeRightCursor, VerticalDividerCursor, ScrubberCursor, HandCursor and others), `SRCursor.plist` beside it does the same for the editing tools' cursors (SelectKeyframe, the timeline's pointer with a keyframe diamond below it, at 8, 6; AddKeyframe; MoveKeyframeX and MoveKeyframeY), and its `Assets.car` holds their 32-point images under the same names, which `-[NSBundle imageForResource:]` reads from the installed app (`ICHostCursor`). Flexo's trim cursors (F_TrimIn, F_TrimOut) are timeline brackets rather than edge cursors.

Verified: FCP 13.0 on macOS 27.2.1, reading the plist and images from the installed app outside the host.

Unverified: that a cursor set by the plug-in's service over its floating panel shows in Final Cut Pro while the host is the active app. The timing strip sets it from an always-active tracking area as the pointer moves.

## Keys in a plug-in's window

Keys go to whichever app has the keyboard. While Final Cut Pro has it, a plug-in's window sees none, not even through a local `NSEvent` monitor: Text's Style panel, which first refused the keyboard so Command-Z would stay with the host, could not be closed with Escape. Once a plug-in window has the keyboard, the host's shortcuts no longer reach the host, so the window passes the ones it needs on through `FxCommandAPI_v2`'s `performCommand:` inside a host action (`KFPerformHostCommand` in PluginHost): `kFxCommand_Undo`, `kFxCommand_Redo` and `kFxCommand_TogglePlayback`. Text's panel opens without the keyboard (`orderFront`, no first responder) and takes it only to type into a field. A panel that took the keyboard on every click cost a click each way: the next click in Final Cut Pro, such as on the timeline's ruler, went to taking the keyboard back, and going back to the panel, the first click on a view that does not accept the first mouse, such as a custom colour swatch, went to making the panel key.

Verified: FCP 13.0 on macOS 27.2.1 (2026-12-13), Escape did not reach the Style panel while it refused the keyboard. From the archive: Mirage's editors and timeline passed Undo, Redo and play and pause on this way in FCP (`Legacy/KeyframelessKit/KeyframelessKit/Plugin/CustomViews/KKPlugin+InspectorCallbacks.m`). Unverified for Text: that after a click in the panel, Escape closes it, Command-Z and Shift-Command-Z undo and redo in FCP, Space plays and pauses, and FCP's other shortcuts work again after a click in the viewer; and that the panel keeps its place as the inspector scrolls and closes when another clip is selected. Verified: FCP 13.0 on macOS 27.2.1 (2026-12-20), by the maintainer, two or three clicks needed on the timeline's ruler and on the Style panel's colour swatch while the panel took the keyboard on every click.

## Keyframing a parameter that has its own view

A custom parameter registered with `kFxParameterFlag_CUSTOM_UI` and without `kFxParameterFlag_NOT_ANIMATABLE` keeps the host's keyframe controls in the inspector's keyframe gutter beside the plug-in's view, when its value class adopts `FxCustomParameterInterpolation_v2`: FCP adds and removes keyframes, steps between them and lists the parameter in Video Animation, and a value the view sets at a time keyframes it there once the parameter is keyframed, as for any parameter. Text's Said Word is one, its view the pill row, leaving the gutter free (`ICPillStripRow`). Drawing a keyframe button of one's own for a hidden parameter is not native: it is missing from Video Animation and needs the keyframe API.

Register it with an empty name (`KFAddCustomUIParameter` in PluginHost). A named one gets a line of the host's own above the view, with the name and the keyframe controls, so the parameter takes two rows.

Verified: FCP 13.0 on macOS 27.2.1 (2026-12-14), a test custom parameter with `TextSaidWordValue` showed FCP's keyframe button and arrows, which stepped through its keyframes; named "Said Word", it showed the host's own "Said Word" line with the keyframe button above the full-width pill row. From the archive: MagicMove's keyframed rows, registered with no name, keep the host's keyframe controls on their own line (`KFAddCustomUIParameter` and `MagicMove/Architecture.md` on the `magicmove-next` branch). Unverified for Text: that Said Word, now unnamed, shows on one line with its keyframe controls, and what name Video Animation shows for it. Unverified: that FCP keyframes a value set by the view at a time once the parameter is keyframed, and that each pick is one undo step.

Never call `FxKeyframeAPI_v3` from the plug-in's main thread. Final Cut Pro answers keyframe calls on its main thread, and its main thread is often waiting synchronously on the plug-in's view: an accessibility client asking FCP for its focused element, as happens while typing and at other times, makes FCP ask the remote view (`-[NSRemoteView accessibilityFocusedUIElement]`, waiting on an `NSRemoteViewSemaphore`). A keyframe call from the plug-in's main thread at that moment waits for FCP, FCP waits for the plug-in, and both hang for good; when they miss each other, the call still waits its turn on FCP's main thread and the inspector lags. Text's Said Word row, which drew its own keyframe button for a hidden parameter, met this twice; Said Word is now a custom parameter the host keyframes natively, and nothing in Text calls the keyframe API. Ordinary parameter reads (`FxParameterRetrievalAPI_v6`) on the tick have never hung.

Verified: FCP 13.0 on macOS 27.2.1 (2026-12-14), twice. Typing in the Text field froze FCP with the Said Word row asking `parameter:channel:hasKeyframe:atTime:` every 0.1 s; with that moved into the row's click, picking a word froze it in `keyframeCount:forParameter:andChannel:` inside the click's host action. Each time `sample` showed the plug-in's main thread in `-[FxRemoteKeyframeHandler ...]` waiting for a synchronous XPC reply, and FCP's main thread in `-[NSRemoteView accessibilityFocusedUIElement]`, reached from `-[NSApplication _accessibilityValueForAttribute:clientError:]`, waiting on the view service.

From the SDK: `FxKeyframeAPI.h`.

## Changing a slider's range

`FxDynamicParameterAPI_v3` sets a parameter's minimum, maximum and slider range after registration (`setParameter:intMinimum:maximum:sliderMinimum:sliderMaximum:`). Text's Text row used it to run the Said Word slider from 0 to one past the text's last word whenever the word count changed, from inside the inspector clock's refresh action, leaving the parameter's own limit at 10000 so no keyframed value was clamped; Said Word is now hidden and edited through its own row.

From the SDK: `FxDynamicParameterAPI.h`. Verified: FCP 13.0 on macOS 27.2.1 (2026-12-12); typing words in the Text field moved the end of Said Word's slider in the inspector.
