---
title: "External data"
description: "Connecting a zui app to data it doesn't own, a JSON file or a database through the app's own driver, and keeping its screens in step: reads off the frame thread in a Task, results the frame takes, the source looked at again on the frame clock, writes made whole. zui ships no database drivers."
group: "Start"
order: 25
---

# External data

Apps keep data somewhere zui doesn't own: a JSON file another program edits, a SQLite file, a MySQL or Postgres
server, a server's API. This page shows how an app connects one to its screens and keeps them in step with it.

zui doesn't talk to databases, and won't: it ships no drivers or bindings. The app's own code reads the source, with
whatever library it likes. zui's part is the stitching:

- **Off the frame thread.** A `zui.Task` runs the read (or the write) on a worker, so a slow disk or a slow query
  never freezes the window.
- **Into the screen.** The result is plain data the frame takes; reading the task in the frame builds the window again
  when it finishes.
- **Hearing changes.** The source is looked at again on the frame clock: a file's size and modification time, a
  version the database keeps. Only a change reads it again.

What the app brings: the driver, the queries, the parsing, and the decision of how often to look.

Coming from the web, this is the answer to "where's my store and my data-fetching hook": the store is your `App`, the
hook is a `Task` plus a look at the source each frame. For data from an HTTP server, [`zui.Resource`](/guide/app-state#resource)
already does all of it (fresh and stale, retries, mutations rolled back).

## A JSON file

Shelf is a reading list kept in `books.json`. Another program may edit the file while Shelf runs; Shelf shows what's
there and adds books to it. The whole project is in the site's repository
([code/guides/external-data](https://github.com/forinda/z-ui-website/tree/main/code/guides/external-data)), built and
tested by its CI.

### The data

A book as the file has it, and what a read gives back: the books in an arena of their own, so the frame can take them
whole and free the last ones whole.

<<< @/code/guides/external-data/src/main.zig#data

### Reading off the frame thread

The read is a plain function: it gets a copy of what it needs (`Source`), reads the file, parses it, and returns the
shelf or an error. It runs on a worker, so it touches nothing the frame owns.

<<< @/code/guides/external-data/src/main.zig#read

`std.json` parses into `Book`s directly. `.alloc_always` copies the strings out of the file's bytes, and
`ignore_unknown_fields` lets the file carry more than the app reads.

### Watching the file

Each frame, before the screen is built, `watch` does three things:

1. takes a finished read, if there is one, and frees the shelf it replaces;
2. reads the task's state in the frame (`app.read.get(f)`), so the window is built again when a read finishes;
3. every half second, looks at the file's size and modification time (`zui.Assets.fileStamp`, a `stat`, no read)
   and starts a read when they changed, at the first look, or while the last read failed (a file missing or not
   readable yet).

<<< @/code/guides/external-data/src/main.zig#watch

`f.redrawIn` asks for a frame at the next look (not while a read runs: its end brings a frame), so the app notices a change without input coming. A look costs one
`stat`; a read happens only when the file changed. zui's own live screens and styles
([styles as data](/guide/styles-as-data)) watch their files the same way.

### Writing back

An edit starts from the file as it is now, not from what the screen last showed: another program, or an add not read
back yet, may have changed it. It's read again and parsed as plain JSON (`std.json.Value`), so the fields Shelf
doesn't read stay, the book added to it, and the whole written to a file beside it, then renamed over the real one. A
file that's there but can't be read, or isn't a list, is left alone and the edit fails. A reader, Shelf's next look or
another program, sees the old file or the new one, never half of it. The write's look then reads it back, so what
the screen shows is what's in the file.

<<< @/code/guides/external-data/src/main.zig#write

This write is small and done on the frame thread. A large one goes in a `Task` like the read.

### The screen

The screen shows the shelf the frame took and a line saying where the read is: reading, how many books, or why the
last read or write failed. A file that doesn't parse keeps the last good shelf on screen with the error under the
title.

<<< @/code/guides/external-data/src/main.zig#screen

### Testing it

A test writes the file, runs the app on a headless window, writes the file again as another program would, moves the
window's clock past the next look, and finds the new book in the tree. Then it presses Add Book and reads the file
back.

<<< @/code/guides/external-data/src/main.zig#test

## A database, through the app's driver

The same shape holds for a database. The example below uses a stand-in for a client library, so the site's CI needs
no database; a real app calls its driver (SQLite's C library, a MySQL, MariaDB or Postgres client) in the same
places. Its whole file is
[database.zig](https://github.com/forinda/z-ui-website/blob/main/code/guides/external-data/src/database.zig).

<<< @/code/guides/external-data/src/database.zig#driver

What changes from the JSON file:

- **Linking stays in the app's `build.zig`.** A C library is the app's dependency (`linkSystemLibrary`, or its
  sources added), never zui's. zui works the same in apps that link libc.
- **One connection per worker.** Most client libraries' connections can't be shared between threads. The read opens
  its own on the task's thread and closes it when done; an app with many reads keeps one per worker instead.
- **Bound parameters, always.** Values go through the driver's binding (`?1`, `$1`), never spliced into the SQL text.
- **Copy out of the driver's memory.** A row's text belongs to the driver until the next step (SQLite's
  `sqlite3_column_text` is gone at the next `sqlite3_step`). The read copies every field into its own arena before
  it steps on.
- **Keyset paging.** A long table is read a page at a time by the last id shown (`WHERE id > ? ORDER BY id LIMIT ?`),
  not an `OFFSET` the database counts through each time. A list widget draws only the rows in view either way; fetch
  the next page as the view nears the end.
- **Filter and sort in the query.** A search box or a sort order goes into the SQL (`WHERE title LIKE ?1`, `ORDER BY
  added, id`, still bound parameters), and the page is read again from its start; the keyset is then the sort key
  and the id after it. A new query changes no version, so it's sent with `seen` at 0, which no version is: the read
  then never takes it for the page already shown. Filtering the page already loaded only filters what's shown: rows the page never held are
  missed. When the whole set is loaded, as the JSON file is, filter and sort it in memory with a `zui.Derived`
  ([State and Derived](/guide/app-state#state-and-derived)), worked out again only when the rows or the query
  change.

<<< @/code/guides/external-data/src/database.zig#page

To stay live, the app asks the database a cheap question on a timer: a version a trigger bumps on every write (a
`meta` table with one row), or `PRAGMA data_version` in SQLite, asked on a connection kept open from one look to
the next and used for nothing else (a fresh connection's starts over, and a connection's own writes don't move it,
so the app reads its page again after it writes). Only when it moved is the page
read again. A database
that sends change signals (Postgres's `LISTEN`/`NOTIFY`) can wake the app instead: its socket watched with
`ui.sources.watchFd`, or a worker thread of the app's own calling `ui.post`.

<<< @/code/guides/external-data/src/database.zig#app

## Writes

A write can show at once and be confirmed or taken back, or show a busy state until it's done:

- **Shown at once.** The frame changes the app's data, starts the write in a `Task`, and keeps what it replaced. If
  the write fails, it puts that back and says why. `zui.Resource.mutate` follows these rules for HTTP; an app's own
  source can copy them.
- **Busy until done.** The control that wrote is disabled, or a spinner shows, while the task runs (`status ==
  .running`); the screen changes when the source confirms.
- **Undo.** [`zui.History`](/guide/app-state#undo-and-redo) holds the app's changes as commands, each with its
  `apply` and `revert`: an undo that writes the old value back to the source.

## Rules

- **Never block the frame thread.** Anything that can wait (a disk, a lock, a server) runs in a `Task` or the app's
  own thread.
- **Plain data crosses threads.** A task's result, or a `zui.State`'s value, is data the frame owns once taken:
  nothing that points into a driver's buffers or a connection.
- **Failures are shown, not panics.** A missing file, a malformed one, a refused connection: the last good data stays
  on screen and a line says what went wrong.
- **Bound parameters for SQL**, never text built from input.

## Choosing

| You keep | Use |
|---|---|
| The user's settings, a few values | [`zui.Settings`](/guide/settings) |
| The app's own state between launches | [`zui.Persisted`](/guide/app-state#persisted): a struct in a JSON file, versioned |
| Data from an HTTP API | [`zui.Resource`](/guide/app-state#resource) |
| A file, a database or anything else the app doesn't own | This page's pattern: a `Task`, a look on the frame clock |

## Limits

- **No drivers, by design.** Apps bring their own.
- **Watching is polling.** A file is looked at every half second, not followed through inotify or
  `ReadDirectoryChangesW`; a copy that keeps its size and modification time isn't seen.
- **One read at a time per task.** A second `start` while one runs is refused (`error.Busy`), not queued: start it
  again once the first is done, or keep several tasks.

API: [zui reference](https://forinda.github.io/z-ui/).
