---
title: "Validation"
description: "zui.validate's reference: the rules, what each passes and fails, its code and default message; issues with paths, as zod's; when errors show in a form; writing and bundling your own rules."
group: "Start"
order: 6
---

# Validation

`zui.validate` checks a value against a list of rules and says what's wrong as **issues**, the way
[zod](https://zod.dev) does: each issue has a path to the value, a code naming the rule that failed, and that rule
with its parameters ([#528](https://github.com/forinda/z-ui/issues/528)). The rules follow HTML's
[constraint validation](https://html.spec.whatwg.org/multipage/form-control-infrastructure.html#constraints)
(`required`, `minlength`, `type=email`), and apps add their own. An issue's text goes to a
[form field](/how-it-works/widgets#form-fields), which decides when it shows, marks the control invalid and has a
screen reader say it.

## Quick start

```zig
const V = zui.validate;
const email_rules = [_]V.Rule{ .required, .maxLen(254), .email };

// In the frame, per field:
const fld = try w.beginField(f, @src(), rect, "Email", .{
    .required = true,
    .@"error" = try V.messageOf(f, V.check(app.email.items, &email_rules)), // text or null
    .show = .when_touched,
    .submitted = app.submitted,
});
const email = try w.textInput(f, @src(), fld.control, gpa, &app.email, .{}); // its `id` focuses it on submit
try w.endField(f, fld);
```

For a whole form (rules per field in one table, checks across fields, server errors, submit), use
[`zui.Form`](/guide/forms), which runs these rules for you; the `form` example
([`examples/form.zig`](https://github.com/forinda/z-ui/blob/main/examples/form.zig)) is built on it.

## Functions

| Function | Gives |
|---|---|
| `check(value, rules) ?Issue` | the first failing rule's issue, with an empty path; null when all pass. Allocates nothing. |
| `checkAll(gpa, list, path, value, rules) !void` | appends an issue to `list` for **every** rule that fails, in the rules' order, each with `path`. Nothing is dropped: a caller that shows one error per field shows the first. |
| `message(issue, buf) []const u8` | the issue's text, written into `buf` (cut at a character if it doesn't fit; `[V.max_message]u8` holds every default message). |
| `messageOf(f, ?Issue) !?[]const u8` | the issue's text in the frame's memory, or null: what a field's `error` takes. |
| `formatPath(path, writer)` | the path as text: `items[2].qty`. |

Rules are checked in order. Every check is one pass over the text with no backtracking, so a hostile value can't make
it slow, and no value makes it crash.

## Issues

```zig
pub const Issue = struct {
    path: []const PathSegment = &.{}, // where: empty for a value checked alone
    code: Code,                       // what: the rule that failed, or bad_text
    rule: ?Rule = null,               // the failing rule, with its parameters and its own message; null for bad_text
    failure: ?Failure = null,         // how a date, time or date_time rule failed; null for the others
};
pub const PathSegment = union(enum) { field: []const u8, index: usize };
```

- **Messages are rendered when asked**, from the code and the rule's parameters (`issue.rule.?.kind.min_len` is the
  8 of `.minLen(8)`), so a translation can later be a lookup by code and parameters
  ([#441](https://github.com/forinda/z-ui/issues/441)). An issue printed with `{f}` reads `path: message`, or the
  message alone when the path is empty.
- **Paths** name where a value sits in the data checked: field names joined by dots, array indexes in brackets, as in
  zod and JavaScript.

| Path | Written |
|---|---|
| `&.{}` | (empty) |
| `&.{ .{ .field = "email" } }` | `email` |
| `&.{ .{ .field = "address" }, .{ .field = "street" } }` | `address.street` |
| `&.{ .{ .field = "items" }, .{ .index = 2 }, .{ .field = "qty" } }` | `items[2].qty` |
| `&.{ .{ .index = 0 } }` | `[0]` |

`check` gives an empty path: it knows one value. `checkAll` gives the path you pass, so a form's fields go in one list
with their names:

```zig
var issues: std.ArrayList(V.Issue) = .empty; // in the frame's arena
try V.checkAll(f.arena, &issues, &.{.{ .field = "email" }}, app.email.items, &email_rules);
try V.checkAll(f.arena, &issues, &.{.{ .field = "password" }}, app.password.items, &password_rules);
for (issues.items) |issue| std.log.info("{f}", .{issue}); // password: At least 8 characters.
```

The path's slices are borrowed: they must outlive the list.

## Rules reference

A `Rule` is a value: a `Kind` (a tagged union: which check and its parameters) and an optional `message`. Write them
with the short forms below (`.required`, `.minLen(8)`), or as a plain struct (`.{ .kind = .{ .min_len = 8 } }`).

Two things hold for every rule:

- **Empty is for `required`.** An empty value, or one of only spaces, passes every rule but `required` and `matches`,
  as HTML's constraints do: an optional email field can be left empty, and has to be an email when it isn't.
- **Text that isn't UTF-8 fails before any rule**, as one issue of code `bad_text` ("This contains bytes that aren't
  text."). zui's text fields never make such text; a value from a file or the network might.

### required

`.required` · code `required` · "This is required."

Passes anything but an empty value or one of only spaces. Fails `""`, `"  "`.

### min_len

`.minLen(n: usize)` · code `min_len` · "At least {n} characters." ("At least 1 character.")

Passes at least `n` characters. Characters are as people see them,
[grapheme clusters](https://www.unicode.org/reports/tr29/): "é" written as an e and a combining accent is one, a flag
is one, a family emoji is one. With `.minLen(3)`: passes `"abc"`, `"e\u{301}e\u{301}e\u{301}"`; fails `"ab"`.

### max_len

`.maxLen(n: usize)` · code `max_len` · "At most {n} characters."

Passes at most `n` characters (grapheme clusters, as `min_len`). With `.maxLen(3)`: passes `"abc"`; fails `"abcd"`.

### range

`.range(min: ?f64, max: ?f64)` · code `range` · "Between {min} and {max}.", "At least {min}." or "At most {max}."

Passes a number (read as `number` reads it) from `min` to `max`, both included; `null` leaves a side open. With
`.range(1, 10)`: passes `"1"`, `" 10 "`, `"5.5"`; fails `"0.999"`, `"10.001"`, `"ten"`. A bound too long to print
gives "Out of range.". With neither bound, `.range(null, null)` passes any number and says "Enter a number." for text
that isn't one.

### one_of

`.oneOf(choices: []const []const u8)` · code `one_of` · "Pick one of the choices."

Passes exactly one of `choices`, byte for byte. With `.oneOf(&.{ "red", "green" })`: passes `"red"`; fails `"Red"`,
`"blue"`.

### email

`.email` · code `email` · "Enter an email address, like name@example.org."

WHATWG HTML's [valid email address](https://html.spec.whatwg.org/multipage/input.html#valid-e-mail-address), what
`<input type=email>` takes, not RFC 5322's full grammar: a local part of letters, digits and
``.!#$%&'*+/=?^_`{|}~-``, one `@`, and a domain of labels of 1 to 63 letters, digits and hyphens separated by dots,
none starting or ending with a hyphen. ASCII only. Outer spaces are ignored, as HTML strips them.

- Passes: `ada@example.org`, `first.last+tag@sub.example.co.uk`, `a@b` (one label, as in HTML), `..@example.org`
  (HTML allows dots anywhere in the local part).
- Fails: `ada`, `@example.org`, `ada@`, `a@b@c`, `"ada"@example.org`, `ada@example..org`, `ada@-example.org`,
  `ada@example.org.`, `ada@ex_ample.org`, `ädä@example.org`, `ada@bücher.de`.

### url

`.url` · code `url` · "Enter a web address starting with https://."

An absolute `http` or `https` link with a host: no spaces or control characters and valid UTF-8 (the same check as
[opening links](/how-it-works/dbus#opening-links-and-files)); the scheme `http` or `https` in any case, then `://`; a host that isn't empty,
after any `user:password@`, an IPv6 address in brackets; a port, if given, of digits up to 65535. Outer spaces are
ignored.

- Passes: `https://example.org/`, `HTTPS://Example.org/a?b#c`, `https://user:pw@example.org:8080/x`,
  `http://[::1]:80/`, `http://localhost`.
- Fails: `example.org`, `//example.org`, `ftp://example.org`, `mailto:ada@example.org`, `javascript:alert(1)`,
  `https:example.org`, `https://`, `https:///path`, `https://example.org:65536`, `http://[::1`.

### integer

`.integer` · code `integer` · "Enter a whole number."

A whole number that fits in 64 bits, read without its outer spaces by Zig's `std.fmt.parseInt`. Passes `"42"`,
`" -7 "`, `"+7"`; fails `"4.2"`, `"4x"`, `"99999999999999999999999"`.

### number

`.number` · code `number` · "Enter a number."

A finite number, read without its outer spaces by Zig's `std.fmt.parseFloat`. Passes `"4.2"`, `"-1e3"`; fails
`"inf"`, `"nan"`, `"1,5"`.

### matches

`.matches(other: []const u8)` · code `matches` · "Doesn't match."

Passes the same bytes as `other`, a confirmation of another field. Unlike the other rules, an empty value is checked:
`""` doesn't match `"secret12"`. `other` is borrowed: build the rule after the other field's control (or again when
the form is sent), so it sees what was typed this frame.

### Dates and times

`.date(min: ?PlainDate, max: ?PlainDate)` · code `date` ·
`.time(min: ?PlainTime, max: ?PlainTime)` · code `time` ·
`.dateTime(min: ?PlainDateTime, max: ?PlainDateTime)` · code `date_time`

Text in strict ISO 8601, read by [`zui.time.iso`](/guide/dates-and-times#iso-8601-text) as Temporal reads it, then
compared with the bounds, both included; `null` leaves a side open. `date` takes a date alone, `time` a time alone,
`date_time` a date and a time (a `T` or a space between them). Outer spaces are ignored. As Temporal's plain values
read text, an offset (`09:30-05:00`) or a zone annotation is read and dropped, so a date and time is compared as the
wall clock; `Z` (an instant in UTC) is refused. A bound that isn't a date (30 February) is checked as its message
shows it, clamped (28 February).

- **`date`**, with `.date(null, null)`: passes `2026-12-09`, `20261209`, `+002026-12-09`; fails `9 Dec 2026`,
  `09/12/2026`, `2026-12-9`, `2026-12-09T09:30`, `tomorrow`.
- **`time`**: passes `09:30`, `09:30:15.5`, `T0930`; fails `9:30`, `09:30 AM`, `noon`, `0930` (it also reads as 30
  September; Temporal refuses it without the `T` too).
- **`date_time`**: passes `2026-12-09T09:30`, `2026-12-09 09:30:00`; fails `2026-12-09` (no time), `09:30`.

The issue's `failure` says how it failed, in the order [GOV.UK](https://design-system.service.gov.uk/components/date-input/)
checks dates; each has its own default message:

| `failure` | When | `date` | `time` | `date_time` |
|---|---|---|---|---|
| `.format` | not the form asked for | "Enter a date as YYYY-MM-DD." | "Enter a time as HH:MM." | "Enter a date and time as YYYY-MM-DD HH:MM." |
| `.impossible` | the form, numbers that don't exist (`2026-02-30`, `2026-13-01`, `25:00`) | "Enter a real date." | "Enter a real time." | "Enter a real date and time." |
| `.bounds` | outside `min` and `max` | "On or after 1 December 2026.", "On or before …", "Between 1 December 2026 and 31 December 2026." | "At or after 09:00.", "At or before …", "Between 09:00 and 17:00." | "On or after 9 December 2026 at 09:30.", … |

Bounds are written in words, not digits ("9 December 2026", as people read it), with a time to the minute unless the
bound has seconds ("At or after 09:00:30."). "In the past" or "in the future" is a bound built each frame from today:

```zig
const birth_rules = [_]V.Rule{ .required, .date(null, f.today()) }; // today or before
const due_rules = [_]V.Rule{ .date(f.today(), null) }; // today or later
```

These rules are strict on purpose: for dates kept in configuration, exported or typed by people who know the format.
Dates people type in their own words ("tomorrow", "13/02/2027") are read by
[`zui.time.natural`](/guide/dates-and-times#typing-dates) and the date field (`w.dateField`), which also say what they
read.

### custom

`.custom(check: Custom, message: []const u8)` · code `custom` · your message (default "This isn't valid.")

Your own check; see [Writing your own rule](#writing-your-own-rule).

## Overriding a message

`say` gives any rule its own message; the code and parameters stay, so code that tells issues apart still works:

```zig
const pin_rules = [_]V.Rule{ .required, V.Rule.integer.say("Digits only."), V.Rule.maxLen(6).say("Six digits at most.") };
```

The message is used as written: put the numbers in yourself. Messages are English until zui translates
([#441](https://github.com/forinda/z-ui/issues/441)).

## When errors show

The rules say what's wrong; the field says when. With `.show = .when_touched`, as the
[GNOME HIG](https://developer.gnome.org/hig/) and Material advise, nothing shows while someone types into a field for
the first time. The error shows once they leave the field or once the form is sent (`submitted`, your flag), and from
then on follows the value, so it goes as soon as the value is fixed.

On submit, check each field and give the first one to fix focus, so the user starts there ([`zui.Form`](/guide/forms)'s
`submit` does this for a whole form):

```zig
if (try w.button(f, @src(), send_rect, "Send", .{ .kind = .primary })) {
    app.submitted = true;
    const checks = [_]struct { []const u8, []const V.Rule, zui.Id }{
        .{ app.email.items, &email_rules, email.id }, // `textInput`'s Result.id
        .{ app.password.items, &password_rules, password.id },
    };
    for (checks) |c| {
        if (V.check(c[0], c[1]) != null) {
            f.focus(c[2]);
            break;
        }
    } else app.send();
}
```

Build the button after the fields, so their ids and this frame's typing are known when it's pressed.

## Writing your own rule

A custom rule is a function that says whether a value passes, the context it needs (any pointer, given back as is),
and its message. It is never called with an empty value or text that isn't UTF-8.

```zig
const Taken = struct {
    names: []const []const u8,

    fn notTaken(ctx: ?*const anyopaque, value: []const u8) bool {
        const t: *const Taken = @ptrCast(@alignCast(ctx.?));
        for (t.names) |n| if (std.mem.eql(u8, n, value)) return false;
        return true;
    }
};

const email_rules = [_]V.Rule{
    .required,
    .email,
    .custom(.{ .check = Taken.notTaken, .ctx = &app.taken }, "That address is already registered."),
};
```

Its issues have code `custom`; to tell several custom rules apart, compare `issue.rule.?.kind.custom.check`.

## Bundling a project's rules

A project's own rules are slices of rules, named once and used everywhere; zui needs to know nothing about them:

```zig
// rules.zig
pub const username = [_]V.Rule{ .required, .minLen(3), .maxLen(20) };
pub const port = [_]V.Rule{ .required, .integer, .range(1, 65535) };
```

Because a rule is a value and not a type checked at compile time, rules can also come from configuration while the
app runs:

```zig
var rules: [2]V.Rule = undefined;
rules[0] = .{ .kind = .{ .max_len = config.max_name } };
rules[1] = .{ .kind = .required, .message = config.required_text };
```

## Limits

- **One value at a time.** `zui.validate` checks values; walking a whole form, giving each value its path, checks
  across fields and focusing the first field to fix are [Forms](/guide/forms)' (`zui.Form`).
- **Numbers in one format.** `1.5` is a number, `1,5` isn't: numbers by the user's locale come with
  [#442](https://github.com/forinda/z-ui/issues/442).
- **Email domains are ASCII.** Browsers turn an international domain (`bücher.de`) into punycode before checking it;
  zui doesn't, so it fails.
- **A URL's host is only checked for being there**, not for the characters WHATWG's URL standard forbids in hosts.
- **No regular expression rule:** zui has no regex engine. A pattern is a custom rule.
- **No checks that wait** (a name already taken on a server): those come with fetching in the frame
  ([#516](https://github.com/forinda/z-ui/issues/516)), the answer fed back to a custom rule.
- **Overridden messages don't fill in numbers.** Placeholders come with translations.
- **Date and time bounds are in English, on a 24-hour clock**: other languages come with locales
  ([E31](https://github.com/forinda/z-ui/issues/439)), the desktop's 12- or 24-hour setting with
  [#577](https://github.com/forinda/z-ui/issues/577). The rules read ISO 8601 only; there's no rule for dates in
  words (that's the date field's). A year past Temporal's range is "not a real date" rather than outside the
  bounds, and a bound's fraction of a second isn't shown.
