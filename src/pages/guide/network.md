---
title: "Network"
description: "HTTP requests and downloads from frames: f.fetch and f.download on a worker, the answer in a later frame, timeouts and limits on by default, cancel by id."
group: "Start"
order: 14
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

### Public servers only

An app fetching a URL that came from untrusted input (a document's `$schema`, a link in a file) sets
`.public_only = true`, so the request can't reach the user's own machine or network
([#1015](https://github.com/forinda/z-ui/issues/1015)):

```zig
_ = try f.fetch(.{ .url = schema_url, .public_only = true });
```

Each hop, redirects too, has its host looked up before connecting; an address that isn't on the internet at large
ends the request `error.RefusedAddress`, never tried again. IPv4's special-purpose blocks are refused (loopback,
private, link-local, shared CGNAT, documentation, benchmarking, multicast, reserved), and IPv6 counts only global
unicast (2000::/3) less Teredo and the documentation ranges; forms that carry an IPv4 address (mapped, NAT64, 6to4)
are judged by it. Elsewhere than on Windows (below), the connection is checked again once made, by the address the system connected it to, before a byte
of the request goes, so a name that answers otherwise the second time (DNS rebinding) gains nothing; such a server
over HTTPS still sees the TLS handshake's first message, never a request, header or credential. Over HTTPS the
handshake comes before that check, so a rebound name whose server has no certificate for the host ends as
`error.Tls`, not `RefusedAddress`. `zui.net.Net.isPublic`
is the check.

On Windows the connection's address can't be read back, so zui doesn't look it up twice: the connection is made to
the address it just checked, the first the lookup gave, while TLS still names the host (its certificate is checked
against the name) ([#1065](https://github.com/forinda/z-ui/issues/1065)). A rebound name has no second answer to
give. That address is tried alone: when it's down the request fails, where elsewhere the next address would be
tried.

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
        const p = f.progressOf(app.download);
        // null while the size isn't known: an indeterminate bar.
        const fraction = if (p) |q| q.fraction() else null;
        const size = if (p) |q| try sizeText(f.arena, q) else "";
        try zui.widgets.progress(f, bar_rect, fraction, .{ .label = "Downloading", .value_text = size });
        try zui.widgets.label(f, size_rect, size, .{}); // the same words, for the eye
    } else if (try zui.widgets.button(f, @src(), button_rect, "Download", .{})) {
        app.download = try f.download("https://example.com/big.iso", "big.iso", .{
            .sha256 = try hexSha256("9f86d08188...b0f00a08"),
            .resumable = true,
        });
    }
}

/// "3.2 MB of 10 MB", or "3.2 MB received" while the size isn't known: to
/// a tenth of a megabyte, so a screen reader isn't told every frame.
fn sizeText(arena: std.mem.Allocator, p: zui.net.Progress) ![]const u8 {
    const got = @as(f64, @floatFromInt(p.received)) / 1e6;
    const total = p.total orelse return std.fmt.allocPrint(arena, "{d:.1} MB received", .{got});
    return std.fmt.allocPrint(arena, "{d:.1} MB of {d:.1} MB", .{ got, @as(f64, @floatFromInt(total)) / 1e6 });
}

fn hexSha256(hex: []const u8) ![32]u8 {
    var out: [32]u8 = undefined;
    _ = try std.fmt.hexToBytes(&out, hex);
    return out;
}
```

- **Progress** (`f.progressOf(id)`: `received`, `total`, `fraction()`) is read as the frame begins; a frame is asked
  every 100 ms (`zui.net.progress_ms`) while a download moves or its total comes, to every window. `total` is null
  when the server didn't say: draw an indeterminate bar. Either way, show `received` in a label beside the bar and give
  the bar the same words as its `value_text` ("3.2 MB of 10 MB", "3.2 MB received"), rounded so they change rarely:
  the label is for the eye, `value_text` puts them on the bar for a screen reader (read in place of a percent). Never
  in the bar's `label`, which names the download.
- **Every fetch has progress too** ([#913](https://github.com/forinda/z-ui/issues/913)): `f.progressOf(id)` works for
  any `f.fetch` id, and `f.transfers` lists every request in flight (`f.downloading`: the downloads among them, `download`
  set). `received` counts the body as the app gets it, decompressed; `total` is the `Content-Length` only when the body
  isn't compressed or chunked (otherwise null: an indeterminate bar). An upload has `sent` and `send_total` (the body's
  length, null without one) and `sentFraction()`: `sent` is what the system took, not what the server has read. Each
  redirect starts the counts over, and a request waiting to be tried again (`retry`) shows 0. A frame is asked every
  `progress_ms` only while bytes move: a quiet request (a long poll, a stalled upload, a paused stream) asks nothing
  until its next byte wakes the loop. zui's own requests (sign-ins, `f.listen`) are never listed.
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

## WebSockets

A chat, a live dashboard, a collaborative editor: a connection both ends write to. `f.socket` opens one off the
frame thread and gives its id at once:

```zig
const id = try f.socket(.{ .url = "wss://example.com/live", .protocols = &.{"chat.v1"} });
```

What happens comes in later frames' `f.socket_events`, each socket's oldest first. Like fetches' answers, they
come to the main window's frames (once it's closed, the first window still open), whichever window opened the
socket:

```zig
for (f.socket_events) |e| switch (e.kind) {
    .open => app.connected = true, // e.protocol: the server's pick
    .text, .binary => try app.receive(e.data), // the frame's copy: keep what you need
    .closed => app.connected = false, // e.code and e.data: the server's close; e.err: why, if not clean
};
```

`f.sendSocket(id, .text, bytes)` sends a message once it's open (text must be UTF-8; `error.TooLarge` past
`max_message`, or when what's still queued to go out and the message would pass `max_unread`);
`f.closeSocket(id, 1000, "bye")` closes it, waiting `close_ms` for the server's close. `closed` is a socket's last
event: then it's gone.

zui does the protocol ([RFC 6455](https://www.rfc-editor.org/rfc/rfc6455)) itself on `std.http.Client`'s
connection: the handshake (a fresh key, the server's accept checked, a subprotocol only one asked for), masked
frames, pings answered, fragmented messages put together, the server's close echoed. A server breaking the protocol
is closed with the code that says so. Limits on by default: `max_message` (bigger closes with 1009), `max_unread`
(messages waiting for frames, past it reading pauses; and bytes waiting to go out), `connect_ms`. No extensions (no compression) and no
reconnection: a dropped socket is the app's to open again.

## Signing in

`f.signIn` signs in to a service the one safe way for a desktop app (RFC 8252): in the system browser, never a web
view, with PKCE (S256) and a random `state` every time. zui opens the browser, catches the redirect and hands the
app the code; the app exchanges it for tokens with `f.fetch`, as the token endpoint is the app's business.

```zig
const sign_in_opts: zui.Ui.SignInOptions = .{
    .url = "https://github.com/login/oauth/authorize",
    .client_id = "Iv1.0123456789abcdef",
    .scope = "read:user",
    .flow = .{ .loopback = "/callback" }, // the default is "/"; no `.` or `..` segments
};

// In build:
if (w.button(f, rect, "Sign in", .{}).clicked) app.sign_in = try f.signIn(sign_in_opts);
for (f.signed_in) |s| if (s.id == app.sign_in) {
    const code = (s.result catch |e| return app.failed(e)).code; // Denied, Timeout, BrowserFailed...
    app.token_req = try f.fetch(.{
        .url = "https://github.com/login/oauth/access_token",
        .method = .POST,
        .headers = &.{
            .{ .name = "Accept", .value = "application/json" },
            .{ .name = "Content-Type", .value = "application/x-www-form-urlencoded" },
        },
        .body = try code.exchangeBody(f.arena, sign_in_opts.client_id),
    });
};
```

The redirect comes back one of three ways, in VS Code's order:

- **Loopback** (the default): zui listens on `127.0.0.1` on a free port and sends
  `http://127.0.0.1:<port>/callback` as the redirect URI (register `http://127.0.0.1/callback` with the service; RFC
  8252 says any port must match). It answers the one request with the right path and `state` with a page saying to
  go back to the app, then closes. A request with another `state`, another path or another method gets a 400, 404
  or 405 and the listener keeps waiting, so a stray local request can't end a sign-in. Connections are read at once
  (up to 8), so one that sends nothing holds only itself, and is dropped after 10 s.
- **A scheme of the app's** (`.flow = .{ .scheme = "com.example.App:/callback" }`), when a service wants one: the
  scheme must be declared ([URL schemes](/how-it-works/dbus#url-schemes)); the desktop hands the URI to the running
  app and zui takes it out of `f.activations`. Several sign-ins may share the redirect: the URI ends the one whose
  `state` it carries. Any app can claim a scheme, so a URI whose `state` isn't pending is dropped, and so is one for
  a sign-in that already ended. The scheme redirect may be at most 3 KiB: the desktop hands over URIs of up to 4 KiB,
  and the rest is kept for the callback's query.
- **The device grant** (`.flow = .{ .device = .{ .token_url = "https://github.com/login/oauth/access_token" } }`,
  `.url` the device authorization endpoint), when no browser can come back to this machine. Show the code:

  ```zig
  if (f.signInOf(app.sign_in)) |p| if (p.device) |d| {
      // A selectable label with d.user_code, and a button opening d.verification_uri (f.openUri);
      // a status node, so screen readers hear the code when it comes.
  };
  ```

  zui polls the token endpoint at the interval it asks, never sooner (5 s when it gives none, 5 s more after each
  `slow_down`), and ends with the token
  response's body (`.token`, only from a 2xx answer), which the app reads with `std.json`. Once the code is shown,
  the sign-in lasts as long as the code (`expires_in`), not `timeout_ms`.

Endpoints must be `https` (`http` only to the loopback addresses `127.0.0.1` and `[::1]`, for tests: not the name
`localhost`, which may resolve elsewhere), with no user info or fragment, and their query may not name a field zui
writes (`client_id`, `state`, ...) or one of `.params`. `.params` are at most 32, each name once. A redirect
with an empty `code` or `state` is refused; its field names are read percent-decoded. Pending sign-ins end with
`Timeout` after `timeout_ms` (5 minutes), and a device code with `Expired` when it expires, even when an answer came
just after and the frame that would hear it was late;
`f.cancelSignIn(id)` ends one with `Cancelled`; so does `run` returning, as for requests (unless the app set
`ui.sign_in.io` itself). A code flow needs the OpenURI portal (`ui.connectDesktop`), else
`NoPortal`; the browser failing to open ends it with `BrowserFailed`. Codes, verifiers, states and tokens are never
logged: don't log them either.

## Keeping a token

A token belongs in the desktop's keyring (GNOME Keyring, KWallet, KeePassXC: the Secret Service API), never in a
settings file anything reading the user's files could take. `f.storeSecret`, `f.lookUpSecret` and `f.deleteSecret`
file a secret under the app's id and an account, and answer in a later frame's `f.secrets`:

```zig
const key: zui.secrets.Key = .{ .app_id = "com.example.App", .account = user };
// after signing in: keep the token
app.store = try f.storeSecret(key, token, "Example token");
// at startup: find it again
app.look_up = try f.lookUpSecret(key);
// signing out
_ = try f.deleteSecret(key);

for (f.secrets) |a| if (a.id == app.look_up) {
    if (a.result) |found| {
        if (found) |t| app.token = try app.gpa.dupe(u8, t) // copy: zeroed after this frame
        else app.signed_out = true; // nothing stored
    } else |e| switch (e) {
        error.NoKeyring => app.warn_not_kept = true, // say the token isn't kept; never write it to a file
        error.Dismissed => app.offer_retry = true, // the user closed the unlock prompt
        else => app.failed = true,
    }
};
```

- A locked keyring is unlocked through the desktop's own prompt; `Dismissed` when the user says no, `Locked` if it
  stays locked. The prompt shows only once the bus has agreed to tell zui how it ends: if it refuses, the op ends
  `Failed` with no prompt. The keyring that opened the op leaving the bus while its prompt shows ends it `NoKeyring`;
  another keyring taking over the name meanwhile doesn't, and every call of an op goes to the keyring that opened it.
- A look-up's bytes are the frame's only: zui zeroes and frees them when the next frame begins (a rebuild of the
  same frame too). Copy what you keep and zero the copy when done with it (`std.crypto.secureZero`).
- Items carry libsecret's attributes, `xdg:schema` (the app id) and `account`, so
  `secret-tool lookup xdg:schema com.example.App account alice` finds them.
- No keyring service, or no desktop connection (`ui.connectDesktop`), is `NoKeyring`: nothing is kept anywhere else.
- Ops run one at a time in the order asked (up to 16 waiting, then `Busy`). Secrets are never logged: don't log them
  either.

## A session

`zui.Session` puts the sign-in, the token endpoint and the keyring together and says where the sign-in is, for
screens to read: signed out, restoring, signing in, signed in, refreshing, expired.

```zig
app.session = zui.Session.init(gpa, .{
    .token_url = "https://auth.example.com/token",
    .client_id = "com.example.App",
    .key = .{ .app_id = "com.example.App", .account = "default" },
});
ui.session = &app.session; // screens read f.session

// at startup
app.session.restore(f);
// the sign-in button
try app.session.signIn(f, .{ .url = "https://auth.example.com/authorize", .client_id = "com.example.App" });
// every frame of the main window
try app.session.update(f);
if (app.session.accessToken()) |t| { ... } // send it as "Bearer"
```

- A code grant is exchanged at `token_url` for the app; a device grant's token response is taken as it is.
- A token with a refresh token is refreshed a minute before it expires (`refresh_margin_s`), the frame asked for
  on the wall clock (through a suspend). A refresh the server refuses (an OAuth error, a non-2xx: revoked) signs out
  and deletes the keyring's copy; one that can't reach the server keeps the token while it lasts, then `expired`,
  and tries again after `retry_s`. `failure` says which.
- The token endpoint must be `https` (or `http` to this machine), and a redirect from it isn't followed: it would
  carry the code or refresh token elsewhere.
- The token is kept in the keyring as JSON (`access_token`, `refresh_token`, `expires_at`, `account`), restored at
  start; one that doesn't read is deleted. Without a keyring the session lives in memory (`keyring_failed`).
- `signOut` drops the token, drops answers still on their way and deletes the keyring's copy. A new sign-in never
  keeps an old refresh token, and drops a request the old one had on its way.
- A keyring store or delete that doesn't go through (locked, dismissed) is asked again after `retry_s`, doubling to
  an hour; `signOutIncomplete()` says a sign-out's delete is still owed (tell the user the token may still be kept;
  it stays owed with no keyring running, as an earlier run may have left a copy), and `restore` waits for it.

## The app's allocator

Requests allocate from other threads, so `Ui`'s allocator must be thread-safe once `f.fetch` is used. std's
`DebugAllocator` (by default), `smp_allocator` and `page_allocator` are.

## Limits

- **Retries are opt-in** (`Request.retry`: attempts, `base_ms`, `max_ms`): a connection that couldn't be made or
  broke before an answer, a 408, 429 or 5xx is tried again, only for GET, HEAD, PUT, DELETE, OPTIONS or a request with an
  `Idempotency-Key`, never a stream; the wait doubles from `base_ms` to `max_ms`, jittered, or follows `Retry-After`.
  Without it a failed request is answered once.
- **No total for a compressed fetch body**: `f.fetch` progress counts what the app gets, decompressed, so a gzip
  body's bar is indeterminate. A download saves the body as sent, so its total is the `Content-Length` when the
  server sends one.
- **A connection per request**, closed after it: no keep-alive yet.
- **The idle timeout is loose**: progress is seen at each turn of the frame loop, so a request may sit quiet a little
  past `idle_ms`, and a head counts as one wait however slowly it comes.
- **HTTP/1.1 only**, no HTTP/2 or 3; no zstd (not offered to servers). HTTP/2's pieces are built and tested
  without I/O (`zui.net.hpack`, RFC 7541; `zui.net.h2`, RFC 9113's client connection), but not used yet: std's TLS
  can't negotiate ALPN `h2`.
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
- **Session**: one account; sign-out doesn't call a revocation endpoint (RFC 7009); no ID token read.
- **Sign-in**: no retries (a device poll that fails on the network ends the sign-in); no OpenID Connect (`nonce`,
  `id_token`) or RFC 9207 `iss` checks; the loopback listener is IPv4 only; after a loopback redirect the window
  isn't raised (the browser gives no activation token); the browser's page is in English; a scheme sign-in's portal
  answers and redirects go to the main window's frames.
- **Secrets**: the Secret Service only; the Secret portal isn't used yet, so a Flatpak without
  `--talk-name=org.freedesktop.secrets` gets `NoKeyring`. The session is "plain": the secret crosses the session bus
  in clear (only the same user can read it there). A keyring without a default collection is `NoKeyring`. A store goes to the default collection; with the same key in another collection too (KeePassXC with several
  databases), a look-up may read that one. An op
  waits as long as the keyring or its prompt does: no timeout, no cancel. The prompt isn't tied to the app's window.
  Copies left in buffers that grew aren't zeroed, and memory isn't kept from swap.
