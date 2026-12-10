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
- **Find and replace** (Ctrl+F, Ctrl+H) in zui's find bar, searched on a worker thread: typing stays smooth on a
  1 GB file (below).
- **Line numbers** in zui's [gutter](/how-it-works/widgets#gutters): the caret's line number in the text color, a click on a number selects its line.
- **Project search** (Ctrl+Shift+F): every file in the folder, as ripgrep picks them, on worker threads; replace
  across files with a preview ([below](#project-search)).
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
- **On the desktop:** screen readers (Orca) reach the window through zui's AT-SPI bridge; the desktop's high
  contrast, reduced motion, caret blink and double-click time are followed ([below](#on-the-desktop)).

## On the desktop

- **In the launcher and the task bar.** The release archive installs a desktop entry and swala's logo as its icon;
  the window names its app id (`io.github.forinda.swala`), so the task bar and Alt+Tab show the logo. Copy the
  archive's `bin` and `share` into `~/.local`, then run `update-desktop-database ~/.local/share/applications`.
- **Screen readers.** When the desktop's accessibility bus is there, Orca reads the window's controls: the find bar,
  its options and count, the line numbers, the palette and the project panel. The text itself isn't read yet.
- **Desktop settings,** through the desktop's portals: high contrast (the window's colors), reduced motion, caret
  blink and its pace, and the double-click time. The theme stays the one `config.json` names: swala doesn't switch
  to the desktop's dark or light style.
- **Started with no file** (the launcher with nothing chosen), swala opens an untitled document. Ctrl+S asks where
  to save it in the desktop's own save dialog (the FileChooser portal); from then on it's that file. Without the
  portal, or when the dialog or the save fails, a bar above the text says why; the text stays. While it has
  changes, a project search result doesn't take its place: swala asks you to save it first.
- **Several files** (chosen in a file manager): swala opens the first and a bar above the text names the others,
  which screen readers read as a status. Its close button or Escape in the text closes it.
- **Window size:** at least 240 by 120 pixels, so the find bar's controls stay inside.
- **No Wayland session?** swala says what's missing, on stderr, and exits with status 1: `XDG_RUNTIME_DIR` not set
  (over SSH, in a TTY or a container), `WAYLAND_DISPLAY` not set (an X11 session), no socket where it points, or a
  compositor that stopped answering. Each message says what to do on a second line.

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
with a replacement field. The bar is zui's [find bar](/how-it-works/widgets#find-bars): the chevron at its start shows or
hides the replacement row.

- **Options:** match case, whole word, regular expression, as toggle buttons at the end of the field (Alt+C, Alt+W,
  Alt+R); screen readers hear whether each is on. Without the regex option the query is plain text. A pattern that
  isn't valid marks the field and says so in the count.
- **Count:** "3 of 12" when the selection is a match, "No results" when nothing matches; screen readers announce it
  as it changes. While a big file is still being searched it counts the matches found so far, which show up as
  they're found.
- **Matches** are highlighted in the text and marked along the scrollbar.
- **Replacements** may use the regex's groups: `$1`, `${name}`, `$0` (the whole match), `$$` for a dollar sign.

| Keys | Where | Does |
|---|---|---|
| Enter, Shift+Enter | find bar | next, previous match |
| F3, Shift+F3 | anywhere | next, previous match |
| Ctrl+G, Ctrl+Shift+G | find bar | next, previous match |
| Alt+C, Alt+W, Alt+R | find bar | match case, whole word, regular expression |
| Enter | replacement field | replace this match, go to the next |
| Ctrl+Alt+Enter | find bar | replace all (one undo step) |
| Alt+Enter, Ctrl+Shift+L | find bar, text | select every match (many cursors) |
| Escape | find bar | close, back to the text |

The same actions are commands (`find`, `find_next`, `replace_all`, ...), so `swala --remote` and `keymap.json`
reach them too; `open_find` and `open_replace` bind keys to the bar.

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
- Find: selecting every match and replacing all search the whole file at once, which pauses on a huge file. While
  a big file is still being searched, the count can't say so: it shows "No results" until the first match is found
  ([forinda/z-ui#628](https://github.com/forinda/z-ui/issues/628)).
- Screen readers read the controls, not the text yet ([forinda/swala#54](https://github.com/forinda/swala/issues/54)).
  Syntax colors don't follow high contrast ([forinda/swala#55](https://github.com/forinda/swala/issues/55)).
- One file at a time: opening several from a file manager opens the first and names the rest in the window
  ([forinda/swala#57](https://github.com/forinda/swala/issues/57)). An untitled document saved under a name keeps
  the colors it started with (none) until swala starts again, and swala doesn't ask before closing with unsaved
  changes yet ([forinda/swala#60](https://github.com/forinda/swala/issues/60)).
- Project search: no list of open files to switch between yet, and nothing closes them. Results are capped at
  10,000 matches: the rest are counted, and Replace all leaves them alone (it says how many). The replacement
  preview fills groups from the match's line only.
  Scrollbar marks are placed by byte, so they drift on files whose lines differ much in length.
- Highlighting knows JSON, Zig and Markdown only. The Zig grammar lags Zig 0.17, so some newer syntax shows as
  plain. Colors come from the theme, but its bold and italic aren't drawn yet, and lines with
  right-to-left text are drawn plain.

swala's code is in its own repository, [forinda/swala](https://github.com/forinda/swala).
