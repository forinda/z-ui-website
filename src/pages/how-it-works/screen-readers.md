---
title: "Screen readers (AT-SPI)"
description: "How zui shows its semantic tree to Linux screen readers such as Orca over AT-SPI2: finding the accessibility bus, the objects and their paths, roles, coordinates, change events and the limits on what a client can ask."
group: "Layers"
order: 6
---

# Screen readers (AT-SPI)

On Linux, screen readers (Orca) and other assistive tools read apps through AT-SPI2, a set of D-Bus interfaces on a
bus of its own, the accessibility bus. zui's bridge answers them from the [semantic tree](/how-it-works/text-and-frames)
every frame already builds: what each widget is, its label, value, states and bounds. It runs on zui's own
[D-Bus client](/how-it-works/dbus), with no libatspi or ATK.

## Turning it on

An app opens the bridge after its window and hands it to the `Ui`, which polls it from the frame loop:

```zig
var a11y = try zui.atspi.Bridge.open(gpa, init.environ_map, "widgets");
defer if (a11y) |*b| b.deinit();
ui.accessibility = if (a11y) |*b| b else null;
```

`open` returns null when there is no accessibility bus or it doesn't answer. That is a normal state, logged at
`info`; the app runs without. `examples/widgets.zig` turns it on.

## Finding the bus

1. The session bus gives the accessibility bus's address: `org.a11y.Bus.GetAddress`.
2. The bridge connects to it and asks the registry to embed the app in the desktop (`Socket.Embed`). The registry
   answers with the app's parent and gives it an id (`Application.Id`).
3. From then on, clients call the app's objects to walk its tree, and the bridge sends events as frames change it.

`open` blocks while the buses answer, so it runs at startup. Each of its four steps (the session bus, its answer,
the accessibility bus, the registry's answer) gets about 2 s, 8 s at most in all. A bus address can list several
entries; they share one deadline, each getting a fair part of what is left, so one entry that hangs can't use up the
time a later one needs.

## The objects

```text
/org/a11y/atspi/accessible/root                      application (the app's name)
  └─ /org/a11y/atspi/accessible/window               frame (named by the window's title)
      ├─ /org/a11y/atspi/accessible/00c0ffee00c0ffee   a widget with an id
      │   └─ /org/a11y/atspi/accessible/00c0ffee00c0ffee_2_0
      └─ /org/a11y/atspi/accessible/x_3                an id-less node with no id'd ancestor
  └─ /org/a11y/atspi/accessible/3/window             frame of another window (planned)
      └─ /org/a11y/atspi/accessible/3/00c0ffee00c0ffee its nodes, under its number
```

- **The application** is the root, as GTK puts its toplevels under its application. Under it sits one frame for the
  main window. In [zui v0.7.0](https://github.com/forinda/z-ui/milestone/11) ([#561](https://github.com/forinda/z-ui/issues/561)): a frame for each of
  the app's other windows after it, at `.../<window>/window` with its nodes under `.../<window>/`, so two windows
  built by the same code, with the same ids, don't clash. Each answers in its own pixels; what a screen reader asks
  of a node (a click, focus, a value) is done in that node's window.
- **A widget with an id** lives at its id in 16 hex digits, the same path every frame it is built, so a screen
  reader's place survives redraws.
- **A node without an id** is named by its nearest ancestor with one, then its index among its parent's children for
  each step down (`_2_0`); `x` stands for the top when no ancestor has an id. The path holds while the nodes before
  it keep their place. At most 16 steps: an id-less node deeper than that is left out, and the id'd nodes under it
  hang off its nearest ancestor with an id.

The bridge keeps nothing of the tree between calls: it answers from the last frame's nodes.

### Which window comes first

A screen reader reads the application's windows in the order it lists them, so that order follows what the user
can reach:

- **While the session is locked**, from the moment the lock is asked for until its surfaces close, the app's
  [lock surfaces](/how-it-works/wayland#session-lock) come first, the one with the keyboard first among them: the
  lock screen is read, not the windows behind it.
- **A main window that isn't there** is not exported: one the app closed while others stay open (its frame is
  removed at once, a `ChildrenChanged` on the application), and one an
  [app with no main window](/how-it-works/wayland#apps-with-no-main-window) never had.
- **A window losing the keyboard** sends its `Deactivate` before the next window's `Activate`, as GTK does, so a
  screen reader never hears two windows active at once.
- **An add or remove that couldn't go** (a bus not reading) is followed the next frame by a `ChildrenChanged add` at
  -1 on the application, so libatspi reads its children again.

## What it answers

- **Accessible:** parent, children, index in parent, role and role name, states, attributes, interfaces, locale;
  relations (below).
- **Application:** toolkit name, version, the id the registry sets.
- **Component:** extents, position and size, the object at a point (the one on top), `Contains`, layer.
  `GrabFocus` focuses the node, as `Frame.focus` does (a spin button's inner field takes focus, not the button).
- **Action** on what can be activated: "click" (buttons, toggle buttons, radios, tabs, menu items, list and table rows, the
  headers of columns that sort; not a table's header row), "toggle" (checkboxes, switches), "press" (comboboxes). `DoAction` clicks the node's centre through zui's own input,
  as a user would, so the widget does exactly what a click does. It answers false at once for a node that is
  disabled, clipped, off the window or covered by another node, and past 8 actions waiting in one turn. Requests
  are carried out one at a time, in the order they came: each click gets its own frame, so none is lost.
  `GetKeyBinding` gives a menu item's shortcut as ATK and GTK 3 did, mnemonic, path and accelerator joined by `;`,
  the accelerator in GTK's syntax with keys by their keysym names (`;;<Control><Shift>s` for "Ctrl+Shift+S",
  `;;<Control>Page_Down`, `;;<Control>plus`), which Orca reads out.
- **Value** on sliders, progress bars, spin buttons and scrollbars: minimum, maximum, step, current value and its
  text, from the node's `range`. The text is the value in words (aria-valuetext: "42%", or a progress bar's
  `value_text`, "3.2 MB of 10 MB"); a progress bar's is also the `valuetext` attribute (`GetAttributes`), as GTK 4
  gives it, which Orca reads first, so a bar of unknown length, which has no range and no Value, is read too
  ([#621](https://github.com/forinda/z-ui/issues/621)). Setting `CurrentValue` moves a slider or number field: the widget reads the request
  in its next frame (`Frame.requestedValue`), clamps it and snaps it to its step. Progress bars and scrollbars are
  read-only.
- **Text** (reading) on labels, text fields and text areas, documents, status messages, alerts, tooltips and
  comboboxes typed in (other roles, a button included, have none: their text is their name): `GetText`, the character count, the caret and
  selection (from the node's `caret`), and the character, word, sentence or line around an offset. Offsets count
  code points, as AT-SPI does, converted from zui's UTF-8 byte offsets. Offsets out of range are `InvalidArgs`,
  except `GetText`'s end: a negative end means the end of the text, and an end past it is clamped. A line too long
  to send is `LimitsExceeded`.
- **Properties:** `Get` and `GetAll` for the above; `Set` for `Application.Id`, and for `Value.CurrentValue` on
  sliders and number fields (a progress bar's or scrollbar's is `PropertyReadOnly`).
- **Introspectable**, minimal, and an empty `Cache.GetItems`: clients walk the tree instead.

## Roles

zui's roles follow WAI-ARIA, so each maps to AT-SPI as GTK 4 maps the ARIA role it is named after
([gtkatspiutils.c](https://gitlab.gnome.org/GNOME/gtk/-/blob/main/gtk/a11y/gtkatspiutils.c)). Some examples:

| zui role | AT-SPI role |
|---|---|
| `window` | frame |
| `button` | push button (role name "button") |
| `checkbox` | check box |
| `text_input` | text (single line as a state) |
| `password_input` | password text: its text is a bullet per character, as GTK's password entry |
| `tab_list`, `tab`, `tab_panel` | page tab list, page tab, panel |
| `tree`, `treeitem` | tree, tree item |
| `grid`, `row`, `gridcell` | table, table row, table cell |
| `tooltip` | tool tip |
| `radio_group`, `toggle_button` | grouping, toggle button (pressed while on) |
| `scroll_view` (no ARIA role) | scroll pane |
| `heading` | heading, its `level` (1 to 6) in the attributes, as GTK gives aria-level |

States come from the node's own (checked, selected, checkable, expanded, expandable, has popup, busy, invalid,
read-only...) and from its role (focusable, editable, selectable). A tab shown and a row selected say selected; a
menu item that can show a check says checkable whether it's checked or not; a submenu owner, a menu bar title and a
dropdown say they have a popup. A combobox typed in (one with a caret: `w.combobox`) is also editable single-line
text with AT-SPI's Text interface, as Firefox and Chromium give an editable combobox; its active option takes the
focus state, since AT-SPI has no active descendant.

## Headings

In zui v0.20.0 ([#1046](https://github.com/forinda/z-ui/issues/1046)). Screen readers walk a window by its headings: Orca's H goes to the next one,
1 to 6 to the next of that level. A node of role `heading` carries a `level` from 1 to 6 (0 or past 6 is read as 2, the
usual section's); over AT-SPI it is `ROLE_HEADING` with `level` in `GetAttributes`, and its text is its label, as a
label's.

Every label drawn with a title or heading role is one already, so an app gets this without code of its own:

- `.role = .title` is a heading of level 1: a page's title, a dialog's, the about dialog's name.
- `.role = .heading` is level 2: a section's heading, a preferences group's title, an empty state's.
- `.level = 3` on the label sets another (a sub-section).
- `.body` and `.caption` stay labels.

```zig
try w.label(f, rect, "Network", .{ .role = .heading, .level = 3 });
_ = try w.richLabel(f, @src(), rect, "Install zui", spans, .{ .heading = 2 }); // a Markdown heading, its links under it
ui.label("Account").set(.role, .heading), // the builder: a level-2 heading
```

The audit (`zui.testing.audit`) reports a heading with no words, which says nothing a screen reader can read (WCAG
2.4.6). The test finders take a level: `.{ .role = .heading, .level = 1 }`. The tree dump writes it `heading[2]
"Account"`. Levels skipping (a 3 under a 1) aren't checked.

## Relations

A node can name another as what labels it (`labelled_by`), describes it (`described_by`) or what it controls
(`controls`), set with `Frame.relate`. The chosen tab controls its panel (`TabsOptions.panel`), and a shown tooltip
describes its widget. `GetRelationSet` sends them with GTK's types (LABELLED_BY, DESCRIBED_BY, CONTROLLER_FOR) and
also the reverse ones on the other node (LABEL_FOR, DESCRIPTION_FOR, CONTROLLED_BY); a target with no node in the
tree is left out.

Groups hold what they group: a panel opened with `beginPanel` and closed with its `end` is the parent of the
widgets built in between, so a screen reader reads "Controls" and then its buttons.

## Large texts

In [zui v0.9.0](https://github.com/forinda/z-ui/milestone/13) ([#747](https://github.com/forinda/z-ui/issues/747)). An app drawing its own text
from a large store (an editor's document, a terminal's scrollback) can't hand all of it over every frame. Its node
holds a window instead: `value` is the text in view and a few lines around it, and `window` says where that is in
the whole, how long the whole is, and where the caret and selection are, all in characters, as AT-SPI counts them:

```zig
try f.describe(.{ .id = id, .role = .document, .label = "Editor", .bounds = rect, .value = shown, .window = .{
    .start = first_char, .total = doc_chars, .caret = caret, .anchor = anchor, .edits = this_frames_edits,
} });
```

The bridge answers `Text` in the whole's offsets: `CharacterCount` is the whole's length, the caret and selection
are the window's, and text inside the window is read from it. For text outside it, the bridge asks the app's
`Ui.text_source` (a context and a `read(ctx, node, from, to, out)` filling `out`), on the frame's thread while the
bridge is polled, at most 16 KiB at once: more is `LimitsExceeded`, and nothing read is `InvalidArgs`. A line or word
outside the window is read from the 2,048 characters either side of its offset.

Events come from what the app says, not from comparing texts: each `TextEdit` (where, how many characters went,
what came) is a `TextChanged` delete and insert, and the caret moving in the whole a `TextCaretMoved`. Scrolling
the window sends nothing.

## Coordinates

Every coordinate is in logical pixels, relative to the window, whichever coordinate type the client asks for.
Wayland never tells an app where its window is on the screen, so "screen" coordinates are the window's too; GTK 4
on Wayland answers the same way. "Parent" coordinates are relative to the parent.

## Events

After each frame shown, the bridge compares its tree with the last one and sends what changed, in the shape GTK 4
sends it ([gtkatspicontext.c](https://gitlab.gnome.org/GNOME/gtk/-/blob/main/gtk/a11y/gtkatspicontext.c)):

- **Text:** a field's edits as `TextChanged` delete and insert (from the common start and end of its old and new
  text), then `TextCaretMoved` and `TextSelectionChanged`. The bridge keeps a copy of each field's text, at most
  1 MiB a field and 4 MiB in all; past that a field's change goes as `accessible-value`.
- **Focus:** `StateChanged focused` off on the node that had it and on for the one that has it, then `Focus`.
- **States:** `StateChanged` for each that changed: checked, pressed, expanded, enabled, invalid, selected...
- **Name, description, value:** `PropertyChange` with the new text (a value in a range as a number). A value is
  sent when its text changes or, in a range, when it moves a whole percent: a bar whose words stay the same is still
  heard moving, and a bar creeping a sliver a frame sends nothing until a percent has gone by.
- **Children:** `ChildrenChanged` `add` or `remove` on the parent, once at the top of a subtree that comes or goes.
  A node with an id that moves, to another parent or among its siblings, is removed where it was and added where it
  is.
- **The window:** `Window:Activate` and `Deactivate` as it gets and loses the keyboard focus. Orca listens to an app
  only while one of its windows is active. In [zui v0.7.0](https://github.com/forinda/z-ui/milestone/11): each window's events come from its own paths,
  its activation follows the keyboard focus, and a window opened or closed is a `ChildrenChanged` on the
  application.

The first frame sends no tree events: clients read the tree.

A frame that changes everything would send thousands of signals, so at most 100 tree events go per turn. Nothing
past them is lost: the bridge sends the rest over the next polls, from the same tree, until all is out. A state or
property not sent yet goes with its latest value; one that changed back before it went sends nothing. When the
children changes are too many, each parent whose children changed gets one `ChildrenChanged add` at index -1
instead, which makes libatspi drop the children it cached and ask again.

Events go only while someone listens, as in GTK. The bridge asks the registry for its listeners
(`GetRegisteredEvents`) and asks again each time it says one came or went. If the registry can't say, events are
sent.

## Hostile clients

Anything on the accessibility bus can call the app, so its calls are untrusted input:

- a poll answers at most 64 calls; the rest wait for the next;
- a reply is at most 1 MiB, else `LimitsExceeded`;
- every argument is read against the method's exact signature; a mismatch is `InvalidArgs`;
- labels are made valid UTF-8 before they go on the wire;
- a path whose node is gone (a closed dialog) is answered as GDBus, and so GTK, answers it: `UnknownMethod`,
  "Object does not exist at path";
- a bus that hangs up or sends what can't be trusted ends the bridge, logged at `info`; the app goes on.

## Checked by hand

On GNOME (Wayland), with the `widgets` example running:

- a Python script with `gi.repository.Atspi` dumped the tree: roles, names, states and extents, the registry's id
  set; an `Atspi.EventListener` heard focus, name and checked events;
- Orca 50.3 says "widgets" when the window is activated, and "Press me, button, Counts the presses." on Tab.

The tests play the registry and a client on a fake bus.

## Specs

- [AT-SPI2 interfaces](https://gitlab.gnome.org/GNOME/at-spi2-core/-/tree/main/xml): Accessible, Application,
  Component, Socket, Registry, Cache, and [Event.xml](https://gitlab.gnome.org/GNOME/at-spi2-core/-/blob/main/xml/Event.xml)
  for the signals
- [atspi-constants.h](https://gitlab.gnome.org/GNOME/at-spi2-core/-/blob/main/atspi/atspi-constants.h): role and
  state numbers
- GTK 4's implementation, for what a toolkit answers:
  [gtk/a11y](https://gitlab.gnome.org/GNOME/gtk/-/tree/main/gtk/a11y) (`gtkatspiroot.c`, `gtkatspicontext.c`,
  `gtkatspiutils.c`)

## Limits

- **Reading text only.** No `EditableText`, no setting the caret or selection, no offset at a point, no text
  attributes. Lines are paragraphs (the bridge has no layout), words and sentences a simple scan rather than
  UAX #29, and character extents the node's own bounds.
- **Large texts.** Live output (a terminal's new lines announced politely) isn't there yet, and edits past a
  frame's event budget are lost rather than held.
- **Actions are clicks.** A click blocked by something outside the tree (a modal's backdrop) is lost though
  `DoAction` said true, and the pointer stays where it clicked, so the widget shows hovered until the mouse moves.
- **Scrollbars' values can't be set.**
- **Linux only.** This page is AT-SPI's. Windows has UI Automation
  ([#331](https://github.com/forinda/z-ui/issues/331), [#1080](https://github.com/forinda/z-ui/issues/1080),
  [Windows](/how-it-works/windows#screen-readers)); NSAccessibility
  on macOS ([#332](https://github.com/forinda/z-ui/issues/332)) comes in zui v1.0.
- **Groups are the app's.** A panel holds its widgets when the app opens it with `beginPanel`; a split's panes are
  only rectangles. No widget declares `labelled_by` yet, and no toolbar or link widget exists (the roles do).
- **Reorders are moves.** Nodes that change places among their siblings are announced as removed and added again.
- **One window's place.** Every window is seen ([#561](https://github.com/forinda/z-ui/issues/561)), but the object at a point is looked for in the main window:
  Wayland tells no window's place on the screen.

API: [zui reference](https://forinda.github.io/z-ui/).
