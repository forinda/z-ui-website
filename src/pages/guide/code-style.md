---
title: "Code style"
description: "What zig fmt can't check: file layout, names, doc comments, errors and untrusted input, memory, shortcuts and tests."
group: "Contributing"
order: 2
---

# Code style

`zig fmt` decides layout; everything below is what it can't check. The codebase is also meant for learning, so write
for a reader who knows Zig but not this layer.

**Files.** In this order:

1. The license header (see [License](/guide/contributing#license)).
2. A `//!` header: what the file does, the idea behind it in a few sentences, and a link to the spec it follows
   (Wayland protocol, OpenType table, Unicode annex, RFC).
3. Imports, then for a struct file `const Name = @This();` and its fields.
4. Public API, then private helpers.
5. `const testing = std.testing;`, test helpers, and the tests.

A file that *is* a type is named after it (`Window.zig`, `Font.zig`); a file of functions and small types is lower
case (`wire.zig`, `discovery.zig`). Test-only helpers live in their own file (`font/test_font.zig`) or at the bottom of
the file that uses them, never in public API.

**Names.** Zig's conventions: `TitleCase` types, `camelCase` functions, `snake_case` fields, variables and constants.
Spell words out; the few short names used everywhere are `gpa` (the general allocator), `io`, `px` (pixels), `cp`
(a code point). Locals may not shadow a file-level declaration, functions included, so pick distinct helper names.

**Doc comments.** Every `pub` declaration gets a `///` comment that says what it is or does, plus what the caller
needs and can't see from the signature:

- units: pixels or font units, logical or physical pixels, bytes or code points;
- ownership: "Borrows `data`", "Caller owns the returned slice", "Caller frees with `deinit`";
- when it fails or returns null.

Comments inside functions explain *why*; the code says *what*. Wrap comments at about 76 columns.

**Errors and untrusted input.** Use explicit error sets. Font files, opened files, clipboard data and compositor
messages are untrusted: check every length and offset, return an error (or a safe default like glyph 0) for anything
malformed, never read out of bounds or panic. A parser gets a test that feeds it every truncated prefix of a valid
input. `.?` and `unreachable` only where an earlier check makes them impossible; say which check in a comment if it
isn't on the line above.

**Memory.** Pass allocators in (`gpa` for long-lived data, the frame arena for per-frame data); no global allocators or
mutable globals. Types that own memory have `deinit`.

**Shortcuts.** A deliberate limit gets a `ponytail:` comment naming the limit and the way to lift it:

```zig
// ponytail: walks the list per code point; cache (cp → face) per run if
// long fallback lists show in profiles.
```

**Tests.** Test names are sentences about behavior (`"a flipped byte anywhere is caught"`), not function names. Prefer
real data built in the test (a font assembled in memory, an 8×8 bitmap drawn as text rows) over mocks. Tests that need
an OS feature are gated in `src/ui/root.zig`; everything else runs on Linux, Windows and macOS in CI.
