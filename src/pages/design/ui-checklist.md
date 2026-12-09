---
title: "UI review checklist"
description: "The desktop UI review checklist: laws of UX, Figma's UI principles and the GNOME and KDE guidelines as one check each, mapped to what zui already does, and where the platforms disagree."
group: "Decisions and plan"
order: 4
---

# Desktop UI review checklist

What a reviewer checks in a zui widget, a zui example or a swala screen. Each line is one check that can be answered
by reading the code or running the app. The UI and accessibility reviewers (Claude Code agents in the z-ui and swala
repositories) read this page; people reviewing by hand can use it the same way.

zui ships on Linux first, so the GNOME and KDE guidelines are the rules. macOS and Windows come
[at the end](#later-macos-and-windows), for when zui runs there.

Where zui already does something, the check names it: review that the widget uses it, not that it reinvents it.

```text
Laws of UX + Figma's principles   (what any interface should do)
  └─ GNOME + KDE guidelines       (how a Linux desktop app does it)
      └─ zui                      (what the kit already gives: focus groups, Escape, contrast audit, motion…)
```

## Laws of UX and Figma's principles

From [Laws of UX](https://lawsofux.com/) and Figma's
[UI design principles](https://www.figma.com/resource-library/ui-design-principles/). Laws that don't turn into a
check in review (flow, cognitive bias, Parkinson's law) are left out.

### Laws of UX

- **Aesthetic-usability:** polish doesn't hide an unclear label or a missing state.
- **Choice overload:** a long list of options has search, grouping or a sensible default (zui's `combobox`
  filters as you type; the command palette ranks).
- **Chunking:** a long form is split into labelled sections or steps (`zui.Form`'s steps, `stepIndicator`,
  preference groups).
- **Cognitive load:** rarely used settings sit behind an expander or an advanced page (`beginExpander`,
  expander rows).
- **Doherty threshold:** work over about 400 ms shows progress or a busy state (`progress`, `spinner`,
  `Frame.setBusy`), and the frame loop never waits on it.
- **Fitts's law:** targets are at least the control height; frequent actions sit near the pointer or a window
  edge.
- **Goal-gradient:** a flow in steps shows where you are, step n of m (`stepIndicator`).
- **Hick's law:** few top-level choices; a long menu is split or grouped.
- **Jakob's law:** platform shortcuts, menu placement and dialog behaviour are the desktop's, not invented.
- **Common region:** related controls share a panel or a box (`panel`, preference groups).
- **Proximity:** space within a group is smaller than between groups; a label is nearer its own field than the
  next one.
- **Prägnanz:** icons read at 16 px.
- **Similarity:** the same function looks the same everywhere; different functions look different.
- **Uniform connectedness:** a tab is joined to its panel, a label to its control (`beginField`, the tab's
  underline).
- **Mental model:** words match the task, not the code; Save and Apply mean what they say.
- **Miller's law:** nothing asks the user to hold more than about seven items in mind without grouping.
- **Occam's razor:** of two designs that do the job, the one with fewer controls.
- **Paradox of the active user:** core actions are found without the docs: empty states say what to do,
  icon-only buttons have tooltips.
- **Pareto principle:** the common actions are the prominent ones.
- **Peak-end rule:** success and failure at the end of a task are handled on purpose: a confirmation, a clear
  error, never silence.
- **Postel's law:** input is accepted liberally (pasted spaces, other forms of the same value) and shown back
  normalized.
- **Selective attention:** one decision per dialog.
- **Serial position:** the important items come first or last.
- **Tesler's law:** complexity that can't go away is carried by the app, not handed to the user.
- **Von Restorff effect:** one primary action stands out; a destructive one is set apart (a `Style` in red, as
  the widgets example's destructive button).
- **Working memory:** values needed later stay on screen (a form's error summary lists what to fix).
- **Zeigarnik effect:** closing with unsaved changes asks first (`Ui.confirm_close`, `close_requested`);
  interrupted work can be restored.

### Figma's principles

- **Hierarchy:** the primary content and action dominate and come first in reading order (and Tab order).
- **Progressive disclosure:** detail appears when asked for.
- **Consistency:** the same control, label and shortcut for the same thing in every dialog.
- **Contrast:** critical and destructive actions are distinct, secondary ones muted.
- **Accessibility:** keyboard reachable, visible focus, contrast and an accessible name for every control
  ([WCAG 2.2](https://www.w3.org/TR/WCAG22/); see [Accessibility](#accessibility)).
- **Proximity:** destructive controls sit apart from the ones used often.
- **Alignment:** shared edges and the same padding throughout (`zui.layout`, the theme's spacing tokens; no
  hand-placed rects).
- **Every window size:** the window resizes; its minimum size is set (`setLimits`) and nothing breaks at it.
- **Show what is happening:** loading, success and error each have a state.
- **Clear copy:** buttons are verbs that say what happens ("Create account", not "Submit").
- **Shortcuts** for the common tasks.

## GNOME and KDE

From the [GNOME Human Interface Guidelines](https://developer.gnome.org/hig/) and the
[KDE Human Interface Guidelines](https://develop.kde.org/hig/). A line marked (GNOME) or (KDE) comes from that
guideline alone; the rest both say.

### Keyboard

- Everything works with the keyboard alone, in a Tab order that follows the layout (KDE: test with the mouse
  unplugged).
- Return activates, Space toggles, Escape closes or cancels.
- A group of options (radios, a toolbar, a segmented control) is one Tab stop, arrows move inside it: zui's
  focus groups (`Frame.beginFocusGroup`).
- Escape closes only the topmost popup or the innermost dialog: the widget sets and checks `Frame.escape_taken`.
- F10 opens the primary menu or the menu bar; the Menu key and Shift+F10 open the context menu (zui's
  `menuBar` and `contextMenu` do).
- Shortcuts are Ctrl+letter; Shift+Ctrl reverses (Ctrl+Z, Shift+Ctrl+Z); never Alt or Super alone as the
  modifier (GNOME).
- Every action has a shortcut or can be given one (KDE): actions are `zui.Action`s with a `Shortcut`, heard
  through `action.dispatch`.
- Access keys are underlined and unique within their menu (`&` mnemonics in `menuBar`).
- A shortcut doesn't steal keys from a focused text field (`action.dispatch` leaves typing and the field's own
  Ctrl keys alone).

### Pointer

- Nothing is only reachable by hover, double click, middle click or a context menu; each has another way in.
- Hover signals that something is interactive (KDE); the pointing hand only over links (KDE).
- Icon-only buttons have a tooltip, also shown on keyboard focus (zui's `tooltip` shows after Tab focuses its
  widget).
- Focus looks different from selection (KDE).

### Menus and header bars

- Header bar (GNOME): actions at the start, title in the centre, menus at the end.
- Primary menu (GNOME): Preferences, Keyboard Shortcuts, Help, About; no Quit.
- A menu bar once there are more than about 15 commands (KDE).
- Menus hold 3 to 12 items, submenus 3 to 6, never nested deeper (GNOME); zui's menus have one submenu level.
- Unavailable items are disabled, not hidden (KDE).

### Dialogs

- Buttons are specific verbs, never "OK"; Return is the affirmative unless it is destructive; Escape is
  Cancel.
- One dialog at a time; a dialog never opens another (KDE).
- An undo toast is preferred to a confirmation (GNOME; zui's `Toasts` carry an action button).
- Files are picked with the system's file dialog (`Frame.chooseFile`, the FileChooser portal).
- Focus goes into the dialog, stays there, and comes back where it was on close (zui's `beginDialog` does).
- Button order: see [where they conflict](#where-gnome-and-kde-conflict).

### Spacing and layout

- Small spacing within a group, large between groups; spacing from the theme's tokens (KDE's unit is an
  18 px grid).
- Works on a 1024×600 screen (GNOME).
- Radios for 3 choices or fewer, a combo box up to about 10, a list past that (KDE).
- A switch for a setting that applies at once (KDE; zui's `switch`, `switchRow`).

### Type

- Text in the theme's sizes, from the system font setting; no italics or all caps for emphasis (GNOME).
- Works with large text.

### Writing

- Header case (title case) for headings, buttons, menu items and tab labels; sentence case for checkboxes,
  radios, labels and full sentences.
- Tooltips: header case (GNOME), sentence case (KDE): see [where they conflict](#where-gnome-and-kde-conflict).
- "…" only when more input follows before the action happens.
- A screen reader reads the label and the type; labels aren't repeated (KDE).

### Accessibility

- Every control has a role, a name and its states in the semantic tree (`Frame.describe`), read over AT-SPI
  by Orca.
- Colour pairs pass the theme's contrast audit (`Theme.audit`, `expectReadable` in tests, `assertReadable` at
  compile time): text 4.5:1, edges and marks 3:1
  ([WCAG 1.4.3](https://www.w3.org/TR/WCAG22/#contrast-minimum),
  [1.4.11](https://www.w3.org/TR/WCAG22/#non-text-contrast)).
- Works in high contrast (`Theme.highContrast`, `Ui.high_contrast`, the desktop's setting).
- With animations off no UI transition animates (`Frame.reduceMotion`; animations through `Frame.animate` snap on
  their own); nothing blinks but the caret (KDE). App content is the app's: an animated image still plays, as in
  GNOME.
- Information isn't carried by colour alone.

### System integration

- Notifications only when needed, and everything they say is also in the window (GNOME; `Frame.notify`).
- A tray icon is a last resort (KDE); GNOME has none.
- Links and files open through the desktop (`Frame.openUri`, `openFile`), never a hard-coded program.
- The desktop's colour scheme, accent, contrast and motion settings are followed (`Ui.follow_system`).

## Where GNOME and KDE conflict

Reviewers don't decide these: they check the widget does what zui does today and leave the rest to the story that
decides.

| Question | GNOME | KDE | zui today |
|---|---|---|---|
| Dialog button order | Cancel left, affirmative right | affirmative left | no button row of its own; the app places buttons. No story yet. |
| Capitalization of tooltips | header case | sentence case | the app's strings; zui's own are header case ("Replace All"). No story yet. |
| Header bar or menu bar | header bar and a primary menu | menu bar when commands are many | both built (`titleBar`, `menuBar`, `toolbar`); actions declared once as `zui.Action`. No story yet for placing them per desktop. |
| Alt in shortcuts | never | access keys use Alt | the find bar's option toggles are Alt+C/W/R (VS Code's), only while it has focus. |
| Hiding unavailable commands | — | disable, don't hide | menus show disabled items; the command palette leaves them out. |
| Tray icon | none | last resort | [#390](https://github.com/forinda/z-ui/issues/390). |
| Close or quit | — | — | the last window ends `run`; macOS differs ([later](#later-macos-and-windows)); [#563](https://github.com/forinda/z-ui/issues/563): any window can close first. |

## Later: macOS and Windows

Not checked in review until zui ships there (zui v1.0). Kept here so the conflicts are known early.

- **macOS** ([Human Interface Guidelines](https://developer.apple.com/design/human-interface-guidelines/)): Cmd
  is the primary modifier, in the order Control, Option, Shift, Command; no access keys; a menu bar in a fixed
  order (App, File, Edit, Format, View, …, Window, Help) with Minimize and Zoom; alerts with at most three buttons,
  default on the right, Cancel on the left and never the default; the app outlives its last window; autosave;
  system open and save panels; Reduce Motion respected.
- **Windows** ([Windows app design](https://learn.microsoft.com/windows/apps/design/)): only actionable items are
  Tab stops; initial focus on the primary action, never a destructive one; F6 cycles panes; access keys Alt+letter;
  dialogs with at most three buttons in the order primary, secondary, close; sentence case everywhere; spacing in
  multiples of 4 (8, 12, 16); targets 40 px (32 compact); text scaling to 225%.

## Limits

- The checks are a reviewer's reading of the guidelines, not the guidelines; when in doubt, the linked page wins.
- Nothing here is checked automatically yet, except what zui's tests already enforce (the contrast audit, reduced
  motion in its widgets).
- The conflicts above have no stories yet, except the tray and closing.
