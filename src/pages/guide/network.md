---
title: "Network"
description: "HTTP requests and downloads from frames: f.fetch and f.download on a worker, the answer in a later frame, timeouts and limits on by default, cancel by id."
group: "Start"
order: 9
---

# Network

An app that fetches something (an update check, a file list, a token) can't do it on the frame thread: the window
would freeze until the server answers. `f.fetch` runs the request off the frame thread and hands the answer to a
later frame, the way `f.openUri`'s answer comes in `f.opened`. Underneath is Zig's `std.http.Client`: HTTP/1.1, TLS
1.2 and 1.3, and the system's certificates (nothing bundled).

## A request and its answer

`f.fetch` returns an id at once. When the server has answered, the loop wakes and a later frame's `f.fetched` has
the answer with that id:

```zig
const App = struct {
    request: ?u32 = null,
    status: []const u8 = "",

    fn build(app: *App, f: *zui.Ui.Frame) !void {
        if (app.request == null) app.request = try f.fetch(.{ .url = "https://example.org/version.json" });
        for (f.fetched) |got| if (got.id == app.request) {
            if (got.result) |r| {
                // r.status, r.headers, r.body: in the frame's arena, copy what you keep.
                app.status = if (r.ok()) "up to date" else "the server said no";
            } else |err| switch (err) {
                error.Timeout => app.status = "the server didn't answer",
                else => app.status = "offline",
            }
        };
    }
};
```

- **A status is an answer, not an error.** A 404 or a 500 comes as a `Response`, as in the browser's `fetch`;
  `r.ok()` is true for 200 to 299. Errors are what kept an answer from coming: `Network`, `Tls`, `Timeout`,
  `TooLarge`, `Cancelled`, `TooManyRedirects` and `BadResponse` (a server that doesn't speak HTTP as zui reads it).
- **Every id is answered once**, a cancelled one too.
- **The body is decompressed** (gzip, deflate) and in the frame's arena, like the headers and the final URL.
- **A frame that hears answers is built twice**, as for input, so what it changes shows in the same frame.
- **Requests run on the `Io` given to `run`**, and end with it: those still going when `run` returns are answered
  `Cancelled` (heard in the next `run`'s first frame). An app that wants them to outlive `run` sets `ui.net.io` to
  an `Io` of its own first.

The request is copied: `url`, `method`, `headers` and `body` can be the frame's own memory. A request zui can't send
safely is refused at once with nothing sent: a URL that isn't absolute `http` or `https`, a header with a line break
in it, a body on a GET.

## Timeouts and limits

Both are on by default, as in [httpx](https://www.python-httpx.org/advanced/timeouts/), because a request without
them can hang or fill memory when a server misbehaves:

| Setting | Default | What it bounds |
|---|---|---|
| `timeouts.connect_ms` | 5 s | the name lookup, connecting, the TLS handshake (again for each redirect) |
| `timeouts.idle_ms` | 5 s | silence once the request is sent: waiting for the head, then between parts of the body |
| `timeouts.total_ms` | 5 min | the whole request |
| `limits.head_bytes` | 16 KiB | the status line and headers (at most 64 KiB) |
| `limits.body_bytes` | 16 MiB | the body, as decompressed: a gzip bomb stops here |
| `limits.redirects` | 5 | redirects followed; 0 makes a redirect the answer |

```zig
_ = try f.fetch(.{
    .url = url,
    .timeouts = .{ .idle_ms = 30_000, .total_ms = null }, // null turns one off
    .limits = .{ .body_bytes = 64 * 1024 * 1024 },
});
```

Timeouts count on the frame clock (`f.time_ms`), so a test on the headless window steps through them without
waiting.

## Cancelling

`f.cancel(id)` ends a request, its body too. A later frame hears it as `error.Cancelled`, even when the answer had
already come and wasn't heard yet. This is the only way to stop one; there is no second mechanism.

## Headers and redirects

Headers are sent as given. `User-Agent`, `Accept-Encoding` and `Content-Type` replace the defaults (std's
`zig/<version> (std.http)`, `gzip, deflate`); `Host`, `Connection`, `Content-Length` and `Transfer-Encoding` are zui's
to send. Redirects are followed by zui: a 303 (after anything but HEAD), and a 301 or 302 after a POST, become a GET
without the body or any `Content-*` header, as browsers do; a 301 or 302 after another method, and a 307 or 308, send
the same request again, body and all. A `Location` with spaces or control characters is a bad response. A scheme is
read in any case (`HTTPS://` is `https://`).

Once a redirect leaves the request's [origin](https://www.rfc-editor.org/rfc/rfc6454) (its scheme, host and port),
`Authorization`, `Cookie` and `Proxy-Authorization` are dropped, as the
[fetch standard](https://fetch.spec.whatwg.org/#http-redirect-fetch) drops `Authorization`. URLs and headers are
never logged: they carry tokens.

## Downloading a file

`f.download(url, path, opts)` sends a GET whose body goes to a file rather than memory. It returns an id at once; the
body is written to `path.part`, synced, checked and renamed to `path`, replacing what was there, so a crash leaves the
old file or the new one, never half of one. While it runs, each frame has its progress; when it ends, a later frame's
`f.downloaded` has the answer:

```zig
fn build(app: *App, f: *zui.Frame) !void {
    for (f.downloaded) |got| if (got.id == app.download) {
        app.download = 0;
        const saved = got.result catch |err| return app.failed(err);
        if (saved.ok()) app.done(saved.size) else app.failed(error.Status); // saved.status: a 404, say
    };
    if (app.download != 0) {
        // null while the size isn't known: an indeterminate bar.
        const fraction = if (f.progressOf(app.download)) |p| p.fraction() else null;
        try zui.widgets.progress(f, bar_rect, fraction, .{ .label = "Downloading" });
    } else if (try zui.widgets.button(f, @src(), button_rect, "Download", .{})) {
        app.download = try f.download("https://example.com/big.iso", "big.iso", .{
            .sha256 = try hexSha256("9f86d08188...b0f00a08"),
            .resumable = true,
        });
    }
}

fn hexSha256(hex: []const u8) ![32]u8 {
    var out: [32]u8 = undefined;
    _ = try std.fmt.hexToBytes(&out, hex);
    return out;
}
```

- **Progress** (`f.progressOf(id)`: `received`, `total`, `fraction()`) is read as the frame begins; a frame is asked
  every 100 ms (`zui.net.progress_ms`) while a download moves or its total comes, to every window. `total` is null when the server
  didn't say: draw an indeterminate bar and show `received` in a label of its own, rounded so it changes rarely.
- **Say when it ends.** A bar that goes away tells a screen reader nothing: show a `Toasts` message when the file is
  in place and an `infoBar` (`.err`) when it failed, and give a Cancel button (`f.cancel(id)`). A cancel leaves the
  file at `path` as it was, unless the download had already begun putting its file in place (synced, then renamed):
  that one goes on and is answered as it ends.
- **Statuses are answers.** A 2xx with a body puts the file in place (`Saved.ok`); any other status (a 204 too) writes
  nothing.
- **A checksum** (`sha256`) is checked before the rename: another gives `error.Checksum`, and nothing is put in place.
- **Resuming.** With `resumable`, a download that fails or is cancelled keeps its `.part`, and the next download to
  the same path asks for the rest (`Range`, with a strong validator in `If-Range`: the file's ETag, or its
  Last-Modified only when the response's `Date` is a minute or more later, as RFC 9110 §8.8.2.2 allows; without one
  it starts over). The range is asked only of the URL the part came from after redirects: a redirect to another
  target downloads the whole file. Only a 206 for exactly that range, up to the file's known end, is appended, and
  the part is hashed again; a 200 (the file changed) starts over. A resumed transfer that is cut short or cancelled
  keeps what came; one whose range doesn't fit is dropped back to the part as it was. Cancelling a resumable
  download pauses it; to drop it, download again without `resumable` or delete `path.part`.
- **Errors**: those of requests, plus `File` (the file couldn't be created, written, synced or renamed: no such folder,
  no permission, a full disk) and `Checksum`. A path that isn't one is `InvalidPath`; a download whose path or
  `.part` another download in flight writes is `PathInUse` (`./f` and `f` are the same path; a relative path and its
  absolute one, or a link, are not told apart).
- **Defaults.** No total timeout (a big file takes its time; quiet for 5 s still ends it) and a 4 GiB limit on the
  file; `Accept-Encoding: identity`, and what a server compresses anyway is saved as sent, as curl does.

## The app's allocator

Requests allocate from other threads, so `Ui`'s allocator must be thread-safe once `f.fetch` is used. std's
`DebugAllocator` (by default), `smp_allocator` and `page_allocator` are.

## Limits

- **No retries.** A failed request is answered once; retrying is the app's call. An opt-in for idempotent requests
  (GET, HEAD, PUT, DELETE) after a network error, honouring `Retry-After`, may come.
- **A connection per request**, closed after it: no keep-alive yet.
- **The idle timeout is loose**: progress is seen at each turn of the frame loop, so a request may sit quiet a little
  past `idle_ms`, and a head counts as one wait however slowly it comes.
- **HTTP/1.1 only**, no HTTP/2 or 3; no zstd (not offered to servers).
- **No proxies** (`http_proxy`), no cookie jar: send `Cookie` yourself.
- **A request's body is in memory**; large files go to disk with `f.download`.
- **Resuming is Linux only**: what a part resumes with is kept in an extended attribute (`user.zui.resume`); other
  systems, and filesystems without user extended attributes, start over. Only IMF-fixdate dates are read, so a
  Last-Modified in an older form never resumes.
- **A 416** on resume downloads the file again rather than finishing a part that was already whole.
- **The folder isn't synced** after the rename: a crash right after it may bring back the old file.
- **With libc linked**, a name lookup can't be interrupted: a cancelled or timed-out request is answered when the
  lookup returns.
- Answers go to the main window's frames.
