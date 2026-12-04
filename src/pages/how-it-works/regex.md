---
title: "Regex"
description: "swala's own regex engine: the syntax it takes and what it refuses."
group: "swala"
order: 2
---

# Regex

swala has its own regex engine for find and replace, project search and agent tools. It doesn't use PCRE, RE2 or any
other library.

- **Linear time.** Search time grows with the text, never explodes with the pattern. There is no catastrophic
  backtracking.
- **Unicode.** Matching goes by code point. `\d`, `\w` and `\s` cover every script, and `\p{L}` selects by general
  category.
- **Over the rope.** It searches a file in place, however large, without copying it.
- **Safe on any input.** Bad patterns give an error that says where and why. Bytes that aren't UTF-8 never crash a
  search; they just don't match.

## Syntax

The syntax follows Rust's regex crate and RE2:

| | |
|---|---|
| Classes | `.` `[a-z]` `[^...]` `[[:alpha:]]` `\d \w \s` `\D \W \S` `\p{L}` `\pN` `\P{Lu}` |
| Groups | `(...)` `(?:...)` `(?P<name>...)` `(?<name>...)`, alternation `a\|b` |
| Repetition | `* + ? {n} {n,} {n,m}`, lazy with a `?` after |
| Anchors | `^ $ \A \z`, word boundaries `\b \B` |
| Flags | `(?i)` case-insensitive, `(?m)` `^ $` at lines, `(?s)` `.` matches `\n`, `(?x)` spaces and `#` comments ignored; `(?i:...)` for part of a pattern |
| Escapes | `\n \t \r` and more, `\x41`, `\x{1F600}`, any punctuation (`\.`) |

## Not supported

Backreferences (`\1`), lookahead and lookbehind (`(?=`, `(?<!`…), atomic groups and possessive quantifiers. A
pattern that uses one gets an error naming it, never zero matches without explanation. Backreferences can't be
matched in linear time at all; lookaround can, and may come later.

One search is linear, but listing every match can take longer on some patterns: a search may read past its match
to rule out a longer one.

Also not yet: Unicode scripts (`\p{Greek}`), full case folding (`ß` matching `SS`), and matching bytes that aren't
UTF-8.
