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
- **Key bindings** with chords (`ctrl+k ctrl+c`) and familiar defaults.
- **Safe saving.** swala writes a temp file and renames it over the old one, so a failed save never loses the old
  file. If someone else changed the file on disk since swala read it, the save refuses instead of overwriting.
- **Right-to-left text.** On lines with Hebrew or Arabic, carets, selections and clicks land where the letters are.
- **Search:** its own [regex engine](/how-it-works/regex), linear in time whatever the pattern.
- **Syntax highlighting** with [tree-sitter](https://tree-sitter.github.io/tree-sitter/) grammars, parsed on a
  thread of its own: typing never waits for it. Only the lines on screen are highlighted, so scrolling and redrawing a
  big file cost no more than a small one. Opening it is parsed whole once, before its colors show; after that, each
  edit reparses only what changed. Until the new parse is in, the old colors move with your edits. JSON, Zig and Markdown, with
  code blocks in Markdown highlighted in their own language. The language comes from the file's extension, else its
  first line (`#!`, or an Emacs or Vim modeline).

## Limits

- No settings file yet: key bindings and fonts are set in code or environment variables.
- A file changed on disk can't be reloaded or merged yet.
- Right-to-left lines over 4096 bytes still place carets by column.
- Highlighting knows JSON, Zig and Markdown only. The Zig grammar lags Zig 0.17, so some newer syntax shows as
  plain. Colors come from the theme's syntax styles, but their bold and italic aren't drawn yet, and lines with
  right-to-left text are drawn plain.

swala lives in this repository until it is ready for its own; its code is in
[`src/editor/`](https://github.com/forinda/z-ui/tree/main/src/editor).
