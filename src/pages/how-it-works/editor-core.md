---
title: "Editor core"
description: "swala's model of a file being edited, with no window: what it does for big files, many cursors, undo, agents and saving."
group: "swala"
order: 1
---

# Editor core

swala's editor runs without a window: the text, every change made to it, and positions that follow the text. The
window only draws it. Tests, agents and (later) remote collaborators drive the same core.

This page is how swala works inside. How to install, use, configure and build it is swala's
[README](https://github.com/forinda/swala#readme): every command, setting and key binding, kept in step with the code
by a test.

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
- **Decorations:** agents and tools underline ranges (errors, warnings, notes, hints), highlight them, and add a
  short hint after the line; the message shows on hover and is read with the caret ([below](#decorations)).
- **Command palette** (Ctrl+Shift+P): type a few letters of a command (`selall` finds `select_all`), see its key,
  press Enter to run it.
- **Menu bar:** File, Edit, Selection, View and Go along the top of the window. Each item runs as its shortcut would
  and shows the keys bound to it, your `keymap.json` included; View › Problems is checked while the panel shows. F10
  or Alt alone reach the menus, Alt and a menu's underlined letter open it, Escape closes the menu alone (a find bar or
  panel behind it stays). A binding in `keymap.json` wins over a menu's letter: bind Alt+E and Edit loses its underline.
  Edit's Cut, Copy, Paste, Select All, Undo and Redo act on the text: while another field (find) has the keys they are
  disabled; that field's own keys cut, copy, paste and select all there (it has no undo). Selection's items ending in "…" ask for a pattern first. File › Quit
  asks first when something is unsaved.
- **Tabs:** every open file has a tab under the menu bar: each file named on the command line, a project search
  result, a definition in another file. A file opened gets its tab right of the one shown. Ctrl+PageDown and
  Ctrl+PageUp step through the strip, wrapping round. Ctrl+Tab goes back to the file used before the one shown, as
  Alt+Tab does for windows: hold Ctrl and press Tab again to go further back, and let go to stay; Ctrl+Shift+Tab walks
  from the other end. The x, a middle click or Ctrl+W closes one, and the file used before it is shown; a file with
  unsaved changes asks first, Save Changes? for that file alone, and closing the last leaves an untitled one.
  Ctrl+Shift+T (Go › Reopen Closed Tab) opens again the files closed, the last first. Drag a
  tab, or press Ctrl+Shift+PageUp or PageDown with the tabs focused, to move it. A modified file's tab starts with
  "●", which screen readers read as "black circle" until zui's tabs take a description.
- **The project:** the folder swala was started in, or the one named on its command line (`swala ~/code/app`).
  File › Open Folder… (Ctrl+K Ctrl+O) asks the desktop's folder dialog for another and makes it the project while
  swala runs: project search, quick open and the explorer follow it, and the language servers stop and start again in
  it. The old folder's tabs close first, as other editors replace the window's workspace: files with unsaved changes
  get the Save Changes? dialog, and Cancel keeps the old folder and its tabs. Without a file dialog
  (xdg-desktop-portal) the item is disabled and the keys say so.
- **Explorer:** Ctrl+B (or View › Explorer) shows the project's folders and files in a side bar on the left, its
  edge dragged to resize it. It lists what project search reads: ignore rules apply and `.git` is left out, but
  hidden files show. Folders come first, then files, by name. A click on a folder (or Right and Left) opens and
  closes it; a click on a file opens it in the preview tab, which the next file clicked takes over, as in VS Code.
  Edit it, click it twice or open it with Enter and it keeps a tab of its own. zui's tabs can't draw an italic label
  yet, so the preview tab is told apart only by its description, "Preview", for screen readers. The tree is read when the bar is shown and doesn't follow
  the disk while it shows: hide it and show it again to catch up. Empty folders aren't listed.
- **New and Open:** File › New (Ctrl+N) opens an untitled file in a tab of its own; saving it asks where. File ›
  Open… (Ctrl+O) shows the desktop's own open dialog (through xdg-desktop-portal), where several files can be
  picked; each opens in a tab, the last shown. Without the portal, Open is greyed out and Ctrl+O says so: name files
  on the command line instead.
- **Quick open:** Ctrl+P (or Go › Go to File) lists the project's files in the palette, as project search finds them:
  ignore rules apply, hidden files are left out. Typing matches paths fuzzily; Enter opens the one chosen in a tab,
  where a file already open keeps its selections. The list is walked each time it opens (48 ms for angular's 11,729
  files); on trees that big, ranking every path takes longer than a frame per keystroke until zui's palette ranks
  only on change ([z-ui#649](https://github.com/forinda/z-ui/issues/649)).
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
- **Themes** in light and dark pairs, following the desktop's color scheme: dark and light built in, or your own theme files, which can style any capture name a grammar uses
  (`keyword.control.import`) and falls back to its nearest known parent (`keyword`).
- **On the desktop:** screen readers (Orca) reach the window through zui's AT-SPI bridge; the desktop's high
  contrast, reduced motion, caret blink and double-click time are followed ([below](#on-the-desktop)).

## On the desktop

- **In the launcher and the task bar.** The release archive installs a desktop entry and swala's logo as its icon;
  the window names its app id (`io.github.forinda.swala`, the entry `io.github.forinda.swala.desktop` without its
  extension), so the task bar and Alt+Tab show the logo. Copy the archive's `bin` and `share` into `~/.local`, then
  run `update-desktop-database ~/.local/share/applications`. The entry runs `swala` (`Exec=swala %F`), so
  `~/.local/bin` must be on the desktop session's `PATH`: Debian's and Ubuntu's `~/.profile` add it at login once it
  exists (log out and in again); elsewhere add it there yourself.
- **Screen readers.** When the desktop's accessibility bus is there, Orca reads the window's controls: the find bar,
  its options and count, the palette and the project panel. For the text it reads which lines are shown and the
  caret's line and column ("lines 1-7 of 100; line 1, column 1"); the line numbers themselves aren't read, and
  neither is the text yet.
- **Desktop settings,** through the desktop's portals: high contrast (the window's colors, and the syntax colors raised to 7:1 keeping their hue), reduced motion, caret
  blink and its pace, and the double-click time. For a theme that follows the desktop (`default`, or a theme with
  both variants), the desktop's light or dark color scheme picks which variant is drawn, switched while swala runs;
  `dark` and `light` stay as they are ([Themes](#themes)).
- **Started with no file** (the launcher with nothing chosen), swala opens an untitled document. Ctrl+S asks where
  to save it in the desktop's own save dialog (the FileChooser portal); from then on it's that file. Without the
  portal, or when the dialog or the save fails, a bar above the text says why; the text stays. While it has
  changes, a project search result doesn't take its place: swala asks you to save it first.
- **Closing with unsaved changes** (the window's close button, Alt+F4): swala asks "Save Changes?", naming the
  changed files, those project search opened too. Cancel or Escape keeps the window; Discard closes it; Save saves
  every changed file (an untitled one through the save dialog) and then closes. A save that fails says why in the
  bar above the text and the window stays. With nothing unsaved the window closes at once.
- **Several files** (chosen in a file manager): swala opens the first and a bar above the text names the others,
  which screen readers read as a status. Its close button or Escape in the text closes it.
- **Window size:** at least 240 by 120 pixels, so the find bar's controls stay inside.
- **No Wayland session?** swala says what's missing, on stderr, and exits with status 1: `XDG_RUNTIME_DIR` not set
  (over SSH, in a TTY or a container) while `WAYLAND_DISPLAY` isn't an absolute path, `WAYLAND_DISPLAY` not set and
  nothing at `wayland-0` (an X11 session; with it unset swala tries `wayland-0`, as libwayland does), no socket
  where it points, or a compositor that stopped answering. Each message says what to do on a second line.

## Settings

swala reads `config.json` in `~/.config/swala/` (`$XDG_CONFIG_HOME/swala/` when that's set). Every setting is
optional, and comments and trailing commas are fine:

```jsonc
{
  "font": "JetBrains Mono, monospace", // tried left to right per character
  "theme": "default", // default (follows the desktop), dark, light, or a theme (below)
  "tab_width": 4, // 1 to 16
  "line_numbers": true,
  "languages": { "markdown": { "tab_width": 2 } },
  "file_types": { ".jsonl": "json", "Zonfile": "zig" },
}
```

- **Saved, applied.** swala notices when the file changes, and everything in it applies at once: tab width, line
  numbers, the theme (its colors and the syntax colors of every open file, still following the desktop's light or
  dark) and the font. While `$SWALA_FONT` is set, it decides the font for that run.
- **Mistakes don't stop it.** A file that isn't valid JSON is reported with its path, line and column, and left out
  whole: at start the layers below it apply, while swala runs the settings in use stay. A wrong value (a tab width
  of 0) is reported by its name, and the value below it kept.
- **From a command.** `swala --remote set_option '{"name": "tab_width", "value": 2}'` changes an option while swala
  runs.
- `$SWALA_FONT` overrides `font` for one run. `SWALA_THEME` is no longer read: use `theme`.

### Layers

Your `config.json` holds only what you change. Each setting is taken from the most specific layer that sets it:

1. built into swala;
2. **shipped:** `/usr/share/swala/config.json` (`swala/` in each of `$XDG_DATA_DIRS`), every setting at its default
   with a comment on each. It belongs to the package: an update of swala replaces it, which is how new defaults
   reach you, so don't edit it;
3. **the machine's:** `/etc/xdg/swala/config.json` (`swala/` in each of `$XDG_CONFIG_DIRS`), for distributions and
   admins;
4. **yours:** `$XDG_CONFIG_HOME/swala/config.json`, or `~/.config/swala/config.json` when that variable is unset,
   empty or not an absolute path.

`languages`, `file_types` and `language_servers` merge by their keys: your `"rust"` server replaces the shipped
one, `null` turns one off, and your file types are matched before the shipped ones. Remove your file, or a setting
from it, and the one below comes back, while swala runs too: every layer's file is watched. `keymap.json` layers
the same way, each binding from the most specific file. This is the
[XDG Base Directory](https://specifications.freedesktop.org/basedir-spec/latest/) layout: each list is read from
its end, as its first folder is the most important, and relative paths are ignored.

### The settings window

Ctrl+Comma (or `open_settings` from the palette) opens a window of its own with the settings most people change,
built from zui's preference rows:

- **Editor:** tab width and line numbers.
- **Appearance:** the theme (`Default`, or any theme with both a light and a dark file) and its style: following
  the desktop's color scheme, always light or always dark.
- **Font:** the families, tried left to right for each character; Enter saves them.
- **Plugins**, a page of its own beside General ([Plugins](#plugins)): the plugins installed, each turned on or off,
  updated or removed, over what the plugins index offers, searched by name, tag, kind or language.

Each row's subtitle says where its value comes from: built in, shipped with swala, set for this machine, or set by
you. A value of yours has a Reset row that takes the key out of your file, so the layer below shows again. Every
change applies at once, the theme and font included.

A change is written at once into your `config.json`, and only that key: set where it is or added after the last
one, so your other settings and comments stay. The file is written to a temporary file, then renamed over the old one. A
`config.json` of yours that isn't a JSON object is never written over: the window says so and offers to open it in
the editor. swala makes your folder (layer 4's) at startup when it isn't there, so a change is read back at once;
if it can't be made then, the first change makes it, and what you set applies from the next start.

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
  they're found; until the first is found it says "No results", so on a big file that can be early
  ([z-ui#628](https://github.com/forinda/z-ui/issues/628)).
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

Ctrl+Shift+F opens a panel below the text that searches every file in the project's folder. With a
one-line selection, the selection is the query; otherwise the last query is selected, ready to type over.

- **Which files:** those ripgrep would search, nearly. `.gitignore`, `.ignore` and `.git/info/exclude` are honored, and
  so is your global ignore file, below all of them: git's `core.excludesFile`, else `$XDG_CONFIG_HOME/git/ignore`.
  `core.excludesFile` is read as git reads it, from `$XDG_CONFIG_HOME/git/config`, `~/.gitconfig`, then the
  repository's own `config`, the last one winning; `~/.config` stands in when `XDG_CONFIG_HOME` isn't set. In a
  linked worktree, the repository's `config` and `info/exclude` are the main repository's. Unlike ripgrep, swala
  reads `core.excludesFile` from the repository's `config` too, so it can leave out a file ripgrep would search. Hidden files and binary files are skipped, and so
  are files `.gitattributes` marks `binary`, `-text`, `linguist-generated` or `linguist-vendored`. The files field
  narrows it: `*.zig` keeps only those, `!vendor` leaves a folder out.
- **`.gitattributes` elsewhere:** a new line (Enter) gets the file's `eol`, `lf` or `crlf`, else LF; a file marked
  `binary` or `-text` opens with a warning that editing it may damage it. Each folder's file applies below it, from
  the repository's top down, and `.git/info/attributes` comes last. Lines swala can't read (negative or quoted
  patterns, macros, unknown values) are skipped with a warning naming the file and line.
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

## Language servers

swala runs a [language server](https://microsoft.github.io/language-server-protocol/specifications/lsp/3.17/specification/)
for the files you open, one per language, and shows what it says:

- Errors, warnings and infos are underlined in the text and marked in the gutter; F8 and Shift+F8 go from one to the
  next. They follow your typing until the server sends new ones.
- F12 goes to the definition of what's at the caret, in this file or another (opened).
- The pointer resting on a name shows the first line of what the server says about it, by the name; Ctrl+K Ctrl+I
  shows all of it in a popup at the caret (again: the keys go into it, to select and copy; Escape closes it).
- Ctrl+Shift+M shows the problems of every open file in a panel below the text, from servers and from agents
  (`decorate`); Enter or a click goes to one.
- While a server starts, F12 and Ctrl+K Ctrl+I say so; a definition that comes after you moved on is said, not
  gone to.

Zig files get `zls` when it's on your `PATH`. Other languages are set in `config.json` under `language_servers`, by
LSP language id: the command, and which files it takes (`file_types`, as in config.json's own `file_types`; without
it, the files swala knows to be that language). `null` turns a language's server off, the built-in `zls` too. A server runs with your rights and may run the
project's own code (`zls` builds its `build.zig` to find packages), so turn it off before opening a folder you don't
trust:

```json
{
  "language_servers": {
    "rust": { "command": ["rust-analyzer"], "file_types": [".rs"] },
    "typescript": { "command": ["typescript-language-server", "--stdio"], "file_types": [".ts", ".tsx"] },
    "zig": null
  }
}
```

The commands are `go_to_definition`, `show_hover`, `toggle_problems` and `problems`, which lists the problems as
JSON (path, line and column from 1, columns in characters, severity, message, source):

```sh
swala --remote problems   # [{"path":"src/a.zig","line":3,"column":12,"severity":"error","message":"expected ';'","source":"lsp:zig"}]
```

What a server sends is read with limits, so a broken or hostile one can't take swala down: messages over 16 MiB,
bad framing or JSON end it, as does a server that stops reading what swala sends. A server that stops is started
again after 1, 2, 4… up to 60 seconds; after five stops in three minutes it stays off until swala starts again. Its
standard error goes to swala's.

A server's `settings` in `config.json` (`language_servers.<id>.settings`) are sent to it as `initializationOptions`.

### The environment servers start in

swala started from the desktop's launcher doesn't have the `PATH` and variables your shell's startup files set
(rustup, nvm, mise, a virtualenv), so a server found in a terminal wouldn't be found. Unless swala was started from a
terminal, it runs your login shell once (`$SHELL -l -i -c`, with `SWALA_RESOLVING_ENVIRONMENT=1` set, so your startup
files can skip slow work) and reads the environment it ends with, as VS Code and Zed do. Each trusted folder gets the
same, run in that folder, for tools that set variables per folder (direnv, mise). Servers wait until it's read; past
3 seconds the window says what it's waiting for, past 10 it gives up, says so and goes on with what it has. Taking a
folder's trust back drops its environment.

The environment a server gets, later winning: swala's own, the login shell's, the folder's, then `env` in
`config.json` (a `null` unsets a variable). The server's program is looked for on that `PATH`.

```json
{
  "env": { "RUST_LOG": "info", "PYTHONPATH": null }
}
```

### Which program runs

A server's `binary` says where its program is and how it runs, over what its `command` says:

```jsonc
"language_servers": {
  "rust": { "binary": { "path": "${userHome}/sdk/bin/rust-analyzer", "args": [], "env": { "RA_LOG": "info" } } },
  "zig": { "binary": { "path": "${workspaceFolder}/tools/zls" } }  // this folder's own zls
}
```

Set alone in a layer, `binary` is laid over the server a lower layer (a plugin, or Zig's built-in `zls`) sets. The
program is, first to last: `binary.path` (a folder's own once you trust it, then yours), the program found on the
`PATH` above, then a plugin's own copy; `ignore_system_path` skips the `PATH`. A `binary.path` that isn't a program is
said in the window and the server isn't started: no other program is tried in its place, so you never run one you
didn't mean to. `${env:NAME}`, `${workspaceFolder}` and `${userHome}` are filled in in `path`, `args` and `env`'s
values; a `null` in `env` unsets a variable.

The status bar names the open file's server. Press it to see its program, whether it runs, where `binary` was set and
the names of its variables (never their values).

## Plugins

A plugin is a folder holding a `plugin.json`, named for its id: yours in `~/.local/share/swala/plugins/<id>/`
(`$XDG_DATA_HOME/swala/plugins/` when that's an absolute path), a distribution's in `swala/plugins/` in each of
`$XDG_DATA_DIRS`. The same id in both: yours is used. Adding a plugin is adding its folder; removing it is deleting
the folder, then starting swala again; installing one from swala (below) takes effect at once. A plugin brings
language servers, grammars, file types, themes ([Themes](#themes)), icon sets and panels; formatters and linters
come with later stories of [E40](https://github.com/forinda/swala/issues/85).

```jsonc
{
  "schema": 1,
  "id": "rust",                        // the folder's name: a-z, 0-9 and -, up to 64
  "name": "Rust",
  "version": "1.2.0",
  "authors": ["Ada Lovelace <ada@example.org>"],
  "tags": ["rust", "language-server"],
  "swala": ">=0.3.0",                  // the swala versions it works with
  "contributes": {
    "file_types": { ".ron": "json" },  // for languages swala has a grammar for
    "language_servers": [
      { "name": "rust-analyzer", "language": "rust", "file_types": [".rs"],
        "command": ["rust-analyzer"],  // on PATH, or "bin/<name>" in the plugin's folder
        "settings": { "checkOnSave": true } }   // sent as initializationOptions
    ]
  }
}
```

- **Where they sit:** between the machine's settings and yours. A plugin's server replaces the shipped or machine
  one for its language; yours replaces the plugin's, and `null` still turns it off.
- **Clashes:** two plugins with a server for one language, or one file type: the first by id is used, and the log
  names both and how to pick the other by its full name, `"language_servers": { "rust": "other-rust:ra" }` (a short
  name works while only one plugin has it).
- **Turning one off:** `"plugins": { "disabled": ["rust"] }` in `config.json`, while swala runs too. Your own list
  is read before plugins apply; a higher layer's list replaces a lower one's.
- **Untrusted:** the manifest is read with limits (256 KiB, bounded counts). A command is a program on `PATH` or
  `bin/<name>` inside the plugin's folder, never another path. A plugin whose manifest is wrong, whose id isn't
  its folder's name, or whose `swala` range leaves this version out is left out whole, and the log says why;
  a wrong item in it is left out alone. Links and folders starting with a dot are skipped.

The plugins in use are logged when swala starts.

### Icon sets

A plugin's icon set (`contributes.icon_sets`) is an Iconify JSON file in its folder and a map from file types, whole
file names and folder names to its icons, with a default for files and one for folders:

```jsonc
"icon_sets": [
  { "name": "seti", "title": "Seti", "set": "icons/seti.json",
    "files": { "types": { ".rs": "rust" }, "names": { "Cargo.toml": "cargo" },
               "folders": { "src": "folder-src" }, "file": "file", "folder": "folder" } }
]
```

Pick one with `"icon_set": "<plugin>:<set>"` in config.json (the set's name alone while one plugin has it), or in
the settings window (Appearance › File icons). The explorer, source control, project search and the problems panel
draw a file's whole
name's icon, else its type's (the longest: `.d.ts` before `.ts`), else the default; where the set has none, swala's
own. Icons take the theme's text color unless the set gives them colors, and screen readers read the file's name.
The set is untrusted: read once (at most 8 MiB), each icon loaded through zui's `icons.fromIconify` the first time a
file needs it and kept; one that won't load is warned about once, and swala's icon drawn in its place. Tabs don't
show icons yet.

### Installing plugins

Plugins are listed in an index, a JSON file of each plugin's id, version, what it brings, its archive's address
and SHA-256. swala reads the indexes `plugins.sources` names in config.json, `https` addresses only, the
[swala-plugins](https://github.com/forinda/swala-plugins) one by default; a project's config.json can't add one.
The merged index is kept in swala's cache folder and fetched again once a day.

- **From the Plugins page** in the settings: the installed plugins, each with a switch (`plugins.disabled`),
  Update when the index has a newer version, and Remove for yours (a distribution's can only be turned off); then
  what the index offers that isn't installed, searched by name, id, tag, kind, language or description. Installing,
  updating or removing takes effect at once: the plugins are read again, with their languages, servers, panels and
  themes. What the last one did shows on the page.
- **From the suggestion bar**, when a file wants a plugin swala doesn't have: Install.
- **From the command line:** `swala --plugin list`, `install <id>`, `update <id>`, `remove <id>`.

Every archive is checked against the index's SHA-256 before anything is written, and unpacked into the plugin's
folder with its paths confined and links refused. A plugin from the swala-plugins index is reviewed; one from
another index is marked "Not reviewed: from &lt;host&gt;", and installing it, or updating a plugin from another
index than it came from, asks first, saying where it comes from (a plugin runs with your permissions). An id
in two indexes: the swala-plugins one is used, and the log says so. Names and lines of text with controls, bidi
or invisible characters are left out, so one plugin can't pass for another.

## Selection commands

Commands that work on every selection at once, as Kakoune's and Helix's do. Run them from the palette
(Ctrl+Shift+P), a key, or `swala --remote`. Each is one undo step, works at any number of carets, and says what it
did ("Replaced 41", "Upper-cased 3", "2 selections, now 30") in a toast; one that would leave no selection, or too many, changes
nothing and says why.

- **Patterns:** select the matches inside the selections, split them at the matches, keep or drop the selections
  that match. Patterns are case-sensitive regular expressions; left empty, they mean the find bar's query. Matching
  stops at a selection's end, but sees the text before it, so `\b` and `^` work.
- **Replace in selections** with `$1` and `${name}` groups, as find's replacements do. While you type, the prompt
  counts what it would replace.
- **Text:** upper, lower and title case, trim whitespace.
- **Order:** sort (bytes, or by a leading number), unique, reverse, rotate.
- **Layout:** split into lines, align (pad each line's carets to the same column), number (start, step, width).
- **One selection** works on its lines: sort, unique and reverse reorder them.

| Keys | Does |
|---|---|
| Ctrl+K S | select matches (asks for the pattern) |
| Ctrl+K Shift+S | split selections at a pattern |
| Shift+Alt+I | split selections into lines |
| Ctrl+K K, Ctrl+K Shift+K | keep, drop the selections that match |
| Ctrl+K R | replace in selections (pattern, then replacement) |
| Ctrl+K U, Ctrl+K L, Ctrl+K T | upper, lower, title case |

The prompt's field says what it does ("Keep selections matching") and starts with the last pattern, selected. Enter
or the button runs it (in a replace's pattern, Enter moves on to the replacement) and Escape closes. A pattern that
doesn't compile, or none with no find query, says why under the field when you press Enter, not while you type.
A replace counts what it would change, with the first change ("Would replace 2: a to _"), unless the selections hold
more than 4 MB. A key bound in `keymap.json` with a pattern runs at once:
`"alt+d": { "select_matches": { "pattern": "\\d+" } }`.

Agents get each command with its arguments and an answer saying what it did. `preview` lists the edits a replace
would make (at most 100) without making them:

```sh
swala --remote split_lines
# {"selections_before":1,"selections":30,"changed":0,"text":"1 selection, now 30"}
swala --remote replace_in_selections '{"pattern": "(\\w+)=(\\d+)", "with": "$2=$1", "preview": true}'
# {..., "changed":2, "text":"Would replace 2", "preview":[{"from":0,"to":3,"old":"a=1","new":"1=a"}, ...]}
```

Piping the selections through a shell command is [swala#53](https://github.com/forinda/swala/issues/53).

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
  The defaults bind `ctrl+k ctrl+i` (`show_hover`), so a plain `ctrl+k` of yours needs `"ctrl+k ctrl+i": null` too.

## Themes

A theme has a light and a dark variant, and swala draws the one the desktop's color scheme asks for, switching as it
changes (dark when the desktop has no preference). Only the colors change: what the highlighters worked out stays.

Pick one with `theme` in config.json:

- `default` (the default): swala's light theme in the light scheme, its dark one in the dark.
- `dark` or `light`: that one always.
- a theme's name: `"theme": "mine"` reads `mine-light.json` and `mine-dark.json` from `~/.config/swala/themes/`
  (`$XDG_CONFIG_HOME/swala/themes/` when that's set). A single `mine.json` serves both, and swala says so once.
- `{ "light": "paper", "dark": "night" }`: a theme for each.
- a plugin's theme: `"theme": "sea:ocean"` names it in full; `"ocean"` alone works while only one source has it.
  Your own `themes/` come first, then the plugins turned on, then the machine's and the shipped ones. If its plugin
  is removed or turned off, the default is drawn, said once, until it's back; the settings window shows it as
  missing, with Reset.

Themes are also read from `themes/` beside the shipped and the machine's `config.json` (`/usr/share/swala/themes/`,
`/etc/xdg/swala/themes/`), yours first: a file of yours with the same name replaces theirs, and a file can inherit
one from another folder. A name swala can't use falls back to `default`'s variant, with a warning.

A theme file:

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

- `inherits`: `dark`, `light` or another theme file; everything the file doesn't set comes from it. A plugin's
  theme inherits only the presets or a file in its own folder.
- `title` and `author`: optional; the settings window lists the theme by them.
- `variant`: `light` or `dark`, which of a pair the file is; left out, it's what it inherits.
- `palette`: names for colors, usable anywhere a color goes.
- `ui`: the window's colors: `background`, `surface`, `text`, `text_muted`, `accent`, `caret`, `selection`,
  `selection_unfocused`, `border`, `control`, `control_hover`, `on_accent`, `scrollbar`, `scrollbar_hot`.
- `syntax`: a color, or `color`, `bold` and `italic`, for a kind of token (`keyword`, `string`, `comment`, `function`,
  `type`, `heading`...) or any capture name. Colors are `#rrggbb` or `#rrggbbaa`.

A mistake in the file (a key swala doesn't know, a bad color) is logged with its place, `syntax.string`, and
left out; the rest still applies. A file that isn't JSON falls back to dark, with a warning. A syntax color that
reads at less than 4.5:1 on the theme's background (WCAG 1.4.3) is logged with the variant, its name, both colors and
the ratio: `theme sea (dark): syntax.keyword: #7a2bd9 on #111111 is 2.9:1`.

## Git

swala reads git repositories itself ([swala#20](https://github.com/forinda/swala/issues/20)), with no libgit2 and
without running `git`:

- **Finding one:** from a folder, the nearest `.git` at or above it. It can be a folder with a `HEAD` and an
  `objects` folder, or a file saying `gitdir: <path>`, as linked worktrees and submodules have. A worktree's `commondir` names the repository that
  holds its objects and branches.
- **Refs:** HEAD and branches, loose files over `packed-refs`, symbolic refs followed five deep, as git does. A
  ref's name is checked before any file is opened, so a hostile `HEAD` can't name a path outside the repository.
  A ref file that is itself a link is followed, as git follows it.
- **Objects:** from packs first, through their `.idx` files (version 2), then loose files. A delta is followed
  back to its base and applied up again. Bases met on the way are kept in a small cache, as git keeps them, since
  neighbouring objects share them. Packs are mapped rather than read, except on Windows
  or past 64 packs, where they are read whole.
- **The index:** versions 2, 3 and 4, with version 4's compressed paths and the extended flags.

Everything is read as untrusted: lengths and offsets are checked, each pack entry's zlib checksum and the index's
SHA-1 too, so damage there is an error, never a crash or wrong bytes. A pack's own SHA-1 isn't checked, and objects
aren't hashed back to their ids as they are read, which git doesn't do either. The tests read a repository made by
git and hash every object back to its id. They also flip bytes of packs, indexes and deltas, and every object read
from a damaged pack is either an error or hashes to its id.

**Speed.** The bar is git itself. Reading HEAD's tree and every blob, from a fresh start each time
(`git_read_head`), against `git cat-file --batch` given the same objects and against `git archive HEAD`, best of
five on an AMD Ryzen 5 5600G:

| Repository | Objects | swala | `git cat-file --batch` | `git archive` |
|---|---|---|---|---|
| angular (685 MB `.git`) | 14,472 | 404 ms | 408 ms | 389 ms |
| vite (77 MB) | 3,754 | 36 ms | 60 ms | 50 ms |
| swala (12 MB) | 217 | 19 ms | 31 ms | 30 ms |

Pack entries are inflated with Zig's standard library, straight into the result. zui's inflate was a quarter
slower than git on angular, so swala doesn't use it for packs until it catches up.

### Status

What changed is worked out as `git status --porcelain -uall` would say it
([swala#21](https://github.com/forinda/swala/issues/21)), each path with a staged and an unstaged change:

- **Staged:** HEAD's tree, flattened, against the index: added, deleted, modified (another blob or mode), type
  changed (a file became a link or back), unmerged (a merge left stages).
- **Unstaged:** each tracked file looked at with `lstat`. If its size, times, inode and executable bit are what the
  index recorded, it hasn't changed and isn't read. A file written no earlier than the index itself may have
  changed within the same tick ("racily clean", as git calls it), so it is hashed and compared, as is any file whose
  stat data differs. The files are checked on worker threads.
- **Untracked:** the project walk in git's view: `.gitignore` files, `info/exclude` and the global ignore file, but
  not `.ignore` files, and links listed. Files the index tracks are skipped before any ignore rule is tried, as git
  skips them.

The tests make a repository with git that has a change of every kind, write its work tree, and compare swala's
output with git's line for line. Against git on real repositories, best of several runs on the same machine, with
the file cache warm:

| Repository | Tracked files | swala | `git status --porcelain -uall` |
|---|---|---|---|
| angular | 11,729 | 35 ms | 46 ms |
| vite | 2,841 | 9.6 ms | 17.6 ms |
| swala | 199 | 1.4 ms | 7.3 ms |

## Limits

- Git status: no clean or smudge filters and no line-ending conversion, so a file git converts on checkout reads as
  modified. Submodules aren't looked into. The index isn't refreshed, so files whose stat data changed are hashed
  again each time. Every untracked file is listed, never a folder standing for all of them.

- No settings file yet: key bindings and fonts are set in code or environment variables.
- A file changed on disk can't be reloaded or merged yet.
- A file's own line endings aren't looked at: a CRLF file with no `eol` in `.gitattributes` gets LF lines.
- Right-to-left lines over 4096 bytes still place carets by column.
- Decorations: hints go after the line's end, not between characters (inlay hints wait for text layout). They put
  no marks on the scrollbar, and one tooltip shows at a time, on one line. With line numbers off there are no gutter
  icons. Decorations aren't tied to a file or a version: they go to the file shown, at the offsets given.
- Find: selecting every match and replacing all search the whole file at once, which pauses on a huge file. While
  a big file is still being searched, the count can't say so: it shows "No results" until the first match is found
  ([forinda/z-ui#628](https://github.com/forinda/z-ui/issues/628)).
- Screen readers read the controls, not the text yet ([forinda/swala#54](https://github.com/forinda/swala/issues/54)).
- An untitled document saved under a name keeps the colors it started with (none) until swala starts again.
- Project search: no list of open files to switch between yet, and nothing closes them. Results are capped at
  10,000 matches: the rest are counted, and Replace all leaves them alone (it says how many). The replacement
  preview fills groups from the match's line only.
  Scrollbar marks are placed by byte, so they drift on files whose lines differ much in length.
- Language servers: Linux only, at most 8 at once, one workspace folder (where swala was started). Files over
  16 MiB aren't sent to them. Hover text shows as the server wrote it (Markdown's marks too), and the tooltip shows
  its first line only. No completion, rename or code actions yet.
- Git: reading only, so far: no status, diffs or gutter marks yet. SHA-256 repositories, alternates, split and
  sparse indexes and reftable aren't read, and pack index version 1 (git before 1.5.2) isn't either.
- Highlighting knows JSON, Zig and Markdown only. The Zig grammar lags Zig 0.17, so some newer syntax shows as
  plain. Colors come from the theme, but its bold and italic aren't drawn yet, and lines with
  right-to-left text are drawn plain.

swala's code is in its own repository, [forinda/swala](https://github.com/forinda/swala).
