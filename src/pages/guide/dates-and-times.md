---
title: "Dates and times"
description: "zui.time: plain dates, times and date-times with no time zone, after TC39's Temporal; building them, adding durations, the time between two dates, ISO weeks, months laid out in weeks, stepping through dates, the nth weekday, the range, ISO 8601 text written and read, and the date picker on them."
group: "Start"
order: 8
---

# Dates and times

`zui.time` holds calendar values: a day (`PlainDate`), a time of day (`PlainTime`), the two together
(`PlainDateTime`) and an amount of calendar time (`Duration`)
([#579](https://github.com/forinda/z-ui/issues/579), part of [E37](https://github.com/forinda/z-ui/issues/578)).
They follow TC39's [Temporal](https://tc39.es/proposal-temporal/): the names, the arithmetic and the range are
Temporal's, so what you know from JavaScript carries over. Dates are in
[ISO 8601](https://www.iso.org/iso-8601-date-and-time-format.html)'s calendar, the Gregorian one carried back before
1582 (year 0 is 1 BC), counted with Howard Hinnant's [day algorithms](https://howardhinnant.github.io/date_algorithms.html).
Nothing in `zui.time` allocates.

## Plain values: no time zone

"Plain" means the value has no time zone, by design: 9 December 2026 is a day on a calendar, a birthday or a due
date, not an instant. A meeting at 09:30 in Nairobi and one at 09:30 in Lisbon are the same `PlainTime`. That is
what a date field, a calendar or a schedule holds, and it can't go wrong across a daylight saving change, because
there is none. Instants and time zones come later
([#581](https://github.com/forinda/z-ui/issues/581): zones from the system's TZif files).

```zig
const T = zui.time;

const day: T.PlainDate = .{ .year = 2026, .month = 12, .day = 9 };
const at: T.PlainTime = .{ .hour = 9, .minute = 30 }; // second and nanosecond default to 0
const meeting: T.PlainDateTime = .{ .date = day, .time = at };
const span: T.Duration = .{ .months = 1, .days = 2 }; // every field defaults to 0
```

zui keeps no clock: today comes from the app (reading it from the system is
[#572](https://github.com/forinda/z-ui/issues/572)).

## Building a date

A struct literal is fine for a date you know exists. For one that comes from elsewhere (a year, a month and a day
typed apart, or worked out), `PlainDate.from` checks it, and its `Overflow` says what a day that doesn't exist
becomes:

```zig
const a = try T.PlainDate.from(2027, 2, 31, .constrain); // 2027-02-28: the month's last day
const b = T.PlainDate.from(2027, 2, 31, .reject); // error.OutOfRange
const c = try T.PlainDate.from(2027, 13, 1, .constrain); // 2027-12-01: a month past 12 is December
```

- **`.constrain`** cuts a month past 12 to December and a day past the month's end to its last day, as Temporal's
  default does.
- **`.reject`** gives `error.OutOfRange` for either.
- A month or day under 1, or a date outside [the range](#the-range), is `error.OutOfRange` with both.

`valid` says whether a date built by hand is a day of the calendar in range. `weekday`, `dayOfYear`, `daysInMonth`
and `inLeapYear` tell you about a date; `compare` orders two (`std.math.Order`), and `epochDays`/`fromEpochDays`
count days from 1970-01-01.

## Adding a duration

`add` moves a date by a `Duration`, the way Temporal does: years and months first, the day cut to the month
(`.constrain`) or refused (`.reject`), then weeks and days.

```zig
const jan31 = try T.PlainDate.from(2027, 1, 31, .reject);
const end_feb = try jan31.add(.{ .months = 1 }, .constrain); // 2027-02-28
// jan31.add(.{ .months = 1 }, .reject) is error.OutOfRange: there is no 31 February.
const mar1 = try jan31.add(.{ .months = 1, .days = 1 }, .constrain); // months first, then the day: 2027-03-01
const leap = try (T.PlainDate{ .year = 2024, .month = 2, .day = 29 }).add(.{ .years = 1 }, .constrain); // 2025-02-28
```

- **Negative durations go back:** `.{ .weeks = -2 }` is two weeks earlier.
- **Hours and smaller count as whole days**, cut toward zero: 24 hours adds a day, 23 hours 59 minutes adds nothing.
- **Only the result must be in range**: a step past the end and back by days is fine.
- **One sign per duration.** A `Duration` is positive, negative or zero as a whole; one with a positive and a
  negative field (a month on and a day back) is refused with `error.MixedSigns` where it's used. `Duration.sign`
  says which, and `negated` turns it round.

`daysBetween(a, b)` counts the calendar days from `a` to `b`, negative when `b` is earlier.

## The time between two dates

`a.until(b, largest)` is the duration from `a` to `b` in units no larger than `largest` (a `Unit`). Durations are
written here in ISO 8601's notation: P1Y2M21D is a year, two months and 21 days, P29D is 29 days.

| `largest` | Counts | 2026-12-09 until 2028-03-01 |
|---|---|---|
| `.year` | whole years, then months, then days | P1Y2M21D |
| `.month` | whole months, then days | P14M21D |
| `.week` | weeks, then days | P64W |
| `.day` (and `.hour` or smaller) | days | P448D |

Months are counted as Temporal counts them: whole months while the date stepped to doesn't pass `b`, its day not cut
to the month. So month ends give Temporal's results, which aren't always what a quick guess says:

| From | Until | `largest` | Gives |
|---|---|---|---|
| 2020-01-31 | 2020-02-29 | `.month` | P29D (31 February would pass it) |
| 2019-01-31 | 2019-03-01 | `.month` | P1M1D |
| 2024-02-29 | 2025-02-28 | `.year` | P11M30D (29 February 2025 would pass it) |
| 2020-03-31 | 2020-02-29 | `.month` | -P1M |

Two things hold for every pair of dates and every unit:

- **Adding it back gives the other date:** `a.add(a.until(b, u), .constrain)` is `b`. Only with `.constrain`: a
  month counted from 31 January lands on a month that may be shorter.
- **`since` is `until` negated:** `a.since(b, u)` is `a.until(b, u)` with every field turned round, as Temporal's
  `since` is. It is not `b.until(a, u)`, which counts from the other end and can differ at month ends: 2020-02-29
  until 2020-03-31 is P1M2D, but 2020-03-31 since 2020-02-29 is P1M.

## Weeks and months

`weekOfYear` gives a date's ISO 8601 week: weeks start on Monday and week 1 is the one holding the year's first
Thursday, so a day near New Year can be in the other year's week. It returns the week's year with its number:

```zig
const w1 = (T.PlainDate{ .year = 2020, .month = 12, .day = 31 }).weekOfYear(); // .{ .year = 2020, .week = 53 }
const w2 = (T.PlainDate{ .year = 2021, .month = 1, .day = 3 }).weekOfYear(); // .{ .year = 2020, .week = 53 }
const w3 = (T.PlainDate{ .year = 2024, .month = 12, .day = 30 }).weekOfYear(); // .{ .year = 2025, .week = 1 }
```

`startOfWeek(first)` and `endOfWeek(first)` give the first and last day of a date's week, weeks starting on the
`Weekday` you pass (`.monday` as ISO, `.sunday` as in the United States); `startOfMonth` and `endOfMonth` its
month's first and last day. 2026-12-09, a Wednesday, has its week from 2026-12-07 to 2026-12-13 starting on Monday,
2026-12-06 to 2026-12-12 starting on Sunday.

## Months and weeks

A `Month` (year and month) lays a month out
([#590](https://github.com/forinda/z-ui/issues/590)). `weeks(first)` gives its weeks as Python's
`calendar.monthcalendar` does: a 6 × 7 array of `?PlainDate`, `rows` of them used (4 to 6), each row starting on
`first`; days of other months are null. Nothing is allocated, so a month view needs no memory of its own:

```zig
const m: T.Month = .{ .year = 2026, .month = 8 };
const w = m.weeks(.monday); // w.rows is 6: 1 August is a Saturday, the 31st a Monday
for (w.days[0..w.rows]) |week| for (week) |day| {
    if (day) |d| drawDay(d) else drawEmpty();
};
```

The date picker's grid is `weeks`. `{f}` writes a month as `cal` and Python's `TextCalendar(0).formatmonth` do,
byte for byte, Monday first (`formatFrom(w, first)` for another day):

```text
   December 2026
Mo Tu We Th Fr Sa Su
    1  2  3  4  5  6
 7  8  9 10 11 12 13
14 15 16 17 18 19 20
21 22 23 24 25 26 27
28 29 30 31
```

Three more helpers for schedules and holidays:

- **`days(start, end, step)`** steps from `start` to `end`, both included, either way (a negative step goes back):
  `while (it.next()) |d|`. Each date is `start` and a whole number of steps, not the last date stepped again, so
  a month from 31 January gives 31 January, 28 February, 31 March. A zero step, one of hours or smaller
  (`error.InvalidStep`) and one of both signs (`error.MixedSigns`) are refused when it's made; it stops at the
  range's ends.
- **`nthWeekday(year, month, weekday, n)`** is the nth weekday of a month, 1 to 5 from its start, -1 to -5 from
  its end: US Thanksgiving is `nthWeekday(y, 11, .thursday, 4)`, Memorial Day `nthWeekday(y, 5, .monday, -1)`.
  Null when the month has no fifth one, or for any other `n`.
- **`fromWeek(year, week, weekday)`** is the day of an ISO week date, the other way round from `weekOfYear`:
  2025-W01 Monday is 2024-12-30. Week 53 of a year with 52 is `error.OutOfRange` (2026 has 53: it starts on a
  Thursday).

## The range

Dates go from -271821-04-19 to +275760-09-13 (`PlainDate.min` and `PlainDate.max`): Temporal's range, 100,000,000
days either side of 1970-01-01 and one more before. `from`, `fromEpochDays` and `add` give `error.OutOfRange` past
it; the start and end of a week or month at the very ends stop at `min` and `max`. No value at the edges, however
large a duration, makes it panic.

## Which calendar

The Gregorian calendar began on 15 October 1582, when Pope Gregory XIII's bull _Inter gravissimas_ replaced the
Julian calendar. Thursday 4 October 1582 (Julian) was followed by Friday 15 October: ten days were skipped, and
century years became leap years only when divisible by 400 (1900 is not one, 2000 is). Countries took it up one by
one: Catholic Europe in 1582, Britain and its colonies in 1752, Japan in 1873, Russia in 1918, Greece in 1923, Turkey
in 1926. Until a country switched, the same written date meant a different day there. Years counted from the birth
of Christ (Dionysius Exiguus, in 525) have no year 0: 1 BC is followed by AD 1.

zui's dates are the _proleptic_ Gregorian calendar: Gregory's rules carried back before 1582. ISO 8601 does this,
and so do Temporal, JavaScript's `Date`, Java's `java.time`, Python's `datetime` and SQL databases. Years are
numbered astronomically: year 0 is 1 BC and -1 is 2 BC, so 0 and -4 are leap years.

So a date before 1582, or before a country's switch, is a computed day, not the one its documents give: those are
usually Julian. Shakespeare died on 23 April 1616 by England's Julian calendar, which is 3 May 1616 in the
proleptic Gregorian calendar zui uses. ISO 8601 asks that years before 1583 be exchanged only by mutual agreement. Dates of today are
unaffected. There is no Julian or other historical calendar yet; an app of historical dates needs one, which would
come with the calendars of [E31](https://github.com/forinda/z-ui/issues/439).

## Text

Values print as ISO 8601 with `{f}`:

```zig
std.debug.print("{f} {f} {f}\n", .{ day, at, meeting }); // 2026-12-09 09:30:00 2026-12-09T09:30:00
```

- **Dates** are `YYYY-MM-DD`; a year outside 0 to 9999 takes a sign and six digits, as ISO's expanded years:
  `-000001-12-31`, `+010000-01-01`.
- **Times** are `HH:MM:SS`, with a fraction of a second when there is one, its trailing zeros cut
  (`09:30:00.5`).
- **Date-times** are the two joined by `T`.
- **Durations** are `P1Y2M3W4DT5H6M7.5S`, `-P1D` going back, and `PT0S` when zero; nanoseconds are written as the
  seconds' fraction.

## ISO 8601 text

`zui.time.iso` reads ISO 8601 text strictly, as Temporal does: the forms of
[RFC 3339](https://www.rfc-editor.org/rfc/rfc3339) and [RFC 9557](https://www.rfc-editor.org/rfc/rfc9557)
([#580](https://github.com/forinda/z-ui/issues/580)). It is for files, JSON, APIs and export, not for people: a
screen reader reads `2026-12-09` as digits and dashes, so ISO text is never the only text a person is shown, and
dates typed by people get a parser of their own ([#588](https://github.com/forinda/z-ui/issues/588)).

```zig
const iso = zui.time.iso;

const due = try iso.parseDate("2026-12-09"); // a PlainDate
const at = try iso.parseTime("09:30"); // a PlainTime
const when = try iso.parseDateTime("2026-12-09T09:30:15.5"); // a PlainDateTime; a date alone is midnight
const p = try iso.parse("2026-12-09T09:30+01:00[Europe/Paris]");
// p.date, p.time, p.offset_s (3600), p.utc (false: no Z), p.zone ("Europe/Paris", a slice of the text)
const span = try iso.parseDuration("P1Y2M3W4DT5H6M7.5S");
const east = try iso.parseOffset("+05:30"); // 19800 seconds
try iso.formatOffset(east, writer); // +05:30
```

What it takes:

- **Dates:** `2026-12-09` or `20261209`; years of four digits, or a sign and six (`+010000-01-01`, `-000001-12-31`;
  `-000000` is refused).
- **Times**, after `T`, `t` or a space: `09`, `09:30`, `09:30:15`, `0930`, `093015`, a fraction of 1 to 9 digits
  after `.` or `,`. A second of 60 (a leap second) is read as 59. Extended and basic forms don't mix.
- **Offsets**, only after a time: `Z` (UTC, `utc` set), `+01`, `+01:00`, `+0100`, `+01:00:00`, `+010000`.
- **Annotations:** one zone, first (`[Europe/Paris]`, `[+01:00]`), returned as written, not resolved; `[u-ca=iso8601]`
  (any other calendar is `error.Unsupported`); other `[key=value]`s are ignored unless marked critical with `!`
  (`[!foo=bar]` is `error.Unsupported`).
- **Durations:** `±P1Y2M3W4DT5H6M7.5S`, units in that order, each once, in either case; a fraction only on the last
  unit and only hours, minutes or seconds. `PT1.5H` is an hour and 30 minutes.

The errors: `error.Invalid` for text that isn't one of these, `error.OutOfRange` for a value past its range (30
February, a year past [the range](#the-range), a duration field past its type), `error.Unsupported` as above.
`parseDate`, `parseTime` and `parseDateTime` refuse `Z`, as Temporal's plain types do: an instant in UTC has no local
date. `parseTime` takes a time alone, its `T` optional unless the text also reads as a month and day or a year and
month (`1214`, `2021-12` need `T1214`, `T2021-12`).

The text is untrusted: at most `max_text` (1024) bytes, each read once, nothing allocated; truncated and mutated
text, 10,000-digit fields and huge durations give a value or an error, never a panic. Written values read back:
`parseDate` of a date's `{f}` is the date, over the whole range, and so for durations and offsets.

## Times of day

A `PlainTime` is 24-hour, to the nanosecond, with no leap seconds. `add` takes a duration's hours and smaller and
goes round the clock, telling you how many days it went past midnight:

```zig
const r = try (T.PlainTime{ .hour = 23, .minute = 30 }).add(.{ .hours = 1 });
// r.time is 00:30:00, r.days is 1 (-1 going back past midnight)
```

Years to days are ignored there; `error.MixedSigns` as for dates.

## Dates with times

`PlainDateTime.add` adds the hours and smaller to the time first, then the days that carries over with the rest to
the date; `until` and `since` count the dates as `PlainDate` does and then hours, minutes, seconds and nanoseconds,
borrowing a day when the times go the other way:

```zig
const late: T.PlainDateTime = .{ .date = .{ .year = 2026, .month = 12, .day = 31 }, .time = .{ .hour = 23, .minute = 30 } };
const next = try late.add(.{ .hours = 1 }, .reject); // 2027-01-01T00:30:00

const a: T.PlainDateTime = .{ .date = .{ .year = 2026, .month = 1, .day = 1 }, .time = .{ .hour = 23 } };
const b: T.PlainDateTime = .{ .date = .{ .year = 2026, .month = 1, .day = 2 }, .time = .{ .hour = 1 } };
const gap = a.until(b, .day); // PT2H: not a day, two hours
```

With `largest` an hour or smaller the days are counted in it too: two days is P2D by `.day`, PT48H by `.hour`. The
round trip holds here too: `a.add(a.until(b, u), .constrain)` is `b`.

## The date picker

The [date and time pickers](/how-it-works/widgets#date-and-time-pickers) hold these values: `w.calendar` and
`w.dateField` a `?zui.time.PlainDate`, `w.timeField` a `zui.time.PlainTime`, and their `.min`, `.max` and `.today`
are `PlainDate`s:

```zig
due: ?zui.time.PlainDate = null,
at: zui.time.PlainTime = .{ .hour = 9, .minute = 30 },

_ = try w.dateField(f, @src(), rect, &app.due, .{ .label = "Due", .today = app.today });
_ = try w.timeField(f, @src(), rect2, &app.at, .{});
```

The picker keeps to years 1 to 9999, so a year fits its four digits: the calendar's month and year steps stop there,
and `w.parseDate` takes only such years. A time field shows hours and minutes and keeps the value's seconds and
nanoseconds.

## Limits

- **The ISO calendar only, in English.** No other calendars; names of months and days in other languages come with
  locales ([E31](https://github.com/forinda/z-ui/issues/439)).
- **No time zones or instants yet** ([#581](https://github.com/forinda/z-ui/issues/581)), and no clock: today comes
  from the app.
- **Durations aren't balanced, rounded or totalled.** P1M stays a month, 90 minutes stay 90 minutes; there is no
  Temporal `round`, `total` or `relativeTo`, so two durations can't be compared.
- **No `PlainYearMonth` or `PlainMonthDay`**, no `PlainTime.until`, and no checked `PlainTime.from` (a struct
  literal with an hour past 23 isn't refused).
- **`PlainDateTime`'s first instant** is midnight of -271821-04-19, one nanosecond before Temporal's.
- **ISO 8601 as Temporal takes it.** No ordinal dates (`2026-343`), week dates (`2026-W50-3`), hour 24, years of
  fewer than four digits, intervals or repeating intervals, as in Temporal; no offsets with a fraction of a second,
  and no limit on a duration's total beyond each field's type (Temporal caps the time part at 2^53 seconds). Zone
  annotations aren't resolved until [#581](https://github.com/forinda/z-ui/issues/581).
- **More text is coming.** Formatting by fields and styles ("9 Dec 2026",
  [#582](https://github.com/forinda/z-ui/issues/582)), date rules in `zui.validate`
  ([#583](https://github.com/forinda/z-ui/issues/583)), relative labels ("yesterday at 14:05",
  [#586](https://github.com/forinda/z-ui/issues/586)), ranges ([#587](https://github.com/forinda/z-ui/issues/587))
  and dates typed in words ([#588](https://github.com/forinda/z-ui/issues/588)) are still to come. Until #588 the
  date field reads text with its own lenient parser (`2026-1-5`).
- **No year of months side by side** (Python's `prcal`) and no weekends or working days, which depend on the
  country (E31).
