# playwright-blood

Drive Chromium, Firefox and WebKit from [Blood](https://blood-lang.org), through [Playwright](https://playwright.dev)'s own driver.

This was inspired by Paul Adamson's [playwright-rust](https://github.com/padamson/playwright-rust), and works the same way: it starts Playwright's Node.js driver and talks to it over pipes. The code and the API were written for Blood. It is not a Microsoft project.

> [!WARNING]
> This is new, and covers only a part of Playwright: see [what is missing](#what-is-missing). It is written for Blood 0.0.28 and driver 1.66.1, and has been tested with Chromium on Linux (x86-64), macOS (Apple silicon) and Windows (x86-64), and with Firefox and WebKit on Linux.

## Example

```blood
let pw = playwright.start(playwright.Driver { cli: move cli })?
defer pw.stop()
let browser = pw.launch(.Chromium, .{})?
let page = browser.new_page(mut pw)?
page.goto(mut pw, "https://example.com")?
page.get_by_role("link", "more").click(mut pw)?
page.locator("h1").expect_contains(mut pw, "Example")?
```

`cli` is the path of `cli.js` in the npm package `playwright-core`. Everything that talks to the browser takes the `Playwright` it goes through, and one call runs at a time.

Actions and `expect_*` wait for the page, for up to `pw.timeout_ms`. A failed expectation says what it found, and what the driver tried.

## Contexts

A context has its own cookies and storage. Its options say what the browser pretends to be:

```blood
let phone = browser.new_context(mut pw, playwright.ContextOptions {
    viewport: .Some(playwright.Size { width: 390, height: 844 }), mobile: true, touch: true,
    locale: .Some("de-DE"), base_url: .Some("https://example.com"),
})?
phone.add_cookies(mut pw, [playwright.Cookie { name: "theme", value: "dark", domain: "example.com" }])?
let page = phone.new_page(mut pw)?
```

`storage_state` returns the cookies and local storage as JSON. Another context can start from it, which saves logging in again. Whoever has it is logged in too, so keep it out of Git.

Test servers are often behind the browser's own password prompt, or a proxy:

```blood
let staging = browser.new_context(mut pw, playwright.ContextOptions {
    credentials: [playwright.Credentials { username: "ada", password: "secret", origin: .Some("https://staging.example.com") }],
    proxy: .Some(playwright.Proxy { server: "http://127.0.0.1:3128", bypass: ["localhost"] }),
})?
```

Without an `origin`, every site that asks gets the password. `LaunchOptions` also has a `proxy`, for the whole browser.

## Responses

`goto` returns what the server answered. For requests that the page makes by itself, watch it first:

```blood
if page.goto(mut pw, "/")? is .Some(r) { assert r.status == 200 && r.text(mut pw)?.contains("Example") }
page.watch(mut pw)?
let _ = page.evaluate(mut pw, "() => { fetch('/?q=1') }", .Undefined)?
let answer = page.wait_for_response(mut pw, "**/?q=*")?
```

`body`, `text`, `json` and `headers` read a response. Watching again forgets older responses, so do it right before what causes the request.

`wait_for_request` works the same way, and returns what the page sent, even before it is answered:

```blood
page.set_content(mut pw, "<form method=post action='https://example.com/people'><input name=name value=Ada><button>Save</button></form>")?
page.watch(mut pw)?
page.get_by_role("button", "Save").click(mut pw)?
let sent = page.wait_for_request(mut pw, "**/people")?
assert sent.method == "POST" && sent.text()? == "name=Ada"
```

`body` has the bytes, `json` reads them as JSON, and `response.request` returns the request that a response belongs to. If there are files in a body, [the browsers do not always tell all of it](pkg/playwright/request.blood).

## Keyboard and mouse

`click_with`, `double_click` and `drag_to` work on elements, and wait for them. The keyboard and the mouse can also be used by themselves:

```blood
page.locator("#note").click_with(mut pw, .{ button: .Right, modifiers: [.Shift] })?
page.locator("#card").drag_to(mut pw, page.locator("#done"))?
page.press_key(mut pw, "ControlOrMeta+a")?
page.mouse_move(mut pw, .{ x: 20.0, y: 20.0 }, 1)?
page.mouse_down(mut pw, .Left)?
page.mouse_move(mut pw, .{ x: 120.0, y: 80.0 }, 10)?
page.mouse_up(mut pw, .Left)?
```

`area` says where an element is.

## Frames

`frame_locator` finds elements inside an `<iframe>`, and waits for it like for anything else:

```blood
page.set_content(mut pw, "<iframe name=pay srcdoc='<label>Card <input></label>'></iframe>")?
let pay = page.frame_locator("iframe[name=pay]")
pay.get_by_label("Card").fill(mut pw, "4242")?
let host = pay.frame(mut pw)?.evaluate(mut pw, "() => location.href", .Undefined)?
```

`frame` returns the frame itself, which can run JavaScript and go elsewhere. `page.frames` lists all of them.

## New tabs and popups

A link or script can open another page. Watch the page before that happens, then take the new one:

```blood
page.watch(mut pw)?
page.get_by_role("link", "Terms").click(mut pw)?
let terms = page.wait_for_popup(mut pw)?
terms.wait_for_load(mut pw)?
let title = terms.title(mut pw)?
```

It is a page like any other. The rules of the first page do not count for it, but [those of the context](#dialogs-requests-and-events) do.

## Files

`set_files` chooses files by their paths, but no folders, and `set_uploads` takes contents that need no file. For a download, watch the page first:

```blood
page.set_content(mut pw, "<input type=file><a download='a.txt' href='data:text/plain,hello'>Save</a>")?
page.locator("input").set_uploads(mut pw, [playwright.Upload { name: "people.csv", contents: std.bytes.of_str("Ada,36") }])?
page.watch(mut pw)?
page.get_by_text("Save").click(mut pw)?
let file = page.wait_for_download(mut pw)?
file.save_as(mut pw, "dist/a.txt")?
```

Many pages have a button that asks for files instead, and keep the `<input>` to themselves. Catch that, click, and answer:

```blood
page.set_content(mut pw, "<button onclick=\"const i = document.createElement('input'); i.type = 'file'; i.click()\">Import</button>")?
page.watch_file_choosers(mut pw)?
page.get_by_role("button", "Import").click(mut pw)?
page.wait_for_file_chooser(mut pw)?.set_files(mut pw, ["README.md"])?
```

From then on, the browser shows no dialog when this page asks for files, and the page is never told that somebody cancelled one. If it asks many times, `release` each chooser after use, so that the page can forget it.

`contents` returns what is in a download, and `failure` says why it failed. The page or the server chooses its `name`, so look at it before you use it in a path.

## Dialogs, requests and events

There are no callbacks. Rules say beforehand how to answer, and a log tells afterwards what happened. Both are only looked after during calls: while your program does something else, requests that a rule could answer and dialogs wait.

```blood
page.watch(mut pw)?
page.answer_dialogs(mut pw, .Accept)?
page.route(mut pw, "**/api/*", .Fulfill { status: 200, content_type: "application/json", body: "[]" })?
page.goto(mut pw, "https://example.com")?
for event in page.take_events(mut pw) { dbg(event.clone()) }
```

The same rules on a context count for all of its pages, also for popups from their first request on. A page's own rules win over them:

```blood
let context = browser.new_context(mut pw, .{})?
context.answer_dialogs(mut pw, .Accept)?
context.route(mut pw, "**/*.png", .Abort)?
let page = context.new_page(mut pw)?
```

## Writing reliable tests

A browser, its page and your test all run at the same time, and their order is not always the same. So a test can pass many times and then fail on a slow or busy machine. Such "flaky" tests are common in browser testing, whatever the language or library: Playwright's own project runs its browser tests up to three more times in CI when they fail. Most of them can be avoided.

Wait for what you expect, instead of looking once or sleeping:

```blood
page.set_content(mut pw, "<button onclick=\"setTimeout(() => note.textContent = 'Saved', 200)\">Save</button><p id=note></p>")?
page.get_by_role("button", "Save").click(mut pw)?
// `assert page.locator("#note").inner_text(mut pw)? == "Saved"` would look too early.
page.locator("#note").expect_text(mut pw, "Saved")?
```

- `expect_*` functions look again until the page is as expected. `inner_text`, `count`, `is_visible` and others that return something say how it is now.
- Call `watch` before what causes a request, download or popup, not after it.
- Use a server of your own, or [rules](#dialogs-requests-and-events), instead of sites that can be slow or change.
- If a machine is slow, raise `pw.timeout_ms`. Tests that pass don't take longer for it.

If a test still fails now and then, look for the reason before you run it again until it passes: it can be a bug in your page. It can also be one in this library, so please report it if you think so.

## Traces

A trace shows afterwards what a test did, step by step, with pictures of the page and what the network carried. That helps most with tests that only fail on another machine, such as in CI. Record a context, and keep the file only if something went wrong:

```blood
let context = browser.new_context(mut pw, .{})?
let page = context.new_page(mut pw)?
context.start_trace(mut pw, .{ title: .Some("Buying a book") })?
let bought = try {
    page.set_content(mut pw, "<button>Pay</button>")?
    page.get_by_role("button", "Pay").click(mut pw)?
}
if bought is .Err(_) { context.save_trace(mut pw, "dist/trace.zip")? } else { context.discard_trace(mut pw)? }
bought?
```

Open it with `npx playwright@1.66.1 show-trace dist/trace.zip`, or on [trace.playwright.dev](https://trace.playwright.dev). `begin_trace_group` and `end_trace_group` put several steps under one name. The viewer does not show which line of your code made a call.

Whatever was typed, sent and shown can be in the file, also passwords and cookies. Think of that before you upload one from CI, where others may be able to download it.

## Running it

You need Blood 0.0.28, Node.js and npm. `dev/driver.sh` fetches the driver into `dist/driver`:

```sh
dev/driver.sh browser                          # Chromium, unless PLAYWRIGHT_CHROMIUM names yours
dev/driver.sh run blood run search.main        # the example
dev/driver.sh run blood test                   # all tests
blood test                                     # live tests pass without doing anything
```

With `PLAYWRIGHT_BROWSER=firefox` or `webkit`, the first of these fetches that browser, and the live tests use it.

GitHub checks every pull request and every push to `main`: `blood check`, all tests, and the example, with Chromium on Linux, macOS and Windows. The live tests also run with Firefox and WebKit on Linux.

## What is missing

Element handles, touch, uploads of whole folders, changing a context's options later, video, HAR files, WebSockets, workers, the clock, API requests, connecting to a running browser, Android and Electron.

## License

Apache 2.0, like Playwright and playwright-rust. See [LICENSE](LICENSE).
