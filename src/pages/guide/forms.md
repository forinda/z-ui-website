---
title: "Forms"
description: "zui.Form: a form over a plain Zig struct, with rules per path, checks across fields, server errors, touched and edited state, when errors show, submit and an error summary. A guide, then the reference."
group: "Start"
order: 7
---

# Forms

`zui.Form(T)` is a form over a plain Zig struct of values ([#530](https://github.com/forinda/z-ui/issues/530)). It
puts together what every form needs: the values and where they started, [validation](/guide/validation) rules per
field, checks across fields, errors from a server, touched and edited state, when an error shows, and a submit that
focuses the first field to fix. Errors follow [zod](https://zod.dev/error-formatting)'s model: each is an issue at a
path (`links[2].url`) with a message. The fields are [form fields](/how-it-works/widgets#form-fields), so screen
readers hear labels, errors and required marks.

## A first form

The values are your struct. Text is `std.ArrayList(u8)` (what a text field edits), a list of rows is
`std.ArrayList(Row)`:

```zig
const Link = struct { id: u64 = 0, url: std.ArrayList(u8) = .empty };
const Signup = struct {
    email: std.ArrayList(u8) = .empty,
    password: std.ArrayList(u8) = .empty,
    confirm: std.ArrayList(u8) = .empty,
    links: std.ArrayList(Link) = .empty,
};

const F = zui.Form(Signup);

const rules = [_]F.PathRules{
    F.rule("email", &.{ .required, .email }),
    F.rule("password", &.{ .required, .minLen(8) }),
    F.rule("links[].url", &.{ .required, .url }), // every row's address
};

fn confirmMatches(v: *const Signup, issues: *F.Issues) void {
    if (!std.mem.eql(u8, v.password.items, v.confirm.items))
        issues.fail("confirm", .{}, "Doesn't match the password.");
}
```

Make the form once and keep it with your app's state:

```zig
var form = try F.init(gpa, .{}, .{ .rules = &rules, .checks = &.{confirmMatches} });
defer form.deinit();
```

Each frame, build a field per value: `form.field` gives the field and the value to edit, you build the control,
`form.endField` finishes it.

```zig
const fld = try form.field(f, "email", .{}, rect, "Email", .{ .hint = "We never share it." });
_ = try w.textInput(f, @src(), fld.control, form.gpa, fld.value, .{});
try form.endField(f, fld);

for (form.values.links.items, 0..) |link, i| {
    // The row's index at run time, and its own id as the key.
    const row = try form.field(f, "links[].url", .{i}, link_rect, "Link", .{ .key = link.id });
    _ = try w.textInput(f, @src(), row.control, form.gpa, row.value, .{ .key = link.id });
    try form.endField(f, row);
}

try w.formErrors(f, @src(), summary_rect, &form, .{}); // optional: the list of problems at the top

if (try w.button(f, @src(), send_rect, "Send", .{ .kind = .primary })) {
    if (try form.submit(f)) send(form.values); // later: form.finish()
}
```

The field gets the path's error, an asterisk when a rule says `required`, and the touched state. `submit` checks
everything, shows every error, and focuses the first field with one. The `form` example
([`examples/form.zig`](https://github.com/forinda/z-ui/blob/main/examples/form.zig)) is this form, with rows added and
removed.

## Values

The form owns its values: `init` copies the struct you give it, and `deinit` frees the copy. Text and rows are
allocated with `form.gpa`, so give that allocator to `textInput`, and use it when you add or remove rows
(`form.values.links.append(form.gpa, ...)`).

A value can be text, a list of rows (structs), a nested struct, or a bool, an integer, a float, an enum, or an optional
of one. Anything else (a slice, a pointer) doesn't build.

`form.start` is a copy of where the values began. `changed()` compares the two deeply, so typing something and then
deleting it again makes the form clean again. `reset(null)` puts the values back to the start; `reset(values)` starts
again at new values (after a save, say). Both forget touched and edited state, the submit, and server errors.

## Paths

A path is a string, checked against your struct while it builds: names joined by dots (`"customer.email"`), and `[]`
after a list for its rows (`"lines[].qty"`). The rows' indexes come at run time, one per `[]`, in a tuple:
`form.field(f, "lines[].qty", .{i}, ...)`. A typo doesn't build:

```text
form.field(f, "customer.emial", .{}, ...)
error: zui.Form: no field "emial" in Customer (in "customer.emial")
```

The other mistakes caught: `[]` after something that isn't a list, a list's field without `[]` (`"lines.qty"`), an
index written into the path (`"lines[0].qty"`), and the wrong number of indexes. A field's or rule's path must lead to
text or a scalar; a check's issue can be at any path, `""` for the whole form.

Errors carry their path as [validation](/guide/validation)'s `[]const PathSegment` (names and indexes), printed
`lines[2].qty` by `zui.validate.formatPath`.

## Rules and checks

Rules are a table, given once to `init`, not passed where each field is built. That way `submit` checks fields that
aren't on screen (a collapsed section, a tab not shown, a row scrolled away), and the required mark is known from the
rules. A row path's rules check every row.

Rules check text. A value that isn't text is checked as text: a number as written by `{d}`, a bool as `"true"` or `""`
(so `required` on a bool means "must be ticked"), an enum by its name, null as `""`.

A check is your function over the whole value, zod's
[`superRefine`](https://zod.dev/api#refinements): `fn (*const T, *Issues) void`. It adds issues at any path:

```zig
fn datesInOrder(v: *const Trip, issues: *F.Issues) void {
    if (v.ends < v.starts) issues.fail("ends", .{}, "Ends before it starts.");
    if (v.stops.items.len == 0) issues.fail("", .{}, "Add at least one stop."); // the whole form
    for (v.stops.items, 0..) |s, i| if (s.nights > 30) issues.fail("stops[].nights", .{i}, "A month at most.");
}
```

`issues.add(issue)` adds a [validation](/guide/validation) issue as is (one from `zui.validate.check` in your check).

## Errors from a server

```zig
try form.setErrors(&.{
    .{ .path = &.{.{ .field = "email" }}, .message = "That address is already registered." },
    .{ .message = "The server is busy; try again." }, // the whole form
});
```

`setErrors` replaces the server's errors with copies of these. Each one goes when its path's value changes: the form
keeps a hash of the value at the time. A path that leads nowhere (a field the struct doesn't have) stays until the
next `setErrors` or `reset`; one about the whole form goes when anything changes.

## Which error a field shows

Every error is kept (`form.errors(f)`), and a field shows its path's first, by source:

1. the server's (`setErrors`);
2. the rules, then the checks;
3. the control's own: a number field holding text that isn't a number says "This value isn't valid.".

An error about the whole form, and one at a path no field shows (a hidden field), count against `valid()` and
`submit` just the same, and appear in the summary.

## When errors show

`Options.show` decides:

| Show | An error shows |
|---|---|
| `.blur` (the default) | once the field was left: not while someone types a first time, as the [GNOME HIG](https://developer.gnome.org/hig/) asks |
| `.input` | once the field's value was edited, or it was left |
| `.submit` | only after a submit |

After a submit every error shows, in every field. Once shown, an error follows the value, so it goes as soon as the
value is fixed. A field of your own (not built with `form.field`) asks `form.errorFor(f, path, indexes)` for its
error and `form.shows(state)` whether to show it.

Touched and edited are kept by the field's widget id, as [form fields](/how-it-works/widgets#form-fields) keep them.
In a list of rows, give `FieldOptions.key` the row's own identity: then a row removed above another doesn't pass its
touched state to the row that takes its place.

## Submit

`submit(f)` checks everything, the fields not built included, and shows every error. With errors, it focuses the first
field built with one (in the order they were built this frame, or the last frame's if none were built yet) and gives
false. Without, it gives true, and the form is `submitting` until you call `finish()`: a second submit before then (a
double click, or two in one frame) gives false. If the server refuses, call `setErrors` and `finish`.

## The error summary

`w.formErrors(f, @src(), rect, &form, .{})` lists the problems in a box headed "2 problems to fix": each path's first
error, those about the whole form or a field not shown first, then the fields' in the order they were built. A
field's line ("Email: Enter an email address…") is a link: a click or Enter focuses the field. The box is an `alert`,
so a screen reader announces it as it appears. It lists every error after a submit, and the server's errors always;
otherwise it's empty and draws nothing. `w.formErrorsContent(f, &form)` sizes it for a layout.

The summary is optional: it's there only where you call `formErrors`. Errors inline under each field work on their
own: the field shows its error, a screen reader hears it, and `submit` focuses the first field with one. The `signup`
example has no summary.

Without it, show errors that belong to no field on screen yourself, such as a server's "Couldn't sign up, try again
later" at the empty path, or an error on a field that isn't built. `form.errors(f)` lists them with their paths (an
empty path is about the whole form), so an info bar or a label above the buttons can show them.

## Reference

The [zui reference](https://forinda.github.io/z-ui/) has every declaration; this is the outline.

```zig
pub fn Form(comptime T: type) type
```

**Members**

| Member | What |
|---|---|
| `gpa` | the allocator the values' text and rows use |
| `values: T` | the values, the form's |
| `start: T` | where they started |
| `rules`, `checks`, `show` | as given to `init` |
| `submitted` | a submit happened since `reset`: every error shows |
| `submitting` | a submit gave true and `finish` wasn't called yet |

**Functions**

| Function | Does |
|---|---|
| `F.rule(path, rules)` | rules for every value at `path` (checked at compile time) |
| `F.init(gpa, values, options)` | a form starting at a copy of `values` |
| `deinit()` | frees the values |
| `changed()` | the values differ from the start, deeply |
| `reset(values?)` | back to the start, or a new start; forgets touched, edited, submitted and server errors |
| `setErrors(list)` | the server's errors, replacing the last ones |
| `errors(f)` | every error, by source, in the frame's arena |
| `valid(f)` | no errors at all |
| `errorFor(f, path, indexes)` | the error a field at `path` would show, or null |
| `shows(state)` | whether a field in `state` (touched, edited) shows its error |
| `field(f, path, indexes, rect, label, options)` | a field: build the control in `.control` on `.value` |
| `endField(f, field)` | finishes it |
| `submit(f)` | checks, shows, focuses; true when the values can go |
| `finish()` | the submit is over |
| `requires(path)` | a rule at `path` is `required` (for a label column's asterisk) |
| `fieldsBuilt()` | this frame's fields (or the last frame's): path, label, control |
| `F.fieldContent(f, label, control, options)` | a field's size for a layout, the message's line always there |

**Options** (`F.Options`): `rules` (`[]const F.PathRules`), `checks` (`[]const F.Check`), `show` (`.blur`).

**Field options** (`zui.form.FieldOptions`): `key` (the row's identity; null: its indexes), `hint`, `label_rect` (the
label beside the control, in a grid's label column).

**Errors** (`zui.form.Error`): `path`, `message`, `source` (`.external`, `.rule`, `.check`, `.control`).

## Limits

- **A field always keeps a line for its message**, error or not, so an error coming moves nothing below it.
- **Checks across fields run once a frame**: a value changed later in the same frame is checked by the next one, which
  `Ui.run` builds at once after input. `errors`, `valid` and `submit` always run them fresh.
- **Server errors follow the path they were given.** After a row above is removed, an error at `links[1]` goes (its
  value changed or is gone); it doesn't move with its row.
- **Rules check text**: a number's rules see it written out (`{d}`); there are no typed rules on numbers yet.
- **A field's id includes the form's address**: keep the form in one place (in your app's state) while it's used.
- **Not yet:** forms in several steps (the next story), checks that wait for a server (E36), widgets chosen by a value's
  type, and data whose shape is known only at run time (zod's `safeParse` on unknown data).
