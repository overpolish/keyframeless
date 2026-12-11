# Architecture

- Keep each plugin and shared package focused on its stated job.
- Plugins own their parameter identifiers, lane definitions, render, on-screen controls, and preference storage, and register everything the shared packages read back from them.
- `PluginHost` owns the FxPlug effect base class, host actions and ticks, the inspector refresh clock, hidden bool settings, the property-menu lifecycle, keyboard shortcut routing, and the render-host adapter. Keep it free of keyframed-property knowledge and plugin parameter identifiers.
- `PoseLanes` owns the keyframed-property model: the pose class and its timing, lanes and their caches, native keyframe editing, links, Match In/Out, creation defaults, the timing editor, and the inspector rows. It depends on PluginHost and knows a plugin only through the lane table it registers.
- `MotionTiming` owns deterministic timing and Added Motion evaluation. Keep it independent of plugin UI, Foundation, and host APIs.
- `InspectorControls` owns reusable AppKit controls, layout, and tokens. Reuse its rows and value fields for inspector UI. Keep it free of FxPlug, plugin parameter IDs, timing, and persistence.
- `PluginPreferences` owns reusable preference storage and validation hooks. Plugins define defaults and when to apply them; keep document values and host writes out of the package.
- `RenderSupport` owns reusable Metal resources and rendering operations. Keep it free of FxPlug, plugin parameter IDs, and timing-engine dependencies.
- MagicMove is unreleased and carries no saved-document compatibility requirement: parameter identifiers and encoded values may change. Every value is a keyframed custom parameter.

# Roles and commits

- The maintainer decides product direction and architecture and tests in Motion and FCP. Agents implement, verify, commit, and report what to check in the host.
- Commit finished work once its checks pass, one logical change per commit. The subject is the whole message: `type(scope): summary`, Conventional Commits types, lowercase scope and summary, imperative mood, no trailing period. The scope names the plugin or package (`text`, `magicmove`, `poselanes`, `osc`, `distribution`).
- No commit body, trailers, co-author lines, or tool attribution.
- Do not push, rewrite pushed history, or discard uncommitted work unless asked.

# Implementation and verification

- Before implementing a control, layout, or interaction, inspect the plugin and shared packages for an equivalent. Reuse working behavior and host-specific details instead of guessing from appearance.
- Add meaningful automated tests alongside implementation. Cover shared-package behavior and plugin integration, including relevant persistence, undo, lifecycle, and failure cases. Prefer observable behavior over tests that mirror implementation details.
- Test shared packages independently as well as through plugin integration. Run checks appropriate to each change.
- For behavior that depends on Motion or FCP, specify what to check in the host and record the results. Automated mocks cannot verify host behavior.
- When changing build paths or dependencies, verify with fresh derived data and set `MM_DERIVED_DATA` to that directory for plugin tests.

# Interface

- Inspector rows sit inside Final Cut Pro's inspector and match its look: build them from `InspectorControls`, whose tokens reproduce the host's geometry, and do not restyle them. Windows the product owns, such as the workflow extension, follow the rest of this section.
- Keep the window's system material visible. Text and fills are translucent so the material shows through; do not paint opaque backgrounds over it.
- Colour is monochrome and each role is chosen by meaning. The primary colour fills the one action a window exists for, anything on, checked or chosen, progress, and the playhead. A quieter grey marks a choice made in place, such as a chosen tile, with its text unchanged. The brand amber (`ICInspectorTokens.brandAmber`) marks what is being edited, such as the selection on the picture or the keypose under edit, and is never used for text. Status colours appear only when they mean that status; colours that only tell things apart take hue names.
- The material follows what is drawn: a control you press, and its state, is raised; a mark or measure drawn on content or a track is flat; a field you type into is sunken.
- Menus, pop-up lists, popovers and tooltips open in native menus or panels, never as views drawn inside the window.
- Use tokens for type, colour, heights, icon sizes, spacing and radii. Name spacing by what it separates: inline between things read as one (an icon and its label), separate between neighbours that stand on their own, group between titled groups of rows, inset between a box's edge and its content. A role without a token gets one when it appears, instead of a raw number. A value only one feature needs, such as a column width, stays in that feature.
- No ellipses in labels, buttons, menu items, or status and loading text; truncated content may still use one. Text buttons carry no icon. A row's description is optional, at most ten words, and does not repeat the label. Use switches for settings that apply immediately and checkboxes for selection.
- A preview shows what the renderer draws. Do not add a second drawing path for previews: the extension's caption preview uses the Text engine.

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
- Screenwide (`~/coding/screenwide`) is a design reference for text editing, captions, animation presets, and interface conventions. Do not copy, link, or port its code: Keyframeless implements its own.

# Documentation and comments

- Write README and CONTRIBUTING for human contributors. Keep them self-contained; do not direct readers to AGENTS.md or frame the repository around agent workflows. AGENTS.md is guidance for agents only.
- Describe the project and its architecture directly. Avoid version-era labels, migration narratives, and implementation diaries in general documentation. Keep necessary compatibility details with the relevant code or architecture documentation.
- Use plain, direct language. Avoid filler, promotional wording, and habitual em dashes; use ordinary sentences and punctuation. Keep each prose paragraph on one source line; do not hard-wrap it. Preserve useful formatting in code blocks, tables, and lists.
- Comments should explain why the code is needed, including constraints, tradeoffs, and non-obvious behavior. Remove comments that merely repeat names, assignments, or control flow. Keep public API contracts, units, compatibility notes, host workarounds, and licensing or attribution.
- Describe the current behavior in comments. Keep implementation history and progress reports out of the source unless they explain a constraint that still applies.
