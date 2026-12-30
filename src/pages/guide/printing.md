---
title: "Printing and PDF"
description: "Printing through the desktop's print dialog and exporting PDF files: f.print, pages drawn with f.beginPage, f.printPages, f.exportPdf and f.savePdf."
group: "Start"
order: 18
---

# Printing and PDF

An app prints the way it draws: it builds pages with the same widgets it puts in a window, and zui writes them as a
PDF. On Linux that PDF goes to the desktop's printer through the
[Print portal](https://flatpak.github.io/xdg-desktop-portal/docs/doc-org.freedesktop.portal.Print.html); on Windows
zui draws its pages on the printer Windows' print dialog chose. It can also go into a file the user picks. The widgets example does both: File › Print… (Ctrl+P) and File › Export as PDF…
(Ctrl+Shift+E) put its Code tab on pages.

## Printing

Printing goes in three steps, each answer in a later frame, as a file dialog's is:

```zig
// 1. File › Print…: the desktop's print dialog (GTK's, KDE's, Windows').
app.print_dialog = try f.print(.{ .title = "Print Code" });

// 2. A later frame: what the user chose. Draw the pages at its size and send them.
for (f.print_setups) |p| if (p.id == app.print_dialog) switch (p.result) {
    .prepared => app.print_job = try f.printPages(p.token, "Code", try pages(f, p.page_setup)),
    .cancelled => {},
    .failed => _ = app.toasts.show("Printing failed", .{}),
};

// 3. Later still: how it went.
for (f.printed) |p| if (p.id == app.print_job and p.result == .failed) _ = app.toasts.show("Printing failed", .{});
```

A `PrintSetup` holds the dialog's `token` (so `printPages` prints as chosen there, without asking again), the
printer's `settings`, and the `page_setup`: the paper's size and margins in millimetres, A4 unless the dialog says
otherwise, with `pageSize()` in pixels and `printable()`, the area inside the margins. On Windows zui remembers the
last 8 printers chosen; a token older than those asks again. To open the dialog next time on the same choices, keep
one with `PrintSetup.dupe` and pass it as `PrintOptions.last` (on Linux: Windows' dialog doesn't reopen on them yet).

`printPages` with a null token asks first: the portal's dialog, or Windows'.

### On Windows

The dialog is Windows' own. Its `page_setup` is the printer's paper: its size, its orientation, and as margins the
edges the printer can't reach. Its `settings` are `printer` (the printer's name) and `n-copies`. `printPages` draws
each page at the printer's resolution, up to 300 dpi, and sends it to that printer as an image. The printer applies the
copies the user chose. The dialog offers no page ranges, as zui prints every page.

## Drawing a page

```zig
fn pages(f: *zui.Ui.Frame, setup: zui.portal.print.PageSetup) ![]zui.pdf_writer.Page {
    const size = setup.pageSize(); // pixels at 96 to the inch
    const area = setup.printable();
    var page = try f.beginPage(size.width, size.height);
    errdefer page.cancel();
    try zui.widgets.label(f, .{ .x = area.x, .y = area.y, .w = area.w, .h = 20 }, "Hello, paper", .{});
    return try f.arena.dupe(zui.pdf_writer.Page, &.{try page.end()});
}
```

Between `beginPage` and `PageView.end`, everything drawn goes on the page instead of the window: at scale 1, the
whole page as the client area. A page is paper, so it is drawn in the light theme (high contrast in high contrast),
and motion is cut: nothing animates halfway. Widgets on it take no input, move no focus and leave no Tab stops or
screen-reader nodes behind; their state is the page's own, apart from the window's. Dialogs and toasts built on a
page are drawn on it. One page at a time; `PageView.cancel` gives one up (an `errdefer`), leaving the frame as it
was.

The pages are written by zui's own [PDF writer](https://github.com/forinda/z-ui/blob/main/src/ui/render/pdf_writer.zig):
vector shapes, text as text (the fonts embedded), images compressed, so a printout is sharp and the text of an
exported PDF, or of one printed to a file through the Linux portal, can be selected.

## Exporting a PDF

```zig
// File › Export as PDF…: the save dialog, filtered to PDF.
app.export_dialog = try f.exportPdf(.{ .title = "Export as PDF", .current_name = "code.pdf" });

// A later frame: the path chosen. Write the pages there.
for (f.chosen) |c| if (c.id == app.export_dialog and c.result == .chosen) {
    try f.savePdf(c.paths[0], try pages(f, .{}), .{});
};
```

`exportPdf` is `chooseFile(.save)` with a "PDF" filter first and "Untitled.pdf" suggested unless `current_name`
says otherwise. A name typed without ".pdf" is kept as typed: the user confirmed that name, and the file isn't
saved under one they didn't see.

`savePdf` writes the whole document first, then a temporary file beside the path, synced and renamed over it: a
failure (a full disk, a folder that can't be written) leaves what was there. A file it replaces keeps its permission
bits; a symlink is followed and the file it names replaced, the link kept. It runs on the frame's thread, so a big
document takes a frame. The errors say why (`AccessDenied`, `NoSpaceLeft`, `FileNotFound`...), for a message the
user can act on.

## Errors

- `NoPortal`: no desktop connection (`ui.connectDesktop`), or neither Linux nor Windows. `printPages` also says so where the bus can't
  pass files, before any PDF is written.
- `InvalidOptions`: no pages, or a title that isn't UTF-8.
- `NoIo`: `savePdf` outside `Ui.run`.

## Limits

- Linux through the portal: the dialog is the desktop's (GNOME's, KDE's), and so is what it offers.
- On Windows pages go to the printer as images, not text, so a document printed to a PDF printer there has no text to
  select. `PrintOptions.last` doesn't reopen the dialog on the last printer yet.
- Laying text out across pages is the app's: zui breaks no pages for it. The widgets example cuts long lines rather
  than wrapping them.
- No print preview of zui's own; the desktop's dialog shows its own.
