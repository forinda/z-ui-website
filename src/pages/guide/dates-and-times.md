---
title: "Dates and times"
description: "zui.time: plain dates, times and date-times with no time zone, after TC39's Temporal; building them, adding durations, the time between two dates, ISO weeks, months laid out in weeks, stepping through dates, the nth weekday, the range, ISO 8601 text written and read, time zones from the tz database with daylight saving's gaps and overlaps, and the date picker on them."
group: "Start"
order: 13
---

# Dates and times

`zui.time` holds calendar values: a day (`PlainDate`), a time of day (`PlainTime`), the two together
(`PlainDateTime`) and an amount of calendar time (`Duration`)
([#579](https://github.com/forinda/z-ui/issues/579), part of [E37](https://github.com/forinda/z-ui/issues/578)).
They follow TC39's [Temporal](https://tc39.es/proposal-temporal/): the names, the arithmetic and the range are
Temporal's, so what you know from JavaScript carries over. Dates are in
[ISO 8601](https://www.iso.org/iso-8601-date-and-time-format.html)'s calendar, the Gregorian one carried back before
1582 (year 0 is 1 BC), counted with Howard Hinnant's [day algorithms](https://howardhinnant.github.io/date_algorithms.html).
Nothing in `zui.time` allocates but a zone read from a file.

## Plain values: no time zone

"Plain" means the value has no time zone, by design: 9 December 2026 is a day on a calendar, a birthday or a due
date, not an instant. A meeting at 09:30 in Nairobi and one at 09:30 in Lisbon are the same `PlainTime`. That is
what a date field, a calendar or a schedule holds, and it can't go wrong across a daylight saving change, because
there is none. Exact time and time zones are [their own types](#time-zones).

```zig
const T = zui.time;

const day: T.PlainDate = .{ .year = 2026, .month = 12, .day = 9 };
const at: T.PlainTime = .{ .hour = 9, .minute = 30 }; // second and nanosecond default to 0
const meeting: T.PlainDateTime = .{ .date = day, .time = at };
const span: T.Duration = .{ .months = 1, .days = 2 }; // every field defaults to 0
```

Today and the time now come from the system's clock and zone: see [Now and today](#now-and-today).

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

## Formatting

`{f}` is ISO's text, for files. For people, `zui.time.format` writes a value as they read it, in words where a
number could be misread:

```zig
try zui.time.format(w, day, .{ .date = .medium });                   // 9 Dec 2026
try zui.time.format(w, meeting, .{ .date = .full, .time = .short }); // Wednesday 9 December 2026 at 09:30
try zui.time.format(w, day, .{ .fields = .{ .weekday = .short, .day = .numeric, .month = .short } }); // Wed 9 Dec
```

**Say which fields, not their order.** An app picks a style or a set of fields; the order and the punctuation are
the language's, as `Intl.DateTimeFormat`, ICU's skeletons and Apple's `Date.FormatStyle` leave them. English is
day first with no commas and plain spaces:

| Style | Date | Time |
|---|---|---|
| `full` | Wednesday 9 December 2026 | 09:30:00 UTC+01:00 |
| `long` | 9 December 2026 | 09:30:00 CET |
| `medium` | 9 Dec 2026 | 09:30:00 |
| `short` | 09/12/2026 | 09:30 |

Full and long times add the zone; a `PlainTime` or `PlainDateTime` has none, so they show as medium. With neither a
style nor fields, a date is medium and a time short. A date and a time are joined by " at " after a full or long
date and by a comma after the others.

**Fields** (`.fields`, which wins over the styles) name the parts and how wide each is: `weekday`, `day`, `month` and
`year` as `.numeric`, `.two_digit`, `.short` ("Dec", "Wed") or `.long` ("December", "Wednesday"); `hour`, `minute`
and `second`; and `zone`. English has a pattern for these sets: day, month and year (`09/12/2026` with a numeric
month, `9 Dec 2026` in words), with the weekday, without the year, month and year, the month or weekday alone,
the day or year alone; hours and minutes, with seconds, minutes and seconds. Another set is
`error.UnsupportedFields` until locales bring CLDR's matching ([E31](https://github.com/forinda/z-ui/issues/439)).

**What a value doesn't have doesn't compile.** The options are per type: a `PlainDate` has no `time` style, `clock`
or `hour`, and a `PlainDateTime` no `zone`, so asking a date for its hour is a compile error (`expected type
'HasNoTime', found 'bool'`), where Temporal throws.

**The clock** is the app's `.clock` (`.h12` or `.h23`), else the desktop's, else the language's: 24 hours in zui's
English. `zui.time.resolveClock(app, &zui.time.english)` gives it. `zui.time` knows nothing of the desktop: widgets
pass `f.clock()` where the app chose none, the desktop's setting (GNOME's `clock-format`, read through the Settings
portal as `System.clock_24h`; null where the desktop says nothing,
[#577](https://github.com/forinda/z-ui/issues/577)). An app formatting times itself does the same:
`.clock = app.clock orelse f.clock()`. The date picker's time field and time labels follow it when the app sets no
clock.

**This year** can be left out, as Android does: `.omit_current_year = f.today()` writes "9 Dec" for this year's
dates and "9 Dec 2025" for others.

**Zones** show their abbreviation only where it is a name (`CET`); tz writes `+03` where a zone has none, and those,
like fixed offsets, show as the offset: `UTC+3`, `UTC+5:30`, `UTC` (full time: `UTC+03:00`). Zone names ("Central
European Time") come with locales.

**Parts.** `formatParts(&parts, &buf, value, opts)` gives the same text as typed pieces (`Part`: weekday, day,
month, year, hour, minute, second, fraction, day period, zone, or literal), for a label that dims the year or a
description built from them. Joined, they are exactly `format`'s text; too small a `parts` or `buf` is
`error.NoSpaceLeft`. Nothing allocates.

**Patterns are the escape hatch.** `formatPattern(w, "d MMM y", value, &zui.time.english)` takes a
[CLDR pattern](https://www.unicode.org/reports/tr35/tr35-dates.html#Date_Field_Symbol_Table): `y`, `M`/`L`, `d`,
`E`, `a`, `h`/`H`/`K`/`k`, `m`, `s`, `S`, `z`, `O`, `X`/`x`, text in single quotes. A pattern fixes one language's
order into the app for good, which is why styles and fields come first; patterns are also how CLDR's data will
arrive. A pattern is untrusted: at most 256 bytes, and a letter zui doesn't know (eras, quarters, weeks), too many of
one or a field the value lacks is `error.InvalidPattern`.

**In the user's language.** `zui.cldr.datesFor(locale)` gives CLDR's names and patterns for the locale, to pass as
`.names`: German writes "Mittwoch, 9. Dezember 2026", American English "December 9, 2026", Japanese "2026年12月9日",
Russian "9 декабря 2026 г." and, standing alone, "декабрь 2026 г.", Thai with its Buddhist era. It holds every locale
CLDR 49 counts as modern, 420 of them, scripts and variants included (Valencian `ca-ES-valencia`, polytonic Greek `el-polyton`): `sr_Latn` is Serbian in Latin letters, `zh_TW` and `zh_HK`
traditional Chinese (a territory whose script differs is looked up as that script). Others get zui's English.
`zui.cldr.firstWeekday(locale)` is the day a territory's weeks start on, for a calendar's `first_weekday`. The same
names carry the language's relative times, durations and range dashes, below.

**Only the languages you ship.** All of them add about 3.9 MB to a release build. Build with
`-Dcldr-locales=en,de,de-CH` and only those are compiled in; a name CLDR doesn't have is a compile error. A locale left
out falls back as one CLDR lacks: its language's, else English.

```zig
const names = zui.cldr.datesFor(locale);
try zui.time.format(w, today, .{ .date = .long, .names = names });
```

**Numbers** go through `zui.number.format(w, value, opts, zui.cldr.numbersFor(locale))`: "1,234.5", "1.234,5",
"1 234,5", Hindi's "12,34,567". Options set the fraction digits (rounded half to even, as ICU), grouping, a percent
and a plus sign. Short numbers stay ungrouped where the language says so (Spanish and Polish write "1234").

## Relative time

"5 minutes ago" is two problems: wording a count of a unit, and choosing the unit. `zui.time.relative` does both,
and chooses days by the calendar, not by the time that has passed: a file saved at 23:50 and seen at 00:10 is "20
minutes ago" and "Yesterday at 23:50", never "a day ago"; something 24 hours ahead is "tomorrow", not "in 23 hours"
([#586](https://github.com/forinda/z-ui/issues/586)).

```zig
const r = try zui.time.relative.ago(w, post.at, f.now(), f.zone(), .{});      // 5 minutes ago
_ = try zui.time.relative.calendar(w, file.modified, f.now(), f.zone(), .{}); // Yesterday at 14:05
try zui.time.relative.phrase(w, -1, .day, .long, &zui.time.english);         // yesterday
```

**`ago`** is for an activity feed: "now" under a minute, then minutes, then hours, both rounded (one minute from 60
to 89 seconds, hours from 59 and a half minutes) and never seconds; once 23 and a half hours have passed, calendar
days ("yesterday", "3 days ago") up to 6, then the date ("3 Dec", with the year only when it isn't this one). Ahead
it says "in 5 minutes", "in 3 hours", "tomorrow", then the date: a future day past tomorrow is clearer as a date
([Primer](https://primer.style/product/components/relative-time/guidelines)). `.width = .short` writes "5 min. ago",
for text people read on screen: speech reads it badly, so the time label keeps to the long words.

**`calendar`** is for a list of files, and changes at most once a day: the time for today ("14:05"), "Yesterday at
14:05" and "Tomorrow at 09:00", the weekday within six days ("Monday"), then "3 Dec" this year and "3 Dec 2024"
before. `.grain = .day` leaves the times out ("Today", "Yesterday").

| Seen at 12:00 on Wednesday 9 December 2026 | `ago` | `calendar` |
|---|---|---|
| 11:59:30 | now | 11:59 |
| 11:55 | 5 minutes ago | 11:55 |
| 09:00 | 3 hours ago | 09:00 |
| Tuesday 8 December, 09:00 | yesterday | Yesterday at 09:00 |
| Monday 7 December | 2 days ago | Monday |
| Wednesday 2 December | 2 Dec | 2 Dec |
| 3 December 2024 | 3 Dec 2024 | 3 Dec 2024 |
| Thursday 10 December, 09:00 | in 21 hours | Tomorrow at 09:00 |
| Friday 11 December | 11 Dec | 11 Dec |

**When the text changes.** Both return a `Relative` whose `next` is the instant the text next changes, exactly: the
nanosecond before, the text is the same. Days end at the zone's local midnight, across daylight saving changes
(Temporal's start of day). A past date in another year never changes (`null`); a date in a later year changes on
that year's 1 January, when its year is dropped ("3 Dec 2027" becomes "3 Dec"). Ask a frame for the earliest `next` of all
the labels a frame draws, and a list of 10,000 asks one; the [time label](/how-it-works/widgets#time-labels) does
that for you.

**`phrase`** only words a count, as `Intl.RelativeTimeFormat` does: -1, 0 and +1 by name where English has one
("yesterday", "now", "next week"), else "in 2 hours", "5 min. ago". The words are `Names.relative`, CLDR's English,
or the language's from `zui.cldr.datesFor(locale)`, each count in the form its language uses (`zui.plural`): Russian's
"через 2 дня", "через 5 дней", "через 21 день", Arabic's dual "قبل يومين", German's "gestern" (checked against ICU).

**Show the date too.** "3 days ago" asks the reader to work out the day. Give the absolute date and time within
reach, as the time label's tooltip and description do: screen readers read the visible text as the name, and the
date in words as its description.

## Ranges and durations

Two dates or times are written with what they share written once
([#587](https://github.com/forinda/z-ui/issues/587)), by CLDR's interval rule: the greatest field that differs (year,
month, day, AM or PM, then the time) and every field below it are written for each end, the rest once.

```zig
try zui.time.formatRange(w, start, end, .{}, .dash);                     // 3 – 5 Jan 2026
try zui.time.formatRange(w, start, end, .{}, .to);                       // 3 to 5 Jan 2026
try zui.time.formatDuration(w, .{ .hours = 1, .minutes = 30 }, .long, &zui.time.english); // 1 hour, 30 minutes
```

`formatRange` takes the same options as `format`, for two values of one type:

| From | To | Options | Text |
|---|---|---|---|
| 3 Jan 2026 | 5 Jan 2026 | medium | 3 – 5 Jan 2026 |
| 3 Jan 2026 | 5 Feb 2026 | medium | 3 Jan – 5 Feb 2026 |
| 30 Dec 2025 | 5 Jan 2026 | medium | 30 Dec 2025 – 5 Jan 2026 |
| 3 Jan 2026 | 3 Jan 2026 | medium | 3 Jan 2026 |
| 3 Jan 2026 | 5 Jan 2026 | full | Saturday 3 January – Monday 5 January 2026 |
| 3 Jan 2026 | 5 Jan 2026 | short | 03/01/2026 – 05/01/2026 |
| 09:00 | 11:30 | short | 09:00 – 11:30 |
| 09:00 | 11:30 | short, 12-hour | 9:00 – 11:30 AM |
| 09:00 | 13:30 | short, 12-hour | 9:00 AM – 1:30 PM |
| 3 Jan 2026, 09:00 | 3 Jan 2026, 11:30 | medium, short | 3 Jan 2026, 09:00 – 11:30 |
| 10 Nov 2026, 00:00 | 12 Nov 2026, 00:00 | medium date only | 10 – 11 Nov 2026 |

Two values equal at the precision shown are written once: 09:00:05 to 09:00:40 at `.short` is "09:00". The hours,
minutes and seconds go together, so "09:00 – 09:30", never "09:00 – 30"; a numeric date is written whole at both
ends, and a weekday keeps its month, as in ICU's English. An end at midnight shown without its time is taken as
exclusive and counts as the day before, as Android does: an event from 10 November 00:00 to 12 November 00:00 is "10
– 11 Nov". `omit_current_year` leaves the year out only when both ends are in it. The ends are written as given.

**Dash or "to".** `.dash` joins the ends with an en dash between spaces, for text that is drawn (the GNOME HIG's
ranges). Screen readers may read a dash as "hyphen", or as nothing, so give `.to` in a node's description: "3 to 5
Jan 2026", as Atlassian and GOV.UK ("10am to 11am") write ranges.

**Durations** are written as `Intl.DurationFormat` writes them in English, units that are zero left out of the words:

| Style | 1 hour 30 minutes | 1 day 1 hour 30 minutes | minus 1 hour 30 minutes |
|---|---|---|---|
| `long` | 1 hour, 30 minutes | 1 day, 1 hour, 30 minutes | -1 hour, 30 minutes |
| `short` | 1 hr, 30 min | 1 day, 1 hr, 30 min | -1 hr, 30 min |
| `narrow` | 1h 30m | 1d 1h 30m | -1h 30m |
| `digital` | 1:30:00 | 1 day, 1:30:00 | -1:30:00 |

Nothing is balanced: 90 minutes is "90 minutes" and "0:90:00". A duration of nothing is "0 seconds" ("0:00:00"),
where `Intl.DurationFormat` writes nothing. Nanoseconds are written as milliseconds, microseconds and nanoseconds in
words, and as seconds' fraction in `digital` ("0:05:03.12"). A duration whose fields don't share a sign is
`error.MixedSigns`. The narrow style is for tight spaces people read: "5m" is read aloud as five metres, and months and minutes are
both "m" (CLDR's English), so give the long words in a description. The words are `Names.range`: with a language's
from `zui.cldr`, units take its plural forms and join as its lists do ("1 Stunde, 30 Minuten und 5 Sekunden", "2 часа
5 минут"), and a range's dash is the language's ("～" in Japanese, " — " in Russian). Ranges still put the dash
between whole values: CLDR's per-field interval patterns ("3.–5. Dez.") aren't read yet.

## ISO 8601 text

`zui.time.iso` reads ISO 8601 text strictly, as Temporal does: the forms of
[RFC 3339](https://www.rfc-editor.org/rfc/rfc3339) and [RFC 9557](https://www.rfc-editor.org/rfc/rfc9557)
([#580](https://github.com/forinda/z-ui/issues/580)). It is for files, JSON, APIs and export, not for people: a
screen reader reads `2026-12-09` as digits and dashes, so ISO text is never the only text a person is shown, and
dates typed by people get a parser of their own ([Typing dates](#typing-dates)).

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

A form field holding ISO text is checked with [`zui.validate`'s date rules](/guide/validation#dates-and-times)
(`.date(min, max)`, `.time`, `.dateTime`), which read it with these parsers and say what's wrong in words.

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

## Time zones

A `PlainDateTime` is what a wall clock reads; an `Instant` is a point on the UTC time line (nanoseconds since
1970-01-01 in an `i96`, Temporal's range, leap seconds ignored); a `Zone` maps one to the other; a `ZonedDateTime`
is an instant seen in a zone ([#581](https://github.com/forinda/z-ui/issues/581)). Use a `ZonedDateTime` for a
moment that happened or will happen at one instant (a meeting, a log line, "edited at"), and a plain value for
what has no zone (a birthday, a due date, "every day at 09:00").

A zone comes from the tz database's compiled files (TZif, `/usr/share/zoneinfo/Europe/Paris` on Linux), from a
POSIX TZ string, or is a fixed offset:

```zig
const bytes = try std.Io.Dir.cwd().readFileAlloc(io, "/usr/share/zoneinfo/Europe/Paris", gpa, .limited(T.tzif.max_bytes));
defer gpa.free(bytes);
var paris = try T.Zone.parseTzif(gpa, "Europe/Paris", bytes); // copies both
defer paris.deinit(gpa);

const ny = try T.Zone.parsePosix("EST5EDT,M3.2.0,M11.1.0"); // borrows the text
const kolkata = T.Zone.fixed(5 * 3600 + 30 * 60);          // id "+05:30"
const utc = T.Zone.utc;
```

A file is untrusted input: it is checked whole before anything is copied (at most 256 KiB, every count against the
length, transitions in order, indexes in range, abbreviations terminated, the footer a TZ string), and anything else
is `error.Malformed`. Lookups are a binary search over the transitions; times after the last one come from the
footer's rule, worked out per year. The system's own zone and the time now are in
[Now and today](#now-and-today).

```zig
const now = T.Instant.now(io); // the system's real-time clock
paris.offsetAt(now);        // 3600 in winter, 7200 in summer: seconds east of UTC
paris.abbreviationAt(now);  // "CET", "CEST"
paris.nextTransition(now);  // the next instant the offset or abbreviation changes, or null

const here: T.ZonedDateTime = .{ .instant = now, .zone = &paris }; // borrows the zone
here.local();               // the wall clock: a PlainDateTime
```

### Zones by name

`Zone.load` reads a zone by its tz name from `$TZDIR` (when the environment given has it), else
`/usr/share/zoneinfo` ([#1005](https://github.com/forinda/z-ui/issues/1005)). The name is untrusted: an empty one,
an absolute path, `..`, a NUL or more than 255 bytes is `error.NotFound`, as is anything that isn't a regular TZif
file. Linux only for now; elsewhere every name is `NotFound`.

```zig
var nairobi = try T.Zone.load(gpa, "Africa/Nairobi", .{ .env = init.environ_map });
defer nairobi.deinit(gpa);
```

### The list of zones

`zui.time.zones` reads the tz database's `zone1970.tab`: each zone in use since 1970 with its countries (ISO 3166
codes), the place it's named after and a comment. A world clock picks cities from it:

```zig
var list = try T.zones.load(gpa, .{ .env = init.environ_map }); // $TZDIR/zone1970.tab, else /usr/share/zoneinfo's
defer list.deinit(gpa);
for (list.places) |place| {
    if (place.inCountry("KE")) std.debug.print("{s} {d:.2} {d:.2}\n", .{ place.name, place.latitude, place.longitude });
}
const paris = list.find("Europe/Paris").?; // .codes "FR,MC", .latitude 48.8667, .longitude 2.3333
```

The file is untrusted. `load` and `parse` read at most 1 MiB and keep at most 4,096 places (the rest counted in
`skipped`); a line that doesn't read (codes that aren't two capitals, a coordinate past ±90° or ±180° or with
minutes past 59, a name with `..` or `//`, a comment that isn't UTF-8 or holds controls) is left out and counted
there too. `zones.iterate(bytes)` walks text the app already has, with nothing copied, and counts only the lines
that don't read: its size and how many places it takes are the caller's to bound. The file is read when `load` is
called; a tzdata update meanwhile needs another `load`.

### Sunrise and sunset

`zui.time.sun.day(date, latitude, longitude, &zone)` gives a place's solar noon, sunrise and sunset, and civil,
nautical and astronomical dawn and dusk (the sun 6°, 12° and 18° under the horizon), by NOAA's solar calculator's
equations. The zone picks which day: the one whose solar noon is nearest that date's noon on the zone's wall clock,
so a place by the date line gets its own date's sun.

```zig
const date: T.PlainDate = .{ .year = 2026, .month = 12, .day = 9 };
const sun = try T.sun.day(date, -1.283, 36.817, &nairobi);
switch (sun.sunrise) {
    .at => |instant| {
        const local: T.ZonedDateTime = .{ .instant = instant, .zone = &nairobi };
        std.debug.print("sunrise {f}\n", .{local});
    },
    .always_above => {}, // no sunrise this morning: the sun was up all night (it may still set tonight)
    .always_below => {}, // no sunrise: polar night
}
// A whole day of midnight sun, none of polar night; a sunrise with no sunset counts to twelve hours after noon,
// a sunset with no sunrise from twelve hours before.
const light = sun.daylightSeconds();
```

Each event is an `Instant`, so any zone shows it. Where the sun never crosses an event's altitude that day, the
event says which side it stayed on, never a made-up time. Accuracy is NOAA's, about a minute between ±72° latitude
(checked against timeanddate.com's 2026 tables for Nairobi, Tromsø's polar night and midnight sun, Kiritimati,
London and Sydney); refraction is the standard atmosphere's, not the day's weather or the place's height. A
latitude past ±90°, a longitude past ±180° or a value that isn't a number is `error.InvalidPlace`.

### Gaps and overlaps

When clocks go forward, an hour of wall time never happens; when they go back, an hour happens twice. In Paris on
29 March 2026 the clock jumps from 02:00 to 03:00, and on 25 October 2026 it goes from 03:00 back to 02:00:

```text
29 March 2026, a gap: clocks go forward at 01:00 UTC

UTC   00:00     00:30     01:00     01:30     02:00
        ├─────────┼─────────┼─────────┼─────────┤
wall  01:00     01:30     03:00     03:30     04:00
      +01:00 (CET)        ↑ +02:00 (CEST)
                          02:00 to 02:59 never shows: 02:30 is no instant

25 October 2026, an overlap: clocks go back at 01:00 UTC

UTC   00:00     00:30     01:00     01:30     02:00
        ├─────────┼─────────┼─────────┼─────────┤
wall  02:00     02:30     02:00     02:30     03:00
      +02:00 (CEST)       ↑ +01:00 (CET)
                          02:00 to 02:59 shows twice: 02:30 is two instants
```

So a wall time is one instant, none, or two. `Zone.instantOf` (and `ZonedDateTime.fromLocal`) takes a
`Disambiguation` saying which, as Temporal's option does:

| `Disambiguation` | In a gap (02:30, 29 March) | In an overlap (02:30, 25 October) |
|---|---|---|
| `compatible` | moved forward by the gap: 03:30+02:00 | the earlier: 02:30+02:00 |
| `earlier` | moved back by the gap: 01:30+01:00 | 02:30+02:00 |
| `later` | 03:30+02:00 | the later: 02:30+01:00 |
| `reject` | `error.Skipped` | `error.Ambiguous` |

`compatible` is what most systems do (JavaScript's `Date`, RFC 5545's calendars); use `reject` where the person
should be asked, as a meeting scheduler would. Gaps aren't always an hour: Lord Howe Island moves by half an hour,
and Samoa skipped all of 30 December 2011, crossing the date line (`compatible` takes 12:00 that day to 12:00 on the
31st).

### Arithmetic

`ZonedDateTime.add` moves the wall clock for years, months, weeks and days, then exact time for hours and smaller.
A day after noon is noon the next day, however many hours that is; 24 hours is 24 hours:

```zig
const noon = try T.ZonedDateTime.fromLocal(.{ .date = .{ .year = 2026, .month = 3, .day = 28 }, .time = .{ .hour = 12 } }, &paris, .reject);
const day = try noon.add(.{ .days = 1 }, .constrain);    // 2026-03-29T12:00:00+02:00[Europe/Paris]: 23 hours later
const hours = try noon.add(.{ .hours = 24 }, .constrain); // 2026-03-29T13:00:00+02:00[Europe/Paris]
noon.until(day, .day);                                    // P1D
noon.until(day, .hour);                                   // PT23H
```

A wall time the days land on that falls in a gap or overlap is taken as `compatible`. `until` and `since` count the
same way back, as Temporal's: with a `largest` of a day or more, whole years, months, weeks and days on the wall
clock (as `PlainDate.until` counts the dates, to the last day whose wall time doesn't pass the end), then the exact
time left in hours and smaller; with an hour or less, exact time. 02:30 on 28 February to 03:00 on 29 March is a
month, 23 hours and 30 minutes: 02:30 on 29 March is in the gap, `compatible` makes it 03:30, past the end. Adding
what `until` gave always lands back on the end. Days are counted on the first value's zone. `startOfDay` is the day's first instant: midnight, or where a gap that swallows
midnight ends (Santiago on 6 September 2026 starts at 01:00).

### Text

`{f}` writes RFC 9557 text, the wall time, the offset and the zone: `2026-03-29T03:30:00+02:00[Europe/Paris]`.
`ZonedDateTime.parse(text, &zone)` reads it back in a zone the app gives, which the annotation must name (case
aside). Offsets are written rounded to the minute, as Temporal does (Paris's 1891 local mean time, +00:09:21, is
`+00:09`). An offset in the text must be the zone's at that wall time (Temporal's `offset: "reject"`; one without
seconds matched to the minute), and picks between
the two instants of an overlap; `Z` is that instant whatever the wall time; without either the wall time is taken
as `compatible`; a date alone is its day's start. An annotation naming another zone, or an offset the zone doesn't
have then, is `error.ZoneMismatch`.

Abbreviations are for show: tz writes `+03` for a zone with none in use, and the same letters mean different zones
("CST" is in America, China and Cuba). Show the offset where the abbreviation can't be trusted, and a zone only
when it differs from the reader's ("09:00 UK time"); `format` does the first ([Formatting](#formatting)).

## Now and today

`Instant.now(io)` reads the system's real-time clock (`std.Io.Clock.real`, on every system). The system's zone is
read once by `ui.run`, from the environment the window was opened with (`Window.openFromEnv`'s `TZ` and `TZDIR`)
([#572](https://github.com/forinda/z-ui/issues/572)); frames then have the time and the day:

```zig
// Nothing to call: ui.run reads the zone, and follows it. To read another
// environment, before or during the run:
try ui.loadLocalZone(&env);

f.now();               // an Instant: the wall clock when the frame is built
f.zone();              // the local Zone ("Europe/Paris"), or UTC
f.today();             // a PlainDate: today on the wall, in that zone
f.nextLocalMidnight(); // the instant tomorrow starts, for a label that names the day
f.redrawAt(instant);   // a frame at that time on the wall clock
f.zone_changed;        // the zone or the clock changed since this window's last frame
```

`zui.time.loadLocal(gpa, env, .{})` is the same without a `Ui`. On Linux it reads the zone as the C library does:

| `TZ` | Zone |
|---|---|
| unset | `/etc/localtime`, named after `zoneinfo/` in its link ("Europe/Paris"), else by its path |
| empty, or `:` | UTC |
| `Europe/Paris` or `:Europe/Paris` | the file under `$TZDIR`, else `/usr/share/zoneinfo` |
| `/srv/zones/Paris` | that file |
| `EST5EDT,M3.2.0,M11.1.0` or `:EST5EDT,M3.2.0,M11.1.0` | the POSIX TZ string's rules (with a colon, when no file has that name, as glibc) |

The environment is untrusted: a name with `..`, a NUL or over 255 bytes is refused before any file is opened. Only a
regular file is read: a device, a FIFO or a directory is never opened (`TZ=/dev/tty1` is UTC), and the file is checked
again once open, then read up to 256 KiB and checked as any TZif file. A zone that
can't be read (a dangling link, a directory, not TZif) gives UTC, logged at info. On Windows the zone is the
registry's, named by its IANA name (`W. Europe Standard Time` is `Europe/Berlin`), read once when `run` starts
([#584](https://github.com/forinda/z-ui/issues/584)); macOS gives UTC until
[#585](https://github.com/forinda/z-ui/issues/585).

`nextLocalMidnight` is the first instant of the day after `today`: 00:00, or where the clocks skip midnight (a zone
whose daylight time starts at 00:00 or 23:30) the end of the gap, Temporal's `startOfDay`; `Instant.max` at the end of
the range. Ask a frame for it with `redrawAt`, and a label that says "Today" changes overnight; ask nothing past the
range, or for a time already gone (it would come at once, every frame):

```zig
const next = f.nextLocalMidnight();
if (next.ns > f.now().ns and next.ns < zui.time.Instant.max.ns) f.redrawAt(next);
```

`redrawAt` waits on the wall clock, unlike `redrawIn`, whose frame clock stops while the machine sleeps and doesn't
see the clock being set. On Linux it is a `CLOCK_REALTIME` timer armed for that instant with
`TFD_TIMER_CANCEL_ON_SET` ([timerfd_create(2)](https://man7.org/linux/man-pages/man2/timerfd_create.2.html)): after a
suspend it fires as soon as the machine wakes past that time, and with no wakeups before it. The soonest time a frame
asks for wins, as with `redrawIn`.

The zone and the clock are followed while the app runs
([#594](https://github.com/forinda/z-ui/issues/594)):

- **The zone.** When it comes from `/etc/localtime` (`TZ` unset), `ui.run` listens to systemd's
  [timedate1](https://www.freedesktop.org/software/systemd/man/latest/org.freedesktop.timedate1.html) on the system
  bus, as GNOME Clocks does: when its `Timezone` changes (Settings, `timedatectl set-timezone`, an automatic zone on
  travel), the zone is read again from `/etc/localtime`. Only timedated's own signal counts, and its value isn't used;
  others' and malformed ones are logged at info. `/etc/localtime` is also checked every 5 minutes (its link, size and
  times), which catches what timedated doesn't announce: no system bus (no systemd, a container), a bus without
  timedated, a link moved by hand. A zone set by `TZ` doesn't change while the app runs, so
  it isn't followed.
- **The clock.** When the wall clock is set (NTP stepping it, the user changing the time) while a frame waits on
  `redrawAt`, every window is built again at once. A clock set while no frame waits on a wall time isn't heard
  (`CLOCK_REALTIME` timers are told only while armed); the next frame simply has the new time.

Either way the next frame of every window has `f.zone_changed` set, and its `now`, `zone` and `today` are the new
ones: work out again what you kept from them (a list's "Today" header, a cached agenda). The date picker and
`w.timeLabel` do this themselves.

In tests, a headless window's `wall_ns` is the wall clock when its clock is 0, and it moves with the clock
(`advance`): 0 by default, 1 January 1970 UTC, a day no test's calendar shows unless it asks. Its `zone_env` is the
environment `ui.run` reads the zone from: none by default, so tests are in UTC on any machine. `setWall(ns)` sets
the wall clock with no awake time passing, as a resume or the user would: a frame waiting on `redrawAt` comes at
once, and hears `zone_changed` if it was waiting when the clock was set. A headless window never connects to the
system bus; `ui.zone_options` points the zone at a tree of your own.

## Typing dates

People type dates the way they say them: "tomorrow", "next fri 3pm", "12 dec", "in 2 weeks". GOV.UK found errors
dropped once month names were accepted, and COGA asks forms to take more than one format.
`zui.time.natural` reads such text against a reference day
([#588](https://github.com/forinda/z-ui/issues/588)):

```zig
const natural = zui.time.natural;

const r = try natural.parse("next fri", .{ .today = f.today() });
// r.date: the Friday of next week; r.written says nothing was typed but the weekday
const here = (zui.time.ZonedDateTime{ .instant = f.now(), .zone = f.zone() }).local();
const t = try natural.parse("12 dec 3pm", .{ .today = here.date, .now = here.time, .allow_time = true });
// t.time: 15:00, t.grain: .minute
```

A `Reading` holds the `date`, a `time` when one was typed (and `allow_time` is set; otherwise text with a time is
refused), its `grain`, which fields were `written` and which were filled in, and `other`, a numeric date's other
reading. What it fails with: `Empty`, `Unreadable`, `TooLong` (past `max_text`, 64 bytes) and `OutOfRange`.

What it reads, in any case, spaces between words or not (`3pm`, `3 pm`):

| Kind | Examples |
|---|---|
| Day words | today, tod, now, tomorrow, tom, yesterday, the day after tomorrow, the day before yesterday |
| Weekdays | friday, fri, this fri, next friday, last fri, on thursday |
| Offsets | in 3 days, in a week, in twelve days, +3d, 3d, 2w, 1mo, 1y, 3 days ago, two weeks ago |
| Periods | next week, last week, next month, next year, end of month (eom), end of week, end of year, mid january |
| Month names | 12 dec, dec 12, 12 December 2027, december 12th, 2027, 12th of december, dec 2027, Friday 11 December 2026 |
| Nth weekdays | 3rd friday jan, 2nd tue of march 2027 |
| Ordinals | the 27th, on the 9th, friday the 13th (which must be a Friday) |
| Numeric dates | 13/02, 13/02/2027, 13.2.2027, 13-2-27, 2027/2/1 |
| ISO 8601 | 2026-12-09, 20261209, 2026-12-09T09:30 |
| Times | 3pm, 3:30 pm, 15:00, at 10, noon, midnight, before or after the date: next fri 3pm, 3pm next fri |

There is no agreed meaning for some of it, so these are zui's rules:

- **"next Friday"** is next week's Friday, as Todoist and chrono read it: said Monday to Thursday, the Friday of
  next week; said Friday to Sunday, the coming one. "this Friday" is this week's and "last Friday" last week's, weeks
  starting on `first_weekday`.
- **What wasn't written** is filled in by `prefer`: `.future` (the default) takes the next one, `.past` the last one,
  `.nearest` the nearer. A bare weekday is never today: on a Wednesday, "wednesday" is next week's. "12 dec" said on
  12 December is today.
- **Numeric dates are day first** and read only when they can't be misread: `13/02` is 13 February, and so is
  `02/13`. `1/2/2027` reads both ways: the reading is 1 February and `other` is 2 January, for a "Did you mean…?".
  An app that knows its order sets `numeric` (`.dmy`, `.mdy`, `.ymd`), and then only that order is read.
- **Two-digit years** are windowed by `prefer`: `.past` reads the last 100 years (`74` is 1974 in 2026, a birth
  date), `.future` 20 years back to 79 ahead (`05` is 2105), `.nearest` 50 back to 49 ahead.
- **"end of month"** is its last day; "next month" and "next week" their first.
- **A weekday before a date** must be that date's: "Saturday 12 December 2026" is read, "Friday 12 December 2026"
  refused; before a numeric date it picks the reading (`sat 1/2/2027` is 2 January).
- **A time alone** is today's, or tomorrow's once it has passed and `prefer` is `.future`. Times are to the minute:
  ISO seconds are dropped.

Because none of this is universal, a reading is shown back before it is kept: the date field below does. The text
is untrusted: at most 64 bytes, read in one pass with a few tokens of lookahead (no regular expressions: chrono's
CVE-2021-23371 was one hanging), nothing allocated, and any bytes give a reading or an error.

## The date picker

The [date and time pickers](/how-it-works/widgets#date-and-time-pickers) hold these values: `w.calendar` and
`w.dateField` a `?zui.time.PlainDate`, `w.timeField` a `zui.time.PlainTime`, and their `.min`, `.max` and `.today`
are `PlainDate`s:

```zig
due: ?zui.time.PlainDate = null,
at: zui.time.PlainTime = .{ .hour = 9, .minute = 30 },

_ = try w.dateField(f, @src(), rect, &app.due, .{ .label = "Due" });
_ = try w.timeField(f, @src(), rect2, &app.at, .{});
```

The date field reads what is typed with `zui.time.natural`, against `.today` (else `f.today()`), its `.prefer`
and `.numeric`, and says what it read, in words, as it is typed: "Friday 18 December 2026" is its description. Built
in a field with the field given as `.field`, that reading is the field's message line, a refusal its error, and a
numeric date that reads two ways gets a link to the other reading:

```zig
var fld = try w.beginField(f, @src(), rect, "Due", .{ .hint = w.date_field_hint });
_ = try w.dateField(f, @src(), fld.control, &app.due, .{ .label = "Due", .field = &fld });
try fld.end();
```

A birth date wants `.prefer = .past`. The value is kept on Enter or when the field is left; until then, text that
isn't a date yet changes nothing said, and is never an error. Without a hint the field has no message line, and the
reading is the description alone.

Without `.today` the calendar rings the frame's `f.today()` and, while it is shown, asks a frame at the next local
midnight, or a minute on if that is sooner, so the ring moves overnight, after a suspend too; an app that knows better (another zone, a fixed day in a screenshot) passes
its own.

The picker keeps to years 1 to 9999, so a year fits its four digits: the calendar's month and year steps stop there,
and a typed date outside them is refused. A time field shows hours and minutes and keeps the value's seconds and
nanoseconds. Its `hour12` is null by default: the desktop's clock, else the language's; `true` or `false` is the app's.

## Limits

- **The ISO calendar only, in English.** No other calendars; names of months and days in other languages come with
  locales ([E31](https://github.com/forinda/z-ui/issues/439)).
- **The system's zone followed on Linux only.** Windows reads the registry's zone once at start, its rules this
  year's for every year, and doesn't follow a change while the app runs; macOS gives UTC until
  [#585](https://github.com/forinda/z-ui/issues/585). A change
  timedated doesn't announce is seen up to 5 minutes late (the frame clock's minutes: not while asleep).
  Connecting to the system bus may hold the first frame back up to half a second when the bus is slow; after that
  nothing waits on it. The zone isn't followed in a headless window or when `TZ` is set, nor a clock set while no
  frame waits on `redrawAt` (the next frame sees the new time, but not `zone_changed`). Zones by name and the list of zones are read from the
  system's tz database, on Linux only.
- **Zones are Temporal's, in part.** Only the offset option `reject` when parsing; no rounding in `until`; a wall time with two transitions within two days of it sees
  only the offsets a day either side; a zone made from a POSIX TZ string writes the string as its annotation,
  which RFC 9557 text can't read back; leap seconds ignored. macOS zones come with its system
  ([#585](https://github.com/forinda/z-ui/issues/585)).
- **Durations aren't balanced, rounded or totalled.** P1M stays a month, 90 minutes stay 90 minutes; there is no
  Temporal `round`, `total` or `relativeTo`, so two durations can't be compared.
- **No `PlainYearMonth` or `PlainMonthDay`**, no `PlainTime.until`, and no checked `PlainTime.from` (a struct
  literal with an hour past 23 isn't refused).
- **`PlainDateTime`'s first instant** is midnight of -271821-04-19, one nanosecond before Temporal's.
- **ISO 8601 as Temporal takes it.** No ordinal dates (`2026-343`), week dates (`2026-W50-3`), hour 24, years of
  fewer than four digits, intervals or repeating intervals, as in Temporal; no offsets with a fraction of a second,
  and no limit on a duration's total beyond each field's type (Temporal caps the time part at 2^53 seconds). `iso.parse`
  returns a zone annotation unresolved; `ZonedDateTime.parse` resolves it against the zone it is given.
- **Formatting is English, by a fixed set of fields.** No other languages, no matching of any field set to the
  nearest pattern, no eras, quarters, week numbers, day periods ("in the afternoon") or zone names. The desktop's 12- or 24-hour
  setting is GNOME's alone: KDE keeps it in the locale, read with
  [#440](https://github.com/forinda/z-ui/issues/440).
- **Relative time is English, to the minute.** No seconds, no "about" or "almost" (CLDR has no words for them),
  no narrow forms ("5m" reads as five metres), plurals English's one and other only
  ([#441](https://github.com/forinda/z-ui/issues/441)).
- **Ranges and durations are English.** No parts of a range (`formatRangeToParts`), no "and" before a duration's
  last unit ("1 hour and 30 minutes"), no digit grouping ("1000 hours"); English's plurals only
  ([#441](https://github.com/forinda/z-ui/issues/441)).
- **Typed dates are English, and a date with an optional time.** No ranges ("3 to 5 dec"), recurrence ("every
  monday"), durations as values, zones, seconds, or dates found inside a sentence; hours and minutes aren't offsets
  ("in 2 hours"), a month alone ("december") isn't a date, and a weekday before a date is only checked, not searched
  for ("friday the 13th" is the next 13th, refused unless it is a Friday). A numeric date's other reading shares the field's
  one message line, so a narrow field cuts it.
- **No year of months side by side** (Python's `prcal`) and no weekends or working days, which depend on the
  country (E31).
