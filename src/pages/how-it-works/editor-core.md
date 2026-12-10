---
title: "Editor core"
description: "swala's model of a file being edited, with no window: what it does for big files, many cursors, undo, agents and saving."
group: "swala"
order: 1
---

# Editor core

swala's editor runs without a window: the text, every change made to it, and positions that follow the text. The
window only draws it. Tests, agents and (later) remote collaborators drive the same core.

## Highlights

- **Huge files.** A file is mapped, not read. It opens at once and memory follows what's on screen and what was
  edited, not the file's size. Lines are counted in the background while you scroll. Edits are cheap at any size.
- **Edits are operations.** Every change records who made it (the user, an agent, a peer) and when, in a form that
  can be replayed and merged later.
- **Positions follow the text.** Cursors and selections are anchors that move with edits made anywhere, by anyone.
- **Undo per author.** Undo takes back your own last change, even after an agent edited elsewhere. A change someone
  else has since edited over is skipped instead of clobbering their work.
- **Many cursors.** Several cursors and selections at once; typing, deleting and moving apply to each.
- **Commands.** Every action is a named command, also runnable as JSON (`{"insert": {"text": "x"}}`). Keys,
  agents and tests all go through the same commands.
- **Key bindings** with chords (`ctrl+k ctrl+c`) and familiar defaults, changed in a `keymap.json` (below).
- **Safe saving.** swala writes a temp file and renames it over the old one, so a failed save never loses the old
  file. If someone else changed the file on disk since swala read it, the save refuses instead of overwriting.
- **Right-to-left text.** On lines with Hebrew or Arabic, carets, selections and clicks land where the letters are.
- **Find and replace** (Ctrl+F, Ctrl+H), on a worker thread: typing stays smooth on a 1 GB file (below).
- **Project search** (Ctrl+Shift+F): every file in the folder, as ripgrep picks them, on worker threads; replace
  across files with a preview ([below](#project-search)).
- **Decorations:** agents and tools underline ranges (errors, warnings, notes, hints), highlight them, and add a
  short hint after the line; the message shows on hover and is read with the caret ([below](#decorations)).
- **Command palette** (Ctrl+Shift+P): type a few letters of a command (`selall` finds `select_all`), see its key,
  press Enter to run it.
- **Search:** its own [regex engine](/how-it-works/regex), linear in time whatever the pattern.
- **Syntax highlighting** with [tree-sitter](https://tree-sitter.github.io/tree-sitter/) grammars, parsed on a
  thread of its own: typing never waits for it. Only the lines on screen are highlighted, so scrolling and redrawing a
  big file cost no more than a small one. Opening it is parsed whole once, before its colors show; after that, each
  edit reparses only what changed. Until the new parse is in, the old colors move with your edits. JSON, Zig and Markdown, with
  code blocks in Markdown highlighted in their own language. The language comes from the file's extension, else its
  first line (`#!`, or an Emacs or Vim modeline).
- **Safe with any file.** Grammars are C code run over whatever you open, so they're kept on a leash. Files over
  16 MB (`SWALA_SYNTAX_MAX_MB`) and parses over 3 seconds (`SWALA_SYNTAX_BUDGET_MS`) get a small lexer instead,
  which colors comments, strings and numbers on the lines shown. If a grammar ever crashes swala, the next start
  colors that language with the lexer too, and says which file to delete to try the grammar again.
- **Settings** in a `config.json` you can edit while swala runs: font, theme, tab width, line numbers, per language.
- **Themes:** dark and light built in, or your own theme file, which can style any capture name a grammar uses
  (`keyword.control.import`) and falls back to its nearest known parent (`keyword`).

## Settings

swala reads `config.json` in `~/.config/swala/` (`$XDG_CONFIG_HOME/swala/` when that's set). Every setting is
optional, and comments and trailing commas are fine:

```jsonc
{
  "font": "JetBrains Mono, monospace", // tried left to right per character
  "theme": "light", // dark, light, or a theme file (below)
  "tab_width": 4, // 1 to 16
  "line_numbers": true,
  "languages": { "markdown": { "tab_width": 2 } },
  "file_types": { ".jsonl": "json", "Zonfile": "zig" },
}
```

- **Saved, applied.** swala notices when the file changes: the tab width and line numbers change at once, the font
  and theme the next time swala starts.
- **Mistakes don't stop it.** A file that isn't valid JSON is reported with its line and column: at start the
  defaults are used, while swala runs the settings in use stay. A wrong value (a tab width of 0) is reported by its
  name and its default kept.
- **From a command.** `swala --remote set_option '{"name": "tab_width", "value": 2}'` changes an option while swala
  runs.
- `$SWALA_FONT` overrides `font` for one run. `SWALA_THEME` is no longer read: use `theme`.

## Remote commands

Other programs (a script, an agent, another terminal) can drive a running swala, the way `nvim --remote` and
`code -r` work:

```sh
swala --remote list_commands                       # every command, with a JSON Schema of its arguments
swala --remote insert '{"text": "from a script\n"}'
swala --remote move '{"motion": "doc_end", "extend": true}'
swala --remote save
```

- **One socket, yours only.** The first swala to start listens at `$XDG_RUNTIME_DIR/swala.sock` (`$SWALA_SOCKET` to
  choose another), a directory only you can open.
- **Answers you can check.** The exit status is 0 when the command ran; otherwise swala says why (no such command,
  arguments that don't fit its schema, a file that changed on disk).
- **For agents.** The socket speaks JSON-RPC 2.0, one line per message: `list_commands`, and `run_command` with
  `{"name", "args", "author"}`. Each author has their own cursors and their own undo, so an agent's edits never move
  your caret, and your Ctrl+Z never undoes its work.
- **Works while hidden.** Commands run even when the window is minimized.

Not yet: opening a file this way (project search opens files; swala shows one at a time).

## Find and replace

Ctrl+F opens the find bar above the text, with the selection as its query when that's one line; Ctrl+H opens it
with a replacement field.

- **Options:** match case (`Aa`), whole word (`ab`), regular expression (`.*`). Without `.*` the query is plain
  text.
- **Count:** "3 of 12" when the selection is a match. While a big file is still being searched it says "at
  least", and matches show up as they're found.
- **Matches** are highlighted in the text and marked along the scrollbar.
- **Replacements** may use the regex's groups: `$1`, `${name}`, `$0` (the whole match), `$$` for a dollar sign.

| Keys | Where | Does |
|---|---|---|
| Enter, Shift+Enter | find bar | next, previous match |
| F3, Shift+F3 | anywhere | next, previous match |
| Enter | replacement field | replace this match, go to the next |
| Ctrl+Alt+Enter | find bar | replace all (one undo step) |
| Alt+Enter, Ctrl+Shift+L | find bar, text | select every match (many cursors) |
| Escape | find bar | close, back to the text |

The same actions are commands (`find`, `find_next`, `replace_all`, ...), so `swala --remote` and `keymap.json`
reach them too; `open_find` and `open_replace` bind keys to the bar.

## Decorations

Anything driving swala (an agent, a linter, later a language server) can mark ranges of the text. Each source sends
its whole set at once, as a language server publishes diagnostics: a new `decorate` from the same `source` replaces
its set, other sources' stay. A decoration has a tone, never a color, so the theme picks it and keeps its contrast,
in high contrast too:

| Tone | Drawn as |
|---|---|
| `error` | a wavy underline in the theme's error color |
| `warning` | a wavy underline in the warning color |
| `info` (the default) | a dashed wavy underline in the accent |
| `hint` | a straight, muted underline |
| `highlight` | a light warning-colored background behind the text, under find matches and selections |

- **Message:** shown in a tooltip when the pointer rests on the decoration ("Error: expected ';'", the worst one
  under the pointer, cut to 120 characters), and, with the caret in it, drawn muted after the line and read by
  screen readers ("error: expected ';'").
- **F8, Shift+F8** (`next_problem`, `previous_problem`): select the next or previous error, warning or info,
  wrapping.
- **Hint:** short muted text after the end of the line (`= 42`).
- **Gutter:** a line with an error, a warning or an info gets an icon beside its number (the worst one, by shape
  and color), a button named "Error on line 12: expected ';'"; clicking it selects the decoration.
- **They follow edits.** Typing before a decoration moves it; typing at its edges doesn't grow it; deleting its text
  leaves it empty where the text was. A source whose set would take too long to move through a huge edit (a replace
  of thousands of matches) has it dropped, to send again.
- **Untrusted.** Ranges are byte offsets, put in order, clamped to the text and moved off the middle of a
  character. At most 32 sources and 10,000
  decorations each; messages are cut at 4096 bytes and hints at 256, made valid UTF-8 on one line.

```sh
swala --remote decorate '{"source": "lint", "items": [
  {"from": 120, "to": 126, "tone": "error", "message": "expected ';'"},
  {"from": 300, "to": 300, "tone": "hint", "hint": "= 42"}]}'
swala --remote clear_decorations '{"source": "lint"}'
```

Typing on a 1 MB file with 10,000 decorations, each moved by every keystroke, takes a frame about 0.4 ms longer
than without (release build, 1920×1080).

## Project search

Ctrl+Shift+F opens a panel below the text that searches every file in the folder swala was started in. With a
one-line selection, the selection is the query; otherwise the last query is selected, ready to type over.

- **Which files:** those ripgrep would search. `.gitignore`, `.ignore` and `.git/info/exclude` are honored, hidden
  files and binary files are skipped. The files field narrows it: `*.zig` keeps only those, `!vendor` leaves a
  folder out.
- **Options:** match case, whole word and regular expressions, as in the find bar.
- **Results** stream in as worker threads find them, grouped by file, each with its line. Typing starts a new search
  and stops the old one, so the window never waits. Files you have open are searched as you see them, unsaved edits
  included.
- **Open a result:** Up and Down move through the matches, Enter (or a click) opens the file with the match
  selected. Files you open stay open, with their edits, when you move to another.
- **Replace across files:** type a replacement and every row shows the change next to the match (`$1` and
  `${name}` fill from groups). Replace all (Ctrl+Alt+Enter) changes each file in one undo step. A file that changed
  since the search, on disk or in its buffer, is left alone and counted. Files with no unsaved edits are saved.
- **Speed:** on a release build, 19,500 files (234 MB) take 0.08 s with no matches, about twice ripgrep's time.

| Keys | Where | Does |
|---|---|---|
| Ctrl+Shift+F | anywhere | open the panel |
| Up, Down | query | previous, next match |
| Enter | query | open the selected match |
| Ctrl+Alt+Enter | query, replacement | replace all |
| Escape | panel | close it and stop the search |

Agents use the same search: `search_project` (`query`, `regex`, `case_sensitive`, `whole_word`, `files`) starts
it and returns at once. `project_results` answers with the matches so far (path, line, column and text), `searched`
(files searched), `more` (matches past the cap, not listed) and `done`: while `done` is false, the search is still
running and more matches may come, so call it again. `replace_project` (`with`) needs a finished search; it answers
with what it changed and what it left alone:

```sh
swala --remote search_project '{"query": "TODO", "files": "*.zig"}'
swala --remote project_results   # {"done": false, ...}: still searching, ask again
swala --remote project_results   # {"done": true, "searched": 412, "more": 0, "matches": [...]}
```

## Key bindings

`keymap.json`, beside `config.json`, changes the default keys: name the keys, then what they do.

```jsonc
{
  "ctrl+d": { "add_cursor": {} }, // any editor command, as JSON
  "ctrl+shift+s": "save", // save, copy, cut or paste
  "ctrl+k ctrl+l": { "set_option": { "name": "line_numbers", "value": false } },
  "alt+t": { "insert": { "text": "TODO" } },
  "ctrl+y": null, // unbind
}
```

- Keys not named keep their defaults.
- `"open_palette"` binds a key to the command palette (Ctrl+Shift+P by default). The palette offers the commands
  that need no arguments and shows each one's key.
- Saved, applied: swala reloads the file when it changes.
- A binding swala can't use (keys it doesn't know, a command that doesn't exist, wrong arguments) is reported and
  left out; the rest still apply. So is a binding that could never run: with `ctrl+k ctrl+c` bound, `ctrl+k` alone
  waits for the next key.

## Themes

Pick one with `theme` in config.json: `dark` (the default), `light`, or the name of a file in
`~/.config/swala/themes/` (`$XDG_CONFIG_HOME/swala/themes/` when that's set). `"theme": "mine"` reads `mine.json`:

```json
{
  "inherits": "dark",
  "palette": { "pink": "#f5c2e7" },
  "ui": { "background": "#11111b", "accent": "pink" },
  "syntax": {
    "keyword": "pink",
    "comment": { "italic": false },
    "keyword.control.import": { "color": "#cba6f7", "bold": true }
  }
}
```

- `inherits`: `dark`, `light` or another theme file; everything the file doesn't set comes from it.
- `palette`: names for colors, usable anywhere a color goes.
- `ui`: the window's colors: `background`, `surface`, `text`, `text_muted`, `accent`, `caret`, `selection`,
  `selection_unfocused`, `border`, `control`, `control_hover`, `on_accent`, `scrollbar`, `scrollbar_hot`.
- `syntax`: a color, or `color`, `bold` and `italic`, for a kind of token (`keyword`, `string`, `comment`, `function`,
  `type`, `heading`...) or any capture name. Colors are `#rrggbb` or `#rrggbbaa`.

A mistake in the file (a key swala doesn't know, a bad color) is logged with its place, `syntax.string`, and
left out; the rest still applies. A file that isn't JSON falls back to dark, with a warning.

## Limits

- No settings file yet: key bindings and fonts are set in code or environment variables.
- A file changed on disk can't be reloaded or merged yet.
- Right-to-left lines over 4096 bytes still place carets by column.
- Decorations: hints go after the line's end, not between characters (inlay hints wait for text layout). They put
  no marks on the scrollbar, and one tooltip shows at a time, on one line. With line numbers off there are no gutter
  icons. Decorations aren't tied to a file or a version: they go to the file shown, at the offsets given.
- Find: selecting every match and replacing all search the whole file at once, which pauses on a huge file.
- Project search: no list of open files to switch between yet, and nothing closes them. Results are capped at
  10,000 matches: the rest are counted, and Replace all leaves them alone (it says how many). The replacement
  preview fills groups from the match's line only.
  Scrollbar marks are placed by byte, so they drift on files whose lines differ much in length.
- Highlighting knows JSON, Zig and Markdown only. The Zig grammar lags Zig 0.17, so some newer syntax shows as
  plain. Colors come from the theme, but its bold and italic aren't drawn yet, and lines with
  right-to-left text are drawn plain.

swala's code is in its own repository, [forinda/swala](https://github.com/forinda/swala).
