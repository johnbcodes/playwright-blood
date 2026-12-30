# playwright-blood

Drive Chromium, Firefox and WebKit from [Blood](https://blood-lang.org), through [Playwright](https://playwright.dev)'s own driver.

This was inspired by Paul Adamson's [playwright-rust](https://github.com/padamson/playwright-rust), and works the same way: it starts Playwright's Node.js driver and talks to it over pipes. The code and the API were written for Blood. It is not a Microsoft project.

> [!WARNING]
> This is new, and covers only a part of Playwright: see [what is missing](#what-is-missing). It is written for Blood 0.0.28 and driver 1.66.1, and has only been tested on Linux (x86-64) with Chromium.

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

## Dialogs, requests and events

There are no callbacks. Rules say beforehand how to answer, and a log tells afterwards what happened:

```blood
page.watch(mut pw)?
page.answer_dialogs(mut pw, .Accept)?
page.route(mut pw, "**/api/*", .Fulfill { status: 200, content_type: "application/json", body: "[]" })?
page.goto(mut pw, "https://example.com")?
for event in page.take_events(mut pw) { dbg(event.clone()) }
```

## Running it

You need Blood 0.0.28, Node.js and npm. `dev/driver.sh` fetches the driver into `dist/driver`:

```sh
dev/driver.sh browser                          # Chromium, unless PLAYWRIGHT_CHROMIUM names yours
dev/driver.sh run blood run search.main        # the example
dev/driver.sh run blood test                   # all tests
blood test                                     # live tests pass without doing anything
```

GitHub checks every pull request and every push to `main`: `blood check` and `blood test` on Linux, macOS and Windows, and the live tests and the example with Chromium on Linux.

## What is missing

Frames other than the main one, element handles, the keyboard and mouse by themselves, uploads and downloads, options for contexts (viewport, locale, permissions and so on), cookies and storage state, response bodies, tracing, video, HAR files, WebSockets, workers, the clock, API requests, connecting to a running browser, Android and Electron.

## License

Apache 2.0, like Playwright and playwright-rust. See [LICENSE](LICENSE).
