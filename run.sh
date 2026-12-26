#!/bin/sh
# Runs irk once from a temporary folder, then removes it. Nothing is installed.
#   curl -fsSL https://raw.githubusercontent.com/Pallepadehat/irk/main/run.sh | sh
set -eu

fail() {
    echo "irk: $1" >&2
    exit 1
}

# Wrapped in a function so a partial download can't run half a script.
main() {
    [ "$(uname -s)" = Darwin ] || fail "this only works on macOS"
    [ "$(sw_vers -productVersion | cut -d. -f1)" -ge 13 ] || fail "macOS 13 or later is required"

    # Look up the release once, so both files come from the same one.
    repo=https://github.com/Pallepadehat/irk
    latest=$(curl -fsSLI -o /dev/null -w '%{url_effective}' "$repo/releases/latest") || fail "download failed"
    url=$repo/releases/download/${latest##*/}
    dir=$(mktemp -d)
    trap 'rm -rf "$dir"' EXIT
    trap 'exit 130' INT
    trap 'exit 143' TERM HUP

    curl -fsSL "$url/irk" -o "$dir/irk" || fail "download failed"
    curl -fsSL "$url/irk.sha256" -o "$dir/irk.sha256" || fail "download failed"
    (cd "$dir" && shasum -a 256 -c irk.sha256 >/dev/null 2>&1) || fail "checksum mismatch"
    chmod +x "$dir/irk"
    "$dir/irk" "$@"
}

main "$@"
