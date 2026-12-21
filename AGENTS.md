# Architecture

- Keep each plugin and shared package focused on its stated job.
- `Text` is an FxPlug generator that draws its own text. It owns its parameter identifiers, layout, rendering of its content, what its on-screen control's boxes are and what dragging them writes, its inspector, and its preference storage.
- `WrapperApplication` owns the application each plugin ships inside: the installation model, the uninstaller and its window. Plugins declare what they install in the `KFInstall` dictionary of their wrapper's Info.plist and nothing else.
- `ControlGeometry` owns host-independent control geometry in plain C: canvas to Metal mapping, covering quads, margins kept constant on screen. No FxPlug, AppKit or Metal.
- `MotionTiming` owns deterministic keyframe timing and Added Motion in plain C: transitions into each destination, easings, and motion during holds. Keep it free of Foundation, FxPlug, UI and host time; callers convert times and store values.
- `PoseLanes` owns keyframed values in a plugin's custom parameters: `KFPose`, a keypose with the transition into it stored in it, slot pools claimed at run time, and sampling through MotionTiming. It writes keyframes only when asked, as the host undoes each keyframe write separately. It knows a plugin only through the slot table and control descriptions it registers.
- `RenderSupport` owns Metal plumbing with no FxPlug types: per-GPU device, queue, library and pipelines (`RSMetal`), distance fields and copies (`RSPasses.h`).
- `ShaderSupport` owns GLSL directives, transpiling through glslang and SPIRV-Cross, and shader pipelines. Keep it free of FxPlug and plugin knowledge; a host describes what it gives shaders with `SSHost`.
- `CodeEditor` owns the GLSL code editor. Keep it free of FxPlug and any plugin's vocabulary; hosts supply names, completions and errors.
- `OnScreenControls` owns the FxPlug side of on-screen controls: the `OSCControl` base class (host API access, frame and canvas conversion, drawing, handles, hit testing, hover and drag states, cursors, undo per drag tick), the drawing pass, the shaders and the look tokens. A plugin subclasses `OSCControl` and supplies only its boxes, the handles each shows, and its parameter writes.
- `InspectorControls` owns reusable AppKit inspector controls, layout and tokens, including `ICFontRow`. Keep it free of FxPlug, plugin parameter IDs and persistence; plugins read and write values.
- `PluginHost` owns the FxPlug side of custom inspector views: host actions and undo groups for view reads and writes (`KFHostEdit`), the inspector refresh clock, and custom view and hidden value registration. Keep it free of plugin parameter IDs.
- Shared infrastructure (host plumbing, on-screen controls, rendering support, the wrapper application and the installer) lives in packages from the start, designed for reuse and tested on its own. Packages never contain a plugin's parameter identifiers. Packages ship shaders as source that the plugin includes into its own default library.
- Behaviour stays in its plugin: timing models, what a parameter means, inspector layout. Do not standardise behaviour across plugins in advance; move it to a package only once a second plugin shows the same shape.
- Nothing is released yet, so parameter identifiers and encoded values may change without a compatibility path.

# Roles and commits

- The maintainer decides product direction and architecture and tests in Motion and FCP. Agents implement, verify, commit, and report what to check in the host.
- Commit finished work once its checks pass, one logical change per commit. The subject is the whole message: `type(scope): summary`, Conventional Commits types, lowercase scope and summary, imperative mood, no trailing period. The scope names the plugin or package (`text`, `wrapper`, `distribution`, `branding`).
- No commit body, trailers, co-author lines, or tool attribution.
- Do not push, rewrite pushed history, or discard uncommitted work unless asked.

# Implementation and verification

- Support Final Cut Pro 11 and later. When matching behaviour a later Final Cut Pro introduced, implement it in the plugin so it works the same in Final Cut Pro 11, and keep Motion templates readable by Final Cut Pro 11.

- Before implementing a control, layout, or interaction, inspect the plugin and shared packages for an equivalent. Reuse working behavior and host-specific details instead of guessing from appearance.
- Add meaningful automated tests alongside implementation. Cover shared-package behavior and plugin integration, including relevant persistence, undo, lifecycle, and failure cases. Prefer observable behavior over tests that mirror implementation details.
- Test shared packages independently as well as through plugin integration. Run checks appropriate to each change.
- For behavior that depends on Motion or FCP, specify what to check in the host and record the results. Automated mocks cannot verify host behavior.
- When changing build paths or dependencies, verify with fresh derived data.
- A build passes only with no warnings. Read the whole warning list from a clean build; a filtered one hides what it does not match.

# Host knowledge base

- `docs/host/` records how Motion, Final Cut Pro and the FxPlug SDK behave: coordinates, rendering, parameters, time, registration. Read the topic before writing code that depends on it, and trust a verified entry over the SDK headers or memory.
- Record every host finding in the same change as the code that relies on it: a bug traced to host behaviour, a measurement, a confirmed or disproved assumption. Follow the entry format in `docs/host/README.md`, with the host and macOS versions and the date, and mark assumptions as unverified.
- When code depends on a recorded behaviour that is easy to get wrong, cite the topic file in the comment that explains it rather than repeating the explanation.

# Interface

- Inspector rows sit inside Final Cut Pro's inspector and match its look: measure the host's own rows for geometry, type and colour, and do not restyle them. Windows the product owns, such as the workflow extension, follow the rest of this section.
- Keep the window's system material visible. Text and fills are translucent so the material shows through; do not paint opaque backgrounds over it.
- Colour is monochrome and each role is chosen by meaning. The primary colour fills the one action a window exists for, anything on, checked or chosen, progress, and the playhead. A quieter grey marks a choice made in place, such as a chosen tile, with its text unchanged. The Keyframeless orange (`#FF5000`, the colour of the icon) marks what is being edited, such as the selection on the picture or the keypose under edit, and is never used for text. Status colours appear only when they mean that status; colours that only tell things apart take hue names.
- The material follows what is drawn: a control you press, and its state, is raised; a mark or measure drawn on content or a track is flat; a field you type into is sunken.
- Menus, pop-up lists, popovers and tooltips open in native menus or panels, never as views drawn inside the window.
- Use tokens for type, colour, heights, icon sizes, spacing and radii. Name spacing by what it separates: inline between things read as one (an icon and its label), separate between neighbours that stand on their own, group between titled groups of rows, inset between a box's edge and its content. A role without a token gets one when it appears, instead of a raw number. A value only one feature needs, such as a column width, stays in that feature.
- No ellipses in labels, buttons, menu items, or status and loading text; truncated content may still use one. Text buttons carry no icon. A row's description is optional, at most ten words, and does not repeat the label. Use switches for settings that apply immediately and checkboxes for selection.
- A preview shows what the renderer draws. Do not add a second drawing path for previews: the extension's caption preview uses the Text engine.
- On-screen controls take every size and colour from tokens named by role (`OnScreenControls/Sources/OnScreenControls/include/OSCTokens.h`), in screen points and straight-alpha sRGB. A new role gets a token there, not a literal in drawing code.

# Vocabulary

- Use one word per concept in identifiers, comments, tests, and user-visible copy.
- **Keyframe** is Final Cut Pro's native keyframe. **Keypose** is a keyframe that also owns the timing of the move arriving at it: its duration and easing.
- **Motion template** is the `.moti` file Final Cut Pro needs to show a plugin in its browsers. Always write it in full, never as "template" alone.

# Models

- A model is usable when the licence on its weights permits it. Go by the licence the authors attach to the weights; do not trace the licences of their training data.
- Weights with no licence of their own take the licence of the repository that publishes them. Weights published with no licence anywhere are not usable.

# Workspace and archive

- Use the root `Keyframeless.xcworkspace` for plugin development. Keep shared assets in `Assets/` and repository tooling in `scripts/`.
- `Legacy/` contains archived projects, libraries, assets, services, tooling, and documentation. Its workspace and scripts apply to the archived projects only.
- Plugins and shared packages must build and test without `Legacy/`. Do not add build or runtime dependencies on archived libraries.
- Consult archived implementations for proven algorithms, interactions, and performance characteristics. When porting code, preserve its licensing and attribution and adapt it to the package that will use it.
- The MagicMove beta is dropped, and its work continues in Mirage. Its packages (PluginHost, PoseLanes, MotionTiming, InspectorControls, PluginPreferences, RenderSupport, OSCControls, OSCViewer) stay on the `magicmove-next` branch as a reference: consult them for FxPlug host behaviour and workarounds the same way as `Legacy/`, and bring pieces across only when a plugin needs them. InspectorControls, MotionTiming and part of PluginHost came across and have moved on since; PoseLanes is a new package. None of them keeps compatibility with MagicMove.
- Screenwide (`~/coding/screenwide`) is a design reference for text editing, captions, animation presets, and interface conventions. Do not copy, link, or port its code: Keyframeless implements its own.

# Documentation and comments

- Write README and CONTRIBUTING for human contributors. Keep them self-contained; do not direct readers to AGENTS.md or frame the repository around agent workflows. AGENTS.md is guidance for agents only.
- Describe the project and its architecture directly. Avoid version-era labels, migration narratives, and implementation diaries in general documentation. Keep necessary compatibility details with the relevant code or architecture documentation.
- Use plain, direct language. Avoid filler, promotional wording, and habitual em dashes; use ordinary sentences and punctuation. Keep each prose paragraph on one source line; do not hard-wrap it. Preserve useful formatting in code blocks, tables, and lists.
- Comments should explain why the code is needed, including constraints, tradeoffs, and non-obvious behavior. Remove comments that merely repeat names, assignments, or control flow. Keep public API contracts, units, compatibility notes, host workarounds, and licensing or attribution.
- Describe the current behavior in comments. Keep implementation history and progress reports out of the source unless they explain a constraint that still applies.
