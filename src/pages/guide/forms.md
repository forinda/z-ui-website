---
title: "Forms"
description: "zui.Form: a form over a plain Zig struct, with rules per path, checks across fields, server errors, touched and edited state, when errors show, submit and an error summary. A guide, then the reference."
group: "Start"
order: 10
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

A value can be text, a list of texts, a list of rows (structs), a nested struct, or a bool, an integer, a float, an
enum, or an optional of one. Anything else (a slice, a pointer) doesn't build.

A combobox edits text and a multi-select a list of texts (`std.ArrayList(std.ArrayList(u8))`), so either goes in a
field as a text field does ([Comboboxes](/how-it-works/widgets#comboboxes)):

```zig
const fld = try form.field(f, "country", .{}, rect, "Country", .{});
_ = try w.combobox(f, @src(), fld.control, form.gpa, fld.value, &countries, .{ .label = "Country" });
try form.endField(f, fld);
```

Rules read a list of texts as its texts joined by ", ": `required` means one picked.

`form.start` is a copy of where the values began. `changed()` compares the two deeply, so typing something and then
deleting it again makes the form clean again. `reset(null)` puts the values back to the start; `reset(values)` starts
again at new values (after a save, say). Both forget touched and edited state, the submit, and server errors, and
clear the controls' own state too (a number field's text, a caret): the fields' widgets are new, so a control inside
the form that had the focus loses it.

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

### Dates and times

A date kept as text in ISO 8601 (from configuration, an API, a technical field) is checked with
[`zui.validate`'s date rules](/guide/validation#dates-and-times): `.date(min, max)`, `.time(min, max)` and
`.dateTime(min, max)`, each saying what's wrong in GOV.UK's order (not a date, not a real date, outside the bounds) and
giving the bounds in words. The table borrows its rules, so a bound from today ("must be in the past") is a rule
kept in your app's state and given today each frame:

```zig
// In the app's state, given to init as F.rule("born", &app.born_rules):
born_rules: [2]zui.validate.Rule = .{ .required, .date(null, null) },

// Each frame, before the form is built:
app.born_rules[1] = .date(null, f.today());
```

Dates people type in their own words ("next friday", "13/02/2027") are for the date field (`w.dateField`), which reads
them and keeps a `PlainDate`; Form values stay text.

## Errors from a server

```zig
try form.setErrors(&.{
    .{ .path = &.{.{ .field = "email" }}, .message = "That address is already registered." },
    .{ .message = "The server is busy; try again." }, // the whole form
});
```

`setErrors` replaces the server's errors with copies of these. Each one goes when its path's value changes: the form
keeps a hash of the value at the time. Given before `finish`, the errors are about the values the submit sent (the
form keeps a copy of them, `sent`, until `finish`): an error at a value edited since the send is dropped at once, so a
fix typed while the answer was on its way isn't marked wrong. A path that leads nowhere (a field the struct doesn't
have) stays until the next `setErrors` or `reset`; one about the whole form goes when anything changes.

## Async checks

Some checks need an answer from elsewhere: is the username taken? An async rule names the path and a function that
starts the check (an [`f.fetch`](/guide/network), say) and gives its id. The answer comes back through `form.answer`:

```zig
const async_rules = [_]F.AsyncRule{
    F.asyncRule("username", askServer, "Couldn't check the username. Try again."),
};
var form = try F.init(gpa, .{}, .{ .rules = &rules, .async_rules = &async_rules, .ctx = app });

fn askServer(ctx: ?*anyopaque, f: *zui.Ui.Frame, name: []const u8) anyerror!u32 {
    const app: *App = @ptrCast(@alignCast(ctx.?));
    return f.fetch(.{ .url = try app.availableUrl(f.arena, name) }); // the fetch's id
}

// each frame: the fetches' answers (an id that isn't a check's gives false)
for (f.fetched) |got| {
    const ans: F.AsyncAnswer = if (got.result) |r|
        if (r.ok()) .ok else if (r.status == 409) .{ .invalid = "That username is taken." } else .failed
    else |_| .failed;
    _ = try form.answer(f, got.id, ans);
}
```

- A check starts only once the path's own rules pass and the value isn't empty, and only for an edit: as soon as the
  field is left, or 300 ms (`zui.form.check_delay_ms`) after the last keystroke while it has focus.
- **The latest wins.** An answer for an older check, or for a value edited since, is dropped (`answer` gives false),
  and the value as it is now is checked in turn.
- `.invalid` is the field's error, shown like a rule's. `.failed` (no network, a server error, or `start` returning an
  error) shows the rule's `failed_message` at the field the same way: a check that couldn't run never passes.
  `submit` and `next` ask again.
- While a check is on its way (not during the 300 ms after typing), the field's `Bound.pending` is true: draw a
  spinner in room kept at the control's end (`textInput`'s `trailing`), and a `status` node ("Checking the
  username…") so screen readers say it. The control is marked busy. `form.pending(path)` and `form.checking()` say
  the same for code; a Send button can be marked busy too (`w.button`'s `busy`, not drawn).
- `submit` starts the checks that didn't run (fields set by code) and gives false while any waits; an answer doesn't
  send the form, so press Send again once they're answered. `next` waits for the step's checks and moves on once they
  all pass (inside `answer`, or at the next frame when the answer comes in a frame with input, so that input lands on
  the step it was typed in first), or stays with the errors shown; a `back` or `go` in a later frame, or an edit to
  any of the step's checked values, drops the move. `reset` forgets every check.
- A delayed check that can't start (`start` failing) asks a frame, so its error shows without waiting for input.

The `form` example checks a username against a stand-in server that answers after 600 ms.

## Which error a field shows

Every error is kept (`form.errors(f)`), and a field shows its path's first, by source:

1. the server's (`setErrors`);
2. the rules, then the checks;
3. the control's own: a number field holding text that isn't a number says "This value isn't valid.". It counts only
   while the value at the field's path is the one the field was built with, so a row removed after its fields were
   built takes its control's error with it. With `FieldOptions.key` the error stays with its row, even when another
   row with the same value shifts into its place: once rows are added to or removed from the list, it counts only
   after the fields are built again. Without a key it stays at the index, as the control's state does.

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
double click, or two in one frame) gives false. If the server refuses, call `setErrors`, then `finish`.

## The error summary

`w.formErrors(f, @src(), rect, &form, .{})` lists the problems in a box headed "2 problems to fix": each path's first
error, those about the whole form or a field not shown first, then the fields' in the order they were built. A
field's line names it by its label ("Email: Enter an email address…"); a field in a list's rows adds its row's
number, from 1 ("Link 2: This is required."), and a row inside a row both numbers, joined by a dot ("Qty 3.2: …").
Each line is a link: a click or Enter focuses the field. The box is an `alert`, so a screen reader announces it as it
appears. It lists every error after a submit, and the server's errors always; otherwise it's empty and draws nothing.
`w.formErrorsContent(f, &form)` sizes it for a layout.

The summary is optional: it's there only where you call `formErrors`. Errors inline under each field work on their
own: the field shows its error, a screen reader hears it, and `submit` focuses the first field with one. The `signup`
example has no summary.

Without it, show errors that belong to no field on screen yourself, such as a server's "Couldn't sign up, try again
later" at the empty path, or an error on a field that isn't built. `form.errors(f)` lists them with their paths (an
empty path is about the whole form), so an info bar or a label above the buttons can show them.

## Forms in steps

Sign-ups, installers and settings wizards split one form into steps. Give `F.Options.steps` a table of steps, each
with an id, a title, the paths it holds and, if it can be skipped, a function saying when it shows:

```zig
const Plan = enum { free, paid };
const Signup = struct { email: Text = .empty, password: Text = .empty, plan: Plan = .free, card: Text = .empty };
const F = zui.Form(Signup);

fn paid(v: *const Signup) bool {
    return v.plan == .paid;
}

const steps = [_]F.Step{
    F.step("account", "Account", &.{ "email", "password" }, null),
    F.step("plan", "Plan", &.{"plan"}, null),
    F.step("billing", "Billing", &.{"card"}, paid), // only for the paid plan
};

var form = try F.init(gpa, .{}, .{ .rules = &rules, .steps = &steps });
```

A step's paths are checked at compile time like a field's: `"lines[].qty"` is every row's quantity, `"lines"` every
row whole. Each frame, build the fields of `form.currentStep()` only, a [step indicator](#the-step-indicator) above
them, and Back and Next (or, on the last step, a submit button) below:

```zig
_ = try w.stepIndicator(f, @src(), top, &form, .{});
switch (form.currentStep()) {
    0 => { // form.field(f, "email", ...), form.field(f, "password", ...)
    },
    1 => { // form.field(f, "plan", ...)
    },
    else => { // form.field(f, "card", ...)
    },
}
if (try w.button(f, @src(), back_rect, "Back", .{})) _ = form.back(f);
const progress = try form.steps(f); // the visible steps
if (progress.len == 0 or progress[progress.len - 1].current) { // the last one shown
    if (try w.button(f, @src(), next_rect, "Sign up", .{ .kind = .primary })) {
        if (try form.submit(f)) send(form.values);
    }
} else {
    if (try w.button(f, @src(), next_rect, "Next", .{ .kind = .primary })) _ = try form.next(f);
    _ = try form.nextOnEnter(f); // after the step's widgets
}
```

- **`next(f)`** runs every check fresh, as `submit` does, but only errors at the current step's paths stop it. Those
  then show, and the first gets focus. Otherwise the step is done and the next visible step is current; on the last
  step it checks and stays.
- **`back(f)` and `go(f, id)`** move without checking. `go` refuses a step that is hidden or doesn't exist.
- **One move a frame.** The first `next`, `back` or `go` in a frame is the one heard; the rest give false. A double
  click on Next moves one step, and a click with Enter in the same frame does one thing.
- **Enter means Next** (`nextOnEnter`) on a step that isn't the last, unless the key went to a multi-line text area or
  to something Enter presses itself: a button, a link, a step of the indicator. With Ctrl, Alt, Shift or Super held
  it isn't Enter. On the last step Enter does nothing: sending is the button's.
- **Submit** checks everything. If something is wrong, it goes to the earliest visible step holding an error and
  focuses its first invalid field. That step's fields aren't built until it shows, so the focus waits for them: it
  lands as they're built, in the same frame or the next.
- **Hidden steps don't count.** An error at a path only hidden steps hold is left out of `errors`, `valid`, `submit`
  and the summary: with the free plan, an empty card doesn't stop the sign-up.
- **A step hidden while current** (the plan switched to free while on Billing) moves to the nearest visible step, the
  one before on a tie, at the next call.
- **The current step is a plain index**, `form.current`. Your app can keep it between runs (in `zui.Settings`), and
  the values are one struct, so nothing typed is lost between steps. `reset` goes back to the first step.

`form.steps(f)` gives each visible step's place: `index`, `id`, `title`, `current`, `done` (left with Next and free of
errors now) and `error_count` (the paths under it with an error that shows: once it was left or a Next refused on it,
after a submit, and a server's always).

### A check that asks a server

A step whose fields have [async checks](#async-checks) waits for them: `next` gives false and starts what isn't
checked, the step's progress is `busy` (the indicator tells screen readers), and the step moves on inside `answer` once
they all pass (one move, even with another Next in that frame; at the next frame when the answer comes with input).
An invalid or failed answer stays on the step with its
error shown, its field focused if focus is still where the Next left it; the step indicator describes a waiting step
"Checking". A `back` or `go` in a later frame (one in the Next's own frame is a second move, which does nothing) or
an edit drops the waiting move. `nextOnEnter` works the same way.

### The step indicator

`w.stepIndicator(f, @src(), rect, &form, .{})` draws the visible steps in a row, each a circle, a title and a line on
to the next:

| Step | Drawn |
|---|---|
| done | the accent, with a check |
| with errors | the theme's error colour, an alert icon |
| current | the accent, with its number, the title underlined |
| upcoming | an outline, with its number |

A step before the current one can be clicked, or reached with Tab and pressed with Space or Enter, to go back to it.
The current step and those after it take no input: going ahead is Next's, which checks. It gives true when a click
went back.

For screen readers it's a `list` of `list_item`s, not tabs. GTK's [GtkStackSwitcher](https://docs.gtk.org/gtk4/class.StackSwitcher.html)
is a tab list because its pages can be switched freely; a form's steps can't. WAI-ARIA marks a wizard's place with
[`aria-current="step"`](https://www.w3.org/TR/wai-aria-1.2/#aria-current), but neither
[GTK's accessible states](https://docs.gtk.org/gtk4/enum.AccessibleState.html) nor AT-SPI have a current one, so the
current step is `selected`. Later steps are `disabled`, steps with errors `invalid` and described "2 errors", and done
steps described "Done".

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
| `sent` | a copy of the values that submit sent, while `submitting` |
| `current` | the current step's index (with steps) |

**Functions**

| Function | Does |
|---|---|
| `F.rule(path, rules)` | rules for every value at `path` (checked at compile time) |
| `F.init(gpa, values, options)` | a form starting at a copy of `values` |
| `deinit()` | frees the values |
| `changed()` | the values differ from the start, deeply |
| `reset(values?)` | back to the start, or a new start; forgets touched, edited, submitted, server errors and the controls' own state |
| `setErrors(list)` | the server's errors, replacing the last ones; before `finish`, about the values sent |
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
| `F.step(id, title, paths, visible)` | a step holding `paths` (checked at compile time), shown while `visible` says so |
| `currentStep()` | the current step, moved to the nearest visible one if its own is hidden |
| `next(f)` | checks the current step; true when it had no errors (and moved on) |
| `back(f)`, `go(f, id)` | move without checking; true when they moved |
| `nextOnEnter(f)` | Enter pressed this frame means Next; true when it moved on |
| `steps(f)` | the visible steps' progress (`zui.form.StepProgress`) |
| `F.asyncRule(path, start, failed_message)` | a check that asks elsewhere for the value at `path` (one value, no `[]`) |
| `answer(f, id, answer)` | check `id`'s answer: `.ok`, `.invalid` (a message) or `.failed`; false when dropped |
| `pending(path)`, `checking()` | a check of `path`, or any, waits to start or for its answer |

**Options** (`F.Options`): `rules` (`[]const F.PathRules`), `checks` (`[]const F.Check`), `show` (`.blur`), `steps`
(`[]const F.Step`, at most `zui.form.max_steps`, 64), `async_rules` (`[]const F.AsyncRule`), `ctx` (given to
each async rule's `start`).

**Step indicator** (`w.stepIndicator(f, src, rect, form, options)`): options `style`, `key`, `label` (the list's
name, "Steps").

**Field options** (`zui.form.FieldOptions`): `key` (the row's identity; null: its indexes), `hint`, `label_rect` (the
label beside the control, in a grid's label column).

**Errors** (`zui.form.Error`): `path`, `message`, `source` (`.external`, `.rule`, `.check`, `.control`).

## Limits

- **A field always keeps a line for its message**, error or not, so an error coming moves nothing below it.
- **Checks across fields run once a frame**: a value changed later in the same frame is checked by the next one, which
  `Ui.run` builds at once after input. `errors`, `valid` and `submit` always run them fresh.
- **Server errors follow the path they were given.** After a row above is removed, an error at `links[1]` goes (its
  value changed or is gone); it doesn't move with its row.
- **Rules check text**: a number's rules see it written out (`{d}`); there are no typed rules on numbers yet. A list
  of texts is read joined, cut at 64 bytes; there's no rule on how many are picked yet.
- **A field's id includes the form's address**: keep the form in one place (in your app's state) while it's used.
- **Steps are skipped, not branched**: a step shows or doesn't; there are no paths that lead to different steps.
- **At most 64 steps.** Every earlier step of the indicator is a Tab stop of its own, and the indicator is a row only
  (no sidebar yet); a title too long for its share ends in an ellipsis.
- **An async rule checks one value**, not every row's (`"lines[].sku"`).
- **A Send refused while a check waits isn't remembered**: it's pressed again once the check is answered.
- **Not yet:** widgets chosen by a value's type, and data whose shape is known only at run time (zod's `safeParse` on unknown
  data).
