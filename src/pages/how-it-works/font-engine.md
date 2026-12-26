---
title: "Font engine"
description: "zui reads TrueType and OpenType fonts itself, with no FreeType or HarfBuzz: what it supports, how fonts are found, and its limits."
group: "Layers"
order: 7
---

# Font engine

zui reads font files itself, with no FreeType or HarfBuzz. Font files are untrusted input: a malformed one is an
error, never a crash.

## What it supports

- **TrueType and OpenType:** `.ttf`, `.otf` and `.ttc` collections, with outlines from `glyf` or CFF/CFF2.
- **Glyph rasterizing:** anti-aliased at any size, positioned to a quarter pixel, and cached.
- **Kerning:** from GPOS, or the older `kern` table. It matches HarfBuzz on the fonts tested.
- **Ligatures and contextual alternates:** GSUB, including code ligatures in JetBrains Mono, Fira Code and Iosevka.
  It matches HarfBuzz glyph for glyph on 36 fonts, and can be turned off per font.
- **Scripts:** text is cut into runs of one script, each shaped and kerned with that script's features
  ([below](#scripts)).
- **Marks and positioning:** GPOS places combining marks on their letters and on each other, and joins cursive
  glyphs ([below](#marks-and-positioning)).
- **Joining scripts:** Arabic, Persian, Urdu, Syriac and other joining scripts take their initial, medial, final and
  isolated forms ([below](#joining-scripts-arabic)).
- **Indic scripts:** Devanagari, Bengali, Gurmukhi, Gujarati, Oriya, Tamil, Telugu, Kannada and Malayalam are
  reordered and shaped syllable by syllable ([below](#indic-scripts)).
- **Universal Shaping Engine:** Sinhala, Tibetan, Balinese, Javanese and the other scripts HarfBuzz gives its USE
  shaper are shaped the same way, by one grammar for all of them ([below](#universal-shaping-engine)).
- **System fonts:** zui scans the XDG font directories, reads family and style names, and resolves a font setting
  (families in order of preference) to a list of faces. The list of fonts is cached between runs
  ([below](#finding-system-fonts)).
- **Fallback:** each character uses the first font in the list that has it, so CJK, emoji and symbols show even when
  the main font lacks them.
- **Bundled fonts:** JetBrains Mono (Regular, Bold and Italic) and Inter (OFL 1.1) are built in, so an app has text
  without any system fonts. Only the faces an app uses end up in its binary.
- **Bold and italic:** a family's own bold and italic faces, or ones made up from its regular face
  ([below](#bold-and-italic)).
- **Colour emoji:** CBDT/CBLC bitmap glyphs, COLRv0 layers and COLRv1 paint graphs, from the system's emoji font
  ([below](#colour-emoji)).
- **Variable fonts:** any instance of a font's axes, weight, width, slant and the rest
  ([below](#variable-fonts)).

## Finding system fonts

A font setting names families (`"JetBrains Mono, Noto Sans CJK JP, monospace"`), so zui needs a catalog of the fonts
on the system: every face's family, style and file. Making one means opening every font file and reading its `name`
table, about 1,100 files and 4.6 MB read on a desktop with the usual Noto fonts, 12 to 18 ms with the files in the
page cache and a few hundred ms without. An app keeps the catalog between runs with `scanCached`:

```zig
const d = zui.fonts.discovery;
var arena: std.heap.ArenaAllocator = .init(gpa);
defer arena.deinit();
const font_dirs = try d.linuxDirs(arena.allocator(), .{
    .home = env.get("HOME"),
    .xdg_data_home = env.get("XDG_DATA_HOME"),
    .xdg_data_dirs = env.get("XDG_DATA_DIRS"),
});
var app_dirs = try zui.paths.dirs(gpa, env, "org.example.App");
defer app_dirs.deinit(gpa);
var catalog = try d.scanCached(gpa, io, font_dirs, app_dirs.cache);
defer catalog.deinit();
var sources: std.ArrayList(d.Source) = .empty;
defer sources.deinit(gpa);
try d.resolve(gpa, &catalog, setting, .bundled_mono, &sources);
var loaded = try d.load(gpa, io, sources.items, env.get("HOME"));
defer loaded.deinit();
```

**How the cache stays right.** The cache, `fonts.cache` in the [app's cache directory](/guide/settings#where-files-go),
holds the catalog and the modification time of every directory scanned and of every font file found, with its size.
Before using it, zui checks each with a `stat`, as fontconfig checks its caches by directory times: a font added or
removed changes its directory's time, a font rewritten in place changes its own. Nothing is opened. Any difference,
or a cache written for another list of directories, is a full scan, and the new catalog is written back for next
time. `catalog.cached` says which it was. A scan that couldn't read a directory or a font
(permissions, an I/O error) isn't cached, so the next launch tries again; a font-named link whose target is missing is
recorded as missing, and its target appearing is a scan.

**A time too close to the scan isn't trusted.** Filesystems keep times only so finely (FAT to 2 seconds, NTFS to its
clock tick, and some update a directory's time late), so a font changed just after a scan can carry the time the cache
recorded. Any directory or font whose time is within 2 seconds of the scan is written to the cache as too new to trust,
and the next run scans again, as Git handles "racily clean" files. Once it is older than that, the next scan's cache
trusts it.

**A damaged cache is a scan, never a crash.** The cache is untrusted input like any file: it is read only if it is a
regular file under 16 MB (a FIFO there would make a read wait), its CRC-32 must match, and every length, count and
index is checked before anything is used. A cache that can't be read or written (no cache directory, a read-only
disk) is logged at `debug` and the scan goes on. A new cache is written to an unnamed file and renamed over the old
one, so another instance of the app never reads half of one.

**Faces load when used.** `load` maps the chosen font files into memory instead of reading them: parsing a face reads
its table directory and a few small tables, and the rest of the file (outlines, a CJK font's 20 MB of glyphs) is read
by the system a page at a time as glyphs need it.

On that desktop, with the setting above and the files in the page cache:

| | Before | Cached |
|---|---|---|
| Finding fonts | 12 to 18 ms, 4.6 MB read | 3.6 ms, 134 KB read (the cache) |
| Loading the three faces | 12 to 18 ms, 21 MB read | 0.15 ms, nothing read |
| From start to the first frame (headless) | 24 to 40 ms | 4.2 to 5.3 ms |

## Light autohinting

At small sizes a lowercase letter's top often falls in the middle of a pixel row, which then comes out half covered
and blurry. zui takes the first step of [FreeType's light autohinter](https://freetype.org/autohinting/hinter.html):
up to `ui.glyphs.hint_max_px` (20 px by default; 0 turns it off), each outline is scaled vertically so the font's
x-height lands on a whole pixel, rounded up from 3/8 of a pixel as FreeType does; an x-height under 2 px is left as
it is, too small to snap. The baseline already is on one, so the baseline and the x-height end on pixel edges (round
letters such as "o" overshoot both a little, and those overshoots aren't snapped). The size checked against
`hint_max_px` and drawn is the glyph cache's, rounded to 1/64 px, and changing either setting repaints the window.

- **Vertical only.** Nothing moves sideways: advances, glyph positions, layout and hit testing are the same hinted or
  not.
- **Where the x-height comes from:** the font's OS/2 table
  ([`sxHeight`](https://learn.microsoft.com/typography/opentype/spec/os2#sxheight)), otherwise measured from the top
  of its 'x' when the font is added. A font with neither is drawn unhinted.

Inter's x-height, in pixels, unhinted and hinted:

| Size | Unhinted | Hinted |
|---|---|---|
| 11 px | 6.005 | 6 |
| 12 px | 6.55 | 7 |
| 13 px | 7.10 | 7 |
| 14 px | 7.64 | 8 |

The whole outline is scaled at once. There are no blue zones (cap height, ascenders and overshoots snapped on their
own) and no stem snapping, so capitals and ascenders stretch with the x-height, by up to about 7% at 12 px. The
renderer's [text contrast and gamma](/how-it-works/renderer#text-contrast-and-gamma) works alongside it, on the
coverage.

## Bold and italic

A face can name its family's bold, italic and bold italic faces (`Face.styles`). Text asks for a style by byte range:
the same spans that colour a highlighted line (`run.Colored`) carry a `style`, and a run shaped with them
(`Frame.textRunStyled`) takes each code point from the face for its style. A theme's syntax styles
(`TokenStyle.bold`, `.italic`) go straight into those spans.

```zig
const bold = try zui.Font.parse(zui.fonts.mono_bold);
const italic = try zui.Font.parse(zui.fonts.mono_italic);
const styles: zui.text.Styles = .{
    .bold = .{ .font = &bold, .id = try ui.glyphs.addFont(bold) },
    .italic = .{ .font = &italic, .id = try ui.glyphs.addFont(italic) },
};
const faces = [_]zui.text.Face{.{ .font = &mono, .id = mono_id, .styles = &styles }};

// In a frame: "fn" bold, the rest plain.
const spans = [_]zui.text.run.Colored{.{ .start = 0, .end = 2, .color = keyword, .style = .{ .bold = true } }};
const run = try f.textRunStyled(&faces, "fn main", 14, .ltr, &spans);
try zui.text.run.drawColored(&f.list, f.arena, run, x, baseline, text_color, &spans, left, right);
```

Where a family has no face for a style, zui makes one up from the nearest face it has, after FreeType's
[`FT_GlyphSlot_Embolden` and `FT_GlyphSlot_Oblique`](https://freetype.org/freetype2/docs/reference/ft2-glyph_retrieval.html):
bold widens each glyph's ink by an em/24 (FreeType's strength) to the right only, italic slants it 12°. FreeType's
embolden also grows glyphs upward and widens their advance; zui's doesn't. Bold italic is the italic face made
bold, else the bold face slanted, else both made up: a real italic is kept, as its letters change shape where a slant
only leans them. The glyph cache keeps made-up glyphs apart from plain ones. A made-up bold keeps the advance of the face it's made
from (the italic's, for a bold italic made from it), so monospaced code stays on its column grid; a style change ends a ligature.

zui bundles JetBrains Mono's Bold (278 KB) and Italic (277 KB), for code. Its bold italic and Inter's bold and
italic are made up: each would add about 280 KB (Inter's 410 KB) to every app that uses it.

## Scripts

A font can shape each script differently: its GSUB and GPOS tables list scripts (`latn`, `grek`, `cyrl`, `arab`...),
each naming its own features. So zui cuts text into runs of one script before shaping, following
[UAX #24](https://www.unicode.org/reports/tr24/):

- Every code point has a Script (Latin, Greek, Common, Inherited...) and its Script_Extensions (the scripts it is
  used with), from tables generated from the Unicode Character Database and checked against its files.
- Combining marks (Inherited) stay with their base. Spaces, digits and punctuation (Common), and unassigned and
  private-use code points (icon fonts), join the run they're in; at the start of the text they join the first script
  after them, and text that is all Common is one Common run.
- A character with Script_Extensions joins a run whose script is among them: a run keeps the set of scripts every
  character so far allows and narrows it, so an ideographic comma before Hiragana is Hiragana.
- A closing bracket takes the script of the run its opening bracket was in, so in `мир (hello) мир` both brackets
  are Cyrillic, as ICU and HarfBuzz pair them.

```text
"Hello Привет (мир) Γειά"
 └latn─┘└cyrl──────────┘└grek┘     spaces go with the run before them
```

Shaping ([run.zig](https://github.com/forinda/z-ui/blob/main/src/ui/text/run.zig)) splits text by script as well
as by font and direction. Each run's script names its OpenType tags (`zui.text.script.otTags`: the ISO 15924 code
lowercased, a few older tags such as `kana`, and Indic's newer `dev3`, `dev2` before `deva`). The font's entry for
the first tag it has gives the run's GSUB features and its `kern` features, else `DFLT`, `dflt` or `latn`, as
HarfBuzz picks; a Common run takes `DFLT`. Kerning is found once per run (`kern.Kerning`) and isn't applied across a
change of script.

`zui.text.script` is public: `of(cp)`, `extensions(cp)`, `otTags(script)` and `Iterator` (runs of `start`, `end`,
`script`) for apps that lay out text of their own.

```zig
var it: zui.text.script.Iterator = .init("Hello Привет");
while (it.next()) |r| std.debug.print("{d}..{d} {t}\n", .{ r.start, r.end, r.script });
// 0..6 latn
// 6..18 cyrl
```

This is where scripts with their own shapers come in: Arabic joining ([below](#joining-scripts-arabic)) and Indic
reordering ([below](#indic-scripts)) work on one run of one script.

## Joining scripts: Arabic

In Arabic, Persian, Urdu, Syriac, N'Ko, Mongolian and a few other scripts, letters join their neighbours, and each
letter has up to four shapes: isolated, initial (joined to the next letter only), medial (joined on both sides) and
final (joined to the one before). Which shape a letter takes depends on what is around it, so zui works it out before
the font is asked ([joining.zig](https://github.com/forinda/z-ui/blob/main/src/ui/text/joining.zig)):

- Every character has a Joining_Type from the Unicode Character Database
  ([ArabicShaping.txt](https://www.unicode.org/Public/17.0.0/ucd/ArabicShaping.txt), generated into a table):
  dual joining (beh joins both ways), right joining (alef joins only to the letter before it), left joining,
  non-joining (a space, ZWNJ), join causing (tatweel and ZWJ join both ways) and transparent (vowel signs and other
  marks are passed over, so a fatha doesn't break a word).
- A state machine walks each script run in logical order, before bidi reorders anything, and gives each letter its
  form; a letter can change the one before it (an isolated beh becomes initial once the next letter joins it). It is
  HarfBuzz's Arabic state machine, Syriac's extra Alaph forms (`fin2`, `fin3`, `med2`) included, and its results are
  the test data.
- Each glyph carries its form into GSUB. The font's features apply in HarfBuzz's order, a stage each: `ccmp` and
  `locl`; `isol`, `fina`, `fin2`, `fin3`, `medi`, `med2`, `init`, each only to the glyphs of its form; `rlig` (the
  required lam-alef); `rclt` and `calt`; then `mset`, `liga` and `clig`. GPOS then puts the marks on their letters
  and joins cursive fonts' letters pen to pen.

```text
"بيت" (bayt, house)   ب init · ي medi · ت fina      joined: بيت
"لا"                   ل init · ا fina → rlig        one lam-alef glyph
"می‌خواهم"            the ZWNJ after می breaks the join; it draws nothing
```

The forms are found over the whole run, so a letter that falls back to another font, or a change of direction inside
the run, doesn't change which letters join. Text shows right to left as bidi says; a letter and its marks are drawn
from the letter's pen, as HarfBuzz lays them out, so a font whose lam-alef is two glyphs (Noto Naskh Arabic's alef
has no advance) draws them over each other. A lam-alef that is one glyph still has two caret places: hit testing
splits its width between the two letters, from the right.

Invisible controls (ZWNJ, ZWJ, the bidi marks, variation selectors, tags) are drawn as the font's space with no
advance, as HarfBuzz hides them, whatever glyph the font gives them.

No Arabic font is bundled: name one in the app's fonts (Noto Sans Arabic, Noto Naskh Arabic, Vazirmatn) or rely on
the system's fallback. Text in a font without the Arabic features, or without Arabic at all, still draws, unjoined.

## Indic scripts

In Devanagari and the scripts like it, what is typed isn't the order things are drawn. "कि" is typed ka then the
vowel sign i, but the sign is drawn before the ka; "र्क" is typed ra, virama, ka, but the ra becomes a small hook
(the reph) drawn above the end of the syllable; "क्ष" is two consonants joined by a virama that the font draws as one
conjunct. zui does what HarfBuzz's Indic shaper does, for Devanagari, Bengali, Gurmukhi, Gujarati, Oriya, Tamil,
Telugu, Kannada and Malayalam ([indic.zig](https://github.com/forinda/z-ui/blob/main/src/ui/font/indic.zig)):

- **Categories.** Each character gets a shaping category (consonant, vowel, vowel sign, virama, nukta, joiner...) and
  a position (before the base, above, below, after), from Unicode's Indic_Syllabic_Category and
  Indic_Positional_Category, as HarfBuzz derives them ([text/indic.zig](https://github.com/forinda/z-ui/blob/main/src/ui/text/indic.zig)).
- **The text first.** A vowel sign in two parts (Bengali ো, Tamil ொ) is split into its parts, the left one drawn
  before the consonant; nukta letters Unicode keeps apart are split too; nukta goes before virama. A vowel sign after
  a vowel it would read as another vowel (अ + ा reads as आ) gets a dotted circle between them.
- **Syllables.** The text is cut into syllables by HarfBuzz's grammar: a consonant cluster with its vowel signs and
  marks, a vowel and its marks, a standalone sign. A sign with nothing to sit on is a broken cluster and gets a
  dotted circle (◌ि), as in every shaper.
- **Reordering.** In each syllable the base consonant is found (the last one that doesn't take a below or after
  form, asked of the font), a reph is noted, vowel signs drawn on the left move before the base, and the font's
  features apply a stage each: `nukt`, `akhn`, `rphf`, `rkrf`, `pref`, `blwf`, `abvf`, `half`, `pstf`, `vatu`,
  `cjct`, some only at the glyphs they're for. Then the left vowel signs move after any half forms, the reph to its
  script's place, and `init`, `pres`, `abvs`, `blws`, `psts` and `haln` apply within each syllable. GPOS places the
  marks and kerns, past marks as each lookup says.

```text
"कि"        ि क                 the vowel sign drawn first
"र्क"       क + reph above       ra and virama become the reph
"क्षत्रिय"   क्ष, त्रि, य          conjuncts from the font's akhn, half and blwf
```

The clusters, used for carets and selections, merge as HarfBuzz merges them: a syllable whose glyphs moved is one
cluster. It is checked against HarfBuzz 12.3.2 glyph for glyph, cluster for cluster and position for position, on
Noto Sans fonts for all nine scripts: words, and strings made at random from each script's characters.

Limits: fonts with only the old Indic tags (`deva` and not `dev2`) take HarfBuzz's old-spec path, which isn't
checked against it; a sign after a joiner can differ from HarfBuzz. A font made for the Universal Shaping Engine
(`dev3`...) is shaped by it ([below](#universal-shaping-engine)). No Indic font is bundled: name one in the app's
fonts (Noto Sans Devanagari...) or rely on the system's fallback.

## Universal Shaping Engine

Most of the world's other Brahmi-derived scripts work like Devanagari: a vowel sign drawn before the consonant it
follows, a repha, stacked consonants, marks above and below. Microsoft's
[Universal Shaping Engine](https://learn.microsoft.com/typography/script-development/use) (USE) shapes them all with
one grammar, and HarfBuzz gives it Sinhala, Tibetan, Balinese, Javanese, Brahmi, Tai Tham, Chakma, Batak, Sundanese
and about eighty more. zui does what HarfBuzz's USE shaper does
([font/use.zig](https://github.com/forinda/z-ui/blob/main/src/ui/font/use.zig)):

- **Categories.** Each character gets a USE category (base, halant, repha, pre-base vowel, above-base vowel modifier,
  final consonant...), derived from Unicode's Indic_Syllabic_Category, Indic_Positional_Category, joining type and
  general category as HarfBuzz derives them, with Microsoft's additions
  ([text/use.zig](https://github.com/forinda/z-ui/blob/main/src/ui/text/use.zig)). Generated tables, checked against
  HarfBuzz's for every code point.
- **The text first.** A vowel after a vowel it would read as another vowel (Sinhala අ + ා reads as ආ) gets a dotted
  circle between them. Letters are decomposed where the font has the parts, marks put in canonical order, and a mark
  composed back onto its letter where the font has the whole (Balinese ᬅ + ᬵ as ᬆ); two-part vowel signs (Sinhala
  ො) stay in parts.
- **Syllables.** HarfBuzz's USE grammar cuts the text into clusters: standard ones (a base with its medials, vowels
  and finals), ones ending in a virama or a sakot, number and hieroglyph clusters, symbols. A sign with nothing to sit
  on is a broken cluster and gets a dotted circle.
- **Stages.** `locl`, `ccmp`, `nukt`, `akhn`; `rphf` on the syllable's first glyphs (what it substituted is a repha);
  `pref` (what it substituted acts as a pre-base vowel); `rkrf`, `abvf`, `blwf`, `half`, `pstf`, `vatu`, `cjct`.
  Then the reordering: the repha moves to just before the first post-base glyph, pre-base vowels to the start of the
  syllable (or after its last halant), their clusters merged. Then `isol`, `init`, `medi`, `fina` by each syllable's
  place among its neighbours, then `abvs`, `blws`, `haln`, `pres`, `psts` with the usual features, and GPOS.

A font made only for the default script (`DFLT`) gets the default shaper, as in HarfBuzz. It is checked against
HarfBuzz 12.3.2 glyph for glyph, cluster for cluster and position for position, on 22 Noto fonts (Sinhala, Tibetan,
Balinese, Javanese, Batak, Chakma, Tai Tham, Sundanese...): words, and strings made at random from each script's
characters.

### Khmer and Myanmar

HarfBuzz shapes these two with shapers of their own, and so does zui
([font/khmer.zig](https://github.com/forinda/z-ui/blob/main/src/ui/font/khmer.zig),
[font/myanmar.zig](https://github.com/forinda/z-ui/blob/main/src/ui/font/myanmar.zig)). Each character's category
comes from the same Indic tables, with HarfBuzz's Khmer and Myanmar additions (vowel signs by where they sit, the
robat, the asat, the medials, the Pwo tones); each script's syllable grammar is HarfBuzz's, and a sign with nothing
to sit on gets a dotted circle.

- **Khmer.** The two-part vowel signs (ើ, ោ...) are split into their pre-base part and the sign. In each syllable a
  coeng Ro (្រ) moves before the base with `pref` on it and `cfar` on what follows, a pre-base vowel moves to the
  start, and `blwf`, `abvf`, `pstf` apply to everything after the first glyph. `locl`, `ccmp` and those features run
  together within each syllable, then `pres`, `abvs`, `blws`, `psts` with `clig` (required by Khmer's spec).
- **Myanmar.** `locl` and `ccmp` first; then the kinzi (င်္) moves after the base, the medial Ra (ြ) and the pre-base
  vowel (ေ) before it, below-base vowels and marks into their order, and several pre-base vowels keep the order they
  were typed in. Then `rphf`, `pref`, `blwf`, `pstf` one at a time within each syllable, and `pres`, `abvs`, `blws`,
  `psts` with the usual features. A font made for the old `mymr` script tag (from before Myanmar's shaping spec),
  `DFLT` or `latn` gets the default shaper, as in HarfBuzz.

A mark that GSUB ligated around now goes on its own component of the ligature in GPOS (mark-to-ligature), and a
default ignorable the font substituted (a ZWJ it draws) stays drawn, as HarfBuzz does. Both shapers are checked
against HarfBuzz 12.3.2 glyph for glyph on Noto Sans Khmer and Noto Sans Myanmar: words, and strings made at random
from each script's characters.

Limits: the USE scripts
that join (Mongolian, N'Ko, Adlam, Hanifi Rohingya, Sogdian...) take their joining forms as Arabic does but aren't
given USE's syllables. No font for these scripts is bundled: name one in the app's fonts or rely on the system's
fallback.

## Marks and positioning

A combining mark is a glyph of its own: `x` then U+0301 is two glyphs, the acute drawn by itself at the pen. The font
says where it goes: GPOS puts an anchor on each letter ("marks of class *top* go here") and one on each mark ("my
attachment point is here"), and the mark is moved so the two meet
([gpos.zig](https://github.com/forinda/z-ui/blob/main/src/ui/font/gpos.zig)). After GSUB, each run of one script and
font goes through the GPOS lookups of its `mark`, `mkmk`, `curs`, `dist`, `abvm` and `blwm` features (and the
script's required one), in the lookup list's order, each across the run:

- **Mark to base:** the mark's anchor on the anchor of the letter before the marks, for the mark's class.
- **Mark to mark:** a mark on the mark before it, a tilde over a circumflex in `x̂̃`; the font's mark filtering set or
  attachment class says which marks it looks past.
- **Mark to ligature:** a mark on a ligature, on its last component.
- **Cursive attachment:** one glyph's exit anchor joined to the next one's entry anchor, the pen moved to the join
  and the glyph raised or lowered to meet it, as Arabic and Nastaliq fonts join their letters.
- **Single and pair adjustment:** a glyph moved or its advance changed, alone or next to another.
- **Contexts:** any of these chosen by the glyphs around, matched as GSUB's contexts are (the same code).

Each glyph ends with an advance and an offset from its pen: a shaped run's glyphs keep their pen `x` and `advance`
and gain `dx` and `dy`, where the glyph is drawn from it. Marks (GDEF class 3) take no advance, as HarfBuzz does, so
the next letter starts after the base. A mark hangs from its base and a cursive glyph from its neighbour; once the
lookups are done each is resolved into an offset from its own pen, the base first, so a base moved by one lookup
takes its marks along.

```text
x, U+0301    [ x ]´        the acute at the pen, after the x (no advance)
after GPOS   [ x́ ]         moved by the x's top anchor less the acute's own
```

Carets and selections use the pen alone. A mark is part of its letter's grapheme cluster, so it never takes a caret
place of its own: in `x́y` the caret goes before the x, after the accent and after the y. Drawing and the renderer's
dirty rectangles use where the glyph is drawn, so a raised mark is repainted where it is.

A lookup is tried only at glyphs it can start at: its subtables' coverage tables are sorted, so their first and last
glyphs give a range, and a glyph outside it isn't tried; a lookup whose range misses every glyph in the run isn't
walked at all. Latin text without marks walks none of a font's mark lookups. Untrusted fonts are bounded: nested
lookups six deep, a mark's search for its base 64 marks back, attachment chains 64 long, and the work per run.

## Colour emoji

Emoji fonts draw a glyph in colour, not as one outline in the text's colour. zui reads the three ways Linux emoji fonts
use:

- **CBDT/CBLC** (Noto Color Emoji): a PNG per glyph, in strikes of one pixel size each (Noto has one, 109 px). zui
  takes the strike nearest the text's size, decodes the PNG with its own decoder and scales it into the glyph's box
  in linear light, averaging every source pixel when it shrinks it, as any image is drawn.
- **COLRv0 with CPAL** (Twemoji's COLR builds, Segoe UI Emoji): a glyph is a stack of other glyphs' outlines, each
  filled with a colour from the font's palette; a layer may ask for the text's own colour.
- **COLRv1** (Noto Color Emoji's COLRv1 build, icon fonts): a glyph is a graph of paints. A glyph's outline clips
  what it holds, transforms (translate, scale, rotate, skew, a matrix, about a centre or not) move it, layers stack,
  another colour glyph is reused whole, and fills are a palette colour or a gradient along a colour line, linear or
  radial. zui turns the graph into the renderer's own commands: each fill a path of the outline that clips it, in
  the fill's paint, an outline inside another clipping through a group. A glyph with v1 paint is drawn that way even
  when the same table has v0 layers for it, as the spec asks.

Either way the glyph cache keeps the result as a small image at that size, so an emoji is decoded or composited once.
Colour glyphs are drawn as they are: the [text contrast tables](/how-it-works/renderer#text-contrast-and-gamma) that weigh dark and light
text alike are for coverage, not colour.

**Picking the emoji font.** Put `emoji` after the text fonts in a font setting; it resolves to the system's colour
emoji font (one whose family says "emoji" first, Noto Color Emoji on most desktops), as CSS's `emoji` family does:

```zig
try d.resolve(gpa, &catalog, "Inter, emoji", .bundled_sans, &sources);
```

An emoji goes to the first face that has it in colour when it is shown as an emoji by default (Emoji_Presentation:
😀) or a VS16 follows it (❤️); a VS15 after it asks for a face that has it in no colour (text, as ❤︎). Other
characters take the first face that has them, as before.

**Sequences stay whole.** A family (👨‍👩‍👧, people joined by ZWJ), a skin tone (👍🏽), a flag (🇰🇪, two regional
indicators) or a keycap (1️⃣) is one grapheme cluster, and the emoji font draws it as one glyph through its GSUB
ligatures. So the font sees the sequence whole, a character inside a cluster stays in the cluster's font when that
font has it (a skin tone the text font also maps), and a variation selector the font doesn't map is left out of the
glyphs it matches, as HarfBuzz skips it. The joiners and selectors themselves draw nothing, and the caret steps over
the whole emoji.

**Untrusted fonts.** Every offset and count in the four tables is checked, a glyph has at most 256 layers, and a PNG's
size is read from its header and refused past 512 × 512 pixels before anything is decoded. A COLRv1 graph may loop
(a glyph reused inside itself) or fan out (layers that each name two more): it nests at most 64 deep and visits at
most 4,096 paints a glyph, else the glyph draws nothing. The parsers are tested on
every truncation and thousands of random byte changes.

## Variable fonts

A variable font is one file drawing a range of styles: Inter's weights from 100 to 900, Roboto Flex's widths. Its
`fvar` table lists the axes, each with a range and a default; the outlines and metrics stored are the default's, with
deltas saying how they move toward each end.

`Font.instance` takes values in the axis's own units and gives a font drawn there:

```zig
const inter = try zui.Font.parse(data);
const heavy = inter.instance(&.{.{ .tag = "wght".*, .value = 700 }});
const id = try ui.glyphs.addFont(heavy);
```

Each value is clamped to its axis and normalized to -1..1 around the default, then bent by `avar`'s maps. From
those coordinates every variation works out how much it applies (its region's peak, start and end on each axis),
and its deltas, times that, are added to:

- **outlines:** TrueType points through `gvar` (a point a variation doesn't name takes a delta inferred from its
  neighbours along the contour); a composite's component offsets; CFF2 charstrings through `blend`;
- **advances** through `HVAR`;
- **line metrics** (ascender, descender, line gap, x-height, underline) through `MVAR`.

An instance is a `Font` of its own sharing the file's bytes, registered in the glyph cache like any font, so its
glyphs are cached apart from the default's. Axes not named stay at their default; an instance of an instance starts
from the default again.

## Specs

- [OpenType specification](https://learn.microsoft.com/typography/opentype/spec/): `cmap`, `glyf`, `CFF`, `CFF2`,
  `GPOS`, `GSUB`, `kern`, `name`, `OS/2`, `CBDT`, `CBLC`, `COLR`, `CPAL`, `fvar`, `avar`, `gvar`, `HVAR`, `MVAR`; [script tags](https://learn.microsoft.com/typography/opentype/spec/scripttags)
- [UAX #24 Unicode Script Property](https://www.unicode.org/reports/tr24/)
- [UTS #51 Unicode Emoji](https://www.unicode.org/reports/tr51/): presentation and emoji sequences
- The Unicode Standard, [§9.2 Arabic and §9.3 Syriac](https://www.unicode.org/versions/latest/core-spec/chapter-9/)
  (cursive joining); Microsoft's
  [Developing OpenType fonts for Arabic script](https://learn.microsoft.com/typography/script-development/arabic)
- FreeType, [the autohinter](https://freetype.org/autohinting/hinter.html) and its
  [light hinting](https://freetype.org/freetype2/docs/reference/ft2-glyph_retrieval.html#ft_load_target_light)
- [The Type 2 Charstring Format](https://adobe-type-tools.github.io/font-tech-notes/pdfs/5177.Type2.pdf)

## Limits

- Light autohinting only: no blue zones or stem snapping ([above](#light-autohinting)).
- Bold and italic only: no weights in between (semibold, light). A system family's bold and italic faces aren't
  looked up from the font setting yet; the app names them in `Face.styles`, else they are made up. A made-up bold
  widens across only (thin horizontal bars stay thin) and keeps the regular advance, so it is a little tight in
  proportional text.
- Arabic and the other joining scripts are shaped. No `stch` (Syriac's stretched
  abbreviation mark), no Mongolian free variation selectors carrying a form, and no shaping from presentation forms
  (HarfBuzz builds joined forms for fonts without the features from the Arabic presentation forms they map): in such
  a font Arabic draws unjoined. ZWJ and ZWNJ are matched like any glyph in GSUB contexts (HarfBuzz looks past ZWJ in
  most).
- No Unicode normalization: `e` then U+0301 is `é` only where the font's GSUB composes it (Inter does), else an e
  with a positioned acute. HarfBuzz composes it whenever the font has `é`.
- A mark on a ligature goes on its last component (which component each mark followed isn't kept). Device tables and
  font variations don't adjust positions (GPOS device tables). Fonts without GDEF glyph classes have no marks (HarfBuzz makes them up from
  Unicode). Kerning reads the `kern` features' pairs only: kerning by context isn't applied.
- Variable fonts: no `HVAR` side bearings, and fonts without `HVAR` keep their default advances (gvar's phantom
  points aren't read); at most 16 axes can be set; `avar` version 2's variations aren't applied.
- Each script's default language system only: there is no way yet to say the text's language (Turkish, Serbian),
  which picks a script's other language systems. Brackets pair up to 32 deep; deeper, the outermost are forgotten.
- `text.width` and `text.draw` (no shaped run) kern with Latin's features and don't cut text by script.
- Colour emoji: Apple's `sbix` isn't drawn in colour; such fonts draw their outlines, if any. In COLRv1, a sweep
  gradient fills with its middle stop's colour, composite modes other than clear, source, destination and
  destination-over put the source over the backdrop, a radial gradient whose circles don't share a centre takes the
  start one's centre as its focus, and variable COLR is drawn at its default. Bitmap emoji are scaled from their strike, so
  above its size (109 px for Noto) they soften. A font's own glyph for a character and a variation selector (cmap
  format 14) isn't read: the character's usual glyph is used. No emoji font is bundled: without one on the system,
  emoji draw as the text font has them, or as boxes. `text.width` and `text.draw` don't pick a face by presentation;
  shaped runs do.
- Font discovery is Linux only.
- The font cache trusts modification times: a font changed twice within the filesystem's time resolution (a
  nanosecond on ext4, btrfs and xfs) is missed until the next change, as with fontconfig.
- A font file cut short by another program while an app has it mapped stops that app (`SIGBUS`), as with FreeType's
  mapped fonts. Package upgrades replace font files rather than rewrite them, so they are safe.

API: [zui reference](https://forinda.github.io/z-ui/).
