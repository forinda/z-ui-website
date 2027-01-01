---
title: "Media"
description: "zui's widgets for pictures and documents: picture, imageView, pdfView and preview, from an asset by name or decoded media."
group: "Widgets"
order: 6
---

# Media

Pictures and documents, from an [asset](/guide/images-files-and-assets) by name or from media the app decoded itself.

```zig
ui.picture("logo").set(.label, "Acme Notes").set(.width, .fixed(64)).set(.height, .fixed(64)),
ui.imageView("photo").set(.label, "photo.jpg"),
ui.pdfView("report", .pdf).set(.label, "report.pdf"),
ui.preview("file", .preview).set(.label, "Preview"),
```

![A small picture of a dusk sky over hills; the same picture in an image view; a preview's empty state reading "Can't Preview This File" with "JPEG image, 2.3 MB" under it](/reference/widgets-media.png)

| Builder | Widget | Shows |
|---|---|---|
| `picture(what)` | `image`, `animation` | An image, an animation playing, an SVG drawn sharp, or one page of a PDF, fitted in its rect. Its fit size is the media's. |
| `imageView(what)` | `imageView` | A picture to look at closely: the wheel zooms about the pointer, a drag pans, + and - zoom, 0 fits, 1 is 100 %. Pixels show as squares with a grid from 8×. |
| `pdfView(what, .bind)` | `pdfView` | A PDF's pages one under another. The wheel and scrollbars scroll; Ctrl+= and Ctrl+- zoom; Ctrl+0 fits; text selects and copies. Pages are read off the frame's thread. |
| `preview(what, .bind)` | `preview` | Whatever the asset turned out to be: an image, animation or SVG in an image view, a PDF, XPS, DjVu or PostScript document in a PDF view, else a quiet empty state. |

`what` is an asset's name (`f.asset`) or a `*const zui.media.Media`. `pdfView` binds a `?zui.widgets.PdfView` field
and `preview` a `?zui.widgets.Preview` field, made with `App.gpa`.

## Options

| Option | What it does |
|---|---|
| `label` | What it shows, for screen readers. A picture without one is decoration and has no node. |
| `fit` | `picture`: `contain` (the default), `cover` or `fill`. |
| `page` | `picture` of a PDF: the page drawn, from 0. |
| `fallback` | `picture`: the icon drawn when the media failed to load. |
| `grid_from`, `max_zoom` | `imageView`: the zoom where pixels show as a grid (8), and the most it zooms (32). |
| `request` | `imageView`: the app's own zoom command this frame (`zoom_in`, `zoom_out`, `fit`, `actual_size`), done as its keys are; its result's `bounds` is where the image was drawn. |
| `find`, `match_case`, `whole_word` | `pdfView`: text marked on the pages, found through the whole document. |
| `file_type`, `file_size` | `preview`: shown in words under the empty state ("JPEG image, 2.3 MB"). |
| `key` | As every widget's. |

## While it loads, and when it fails

An asset decodes off the frame's thread. While it loads, a picture draws nothing and its node is busy; a preview
shows a spinner. When it fails, a picture draws its `fallback` icon and its node describes the reason; a preview shows
"Can't Preview This File". `Assets.Failure` says why in words: `{f}` formats it ("This JPEG can't be read: it uses a
feature that isn't supported.").

## How it combines

A preview keeps one Tab stop as it changes from one kind of viewer to the next. A PDF view and a
[find bar](/how-it-works/widgets) work together: pass the bar's query as `find`, and the view's `Result.count` is
the bar's count.

## Limits

- `pdfView` selects text on one page at a time and has no caret navigation.
- A `picture` of a PDF reads its page every frame it's drawn; use `pdfView` for documents.
- No video.
