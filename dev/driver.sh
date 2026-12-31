#!/bin/sh
# Playwright's driver, in dist/driver, where Git does not see it.
#
#   dev/driver.sh get            fetch it
#   dev/driver.sh browser        fetch the browser that belongs to it, which PLAYWRIGHT_BROWSER names:
#                                chromium (without it), firefox or webkit. With --with-deps, install
#                                the libraries of the system that it needs, as root.
#   dev/driver.sh run COMMAND    run COMMAND with PLAYWRIGHT_DRIVER set, such as `blood test --tag live`
#
# With PLAYWRIGHT_CHROMIUM set to a browser of yours, `browser` is not needed.
set -eu
version=1.66.1
cd "$(dirname "$0")/.."
dir=$PWD/dist/driver
cli=$dir/node_modules/playwright-core/cli.js

get() {
    if [ -f "$cli" ] && grep -q "\"version\": \"$version\"" "$dir/node_modules/playwright-core/package.json"; then return; fi
    mkdir -p "$dir"
    npm install --prefix "$dir" --no-save --no-audit --no-fund --ignore-scripts "playwright-core@$version" >&2
}

case ${1-} in
    get) get ;;
    browser)
        shift; get
        name=${PLAYWRIGHT_BROWSER:-chromium}
        if [ "$name" = chromium ]; then name=chromium-headless-shell; fi
        exec node "$cli" install "$@" "$name" ;;
    run) shift; get; PLAYWRIGHT_DRIVER=$cli exec "$@" ;;
    *) sed -n '2,11s/^# \{0,1\}//p' "$0" >&2; exit 2 ;;
esac
