# CodeEditor

A GLSL code editor for a plugin's own windows, which also edits JSON, with no FxPlug code and no knowledge of what the code is for: the host supplies the names it gives the code, the directive kinds it reads, what to complete, and its errors.

- `CEEditorView` is a solid dark box, whatever the window around it, holding monospaced text that scrolls sideways rather than wrapping, with line numbers beside it (`CEGutterView`). Nothing typed is auto-corrected; Tab indents by two spaces and Return keeps the line's indent (`CETextView`). Edits are reported through `onChange` once typing has paused for 0.4 seconds; setting `text` reports nothing and clears the undo history. `showError:line:` shows the host's message in a bar under the text, naming the line, since it may be scrolled out of sight, and marks it in the text and the gutter; nil hides the bar.
- `CEGrammar` colours comments, preprocessor lines, numbers, keywords and types, function calls, the host's `names` and the source's own uniforms, and lays Mirage-style directives over the comment colour: a `// #kind` the host reads in green, and its `key=value` attributes as keys, strings and numbers.
- `language` switches the colouring to JSON (`CELanguageJSON`): keys, strings, numbers, and `true`, `false` and `null`. A host editing JSON in one section and GLSL in another sets it, and its names and completions, as the sections change.
- Section tabs along the top (`tabTitles`, `CETabBar`) let one editor show several sources: the host keeps each section's text and sets it when its tab is picked, and an edit still waiting for typing to pause is reported before the tab changes, so it lands in the section it was made in. With no titles the strip hides.
- Export buttons at the tab strip's right (`exportTitles`, `exportText` given the button's index) copy the host's text to the pasteboard and read "Copied" for a moment, an import button after them (`importTitle`, `onImport`) hands the host whatever the pasteboard holds, and a paste goes to the host first (`onPaste`), which can take the text whole instead of it being inserted, as Text takes back a style an assistant wrote from its Copy Schema button. Command-A, C, V, X, Z and Shift-Command-Z are handled in the text view itself, since a host's remote window may not route its menus' key equivalents to it, and `pasteboard` can be set to keep tests off the general one.
- `CECompletion` is one thing the completion list offers: a name the typed word is matched against, a detail shown beside it, and the text accepting it inserts. The list follows the word at the caret, a directive's leading `#` included, showing up to eight names that start with it in any case. The arrows move through it, Return or Tab inserts the pick in place of the word, Escape hides it, and a click accepts a row.

The theme, grammar, gutter and set-up are adapted from the archived Keyframeless editor, trimmed to one section of GLSL.

## Tests

```sh
CodeEditor/Tests/run.sh
```

Types into an editor in a window off screen: completions start with the typed word in any case and never repeat it; keywords, the host's names, the source's uniforms, function calls and known directives take their colours while an unknown directive stays a comment; JSON colours its keys, strings, numbers and literals; the list follows the word, moves with the arrows, inserts on Return and hides on Escape; Tab and Return keep indentation; edits are reported once typing pauses and setting the text reports nothing; the host's error marks its line until it clears; tabs show for sections, report a waiting edit before the pick, and ignore a pick past the last; each export button copies the host's text for it and the import button hands it back, a paste the host takes inserts nothing while one it declines is typed in, and Command-V and Command-C work as key equivalents.
