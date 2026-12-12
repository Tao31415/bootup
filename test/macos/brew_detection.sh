#!/bin/bash
# macOS 专用：brew 探测（本次不运行）
set +e
ROOT="${ROOT:-$(CDPATH= cd -- "$(dirname "$0")/../.." && pwd)}"
. "$ROOT/test/lib/assert.sh"
. "$ROOT/test/lib/coverage.sh"

mark_case mac_brew_path
assert_group mac_brew_path
if command -v brew >/dev/null 2>&1; then
    _pass 'brew on PATH'
else
    _fail 'brew on PATH' 'brew found' 'missing'
fi

mark_case mac_brew_apple_silicon
assert_group mac_brew_apple_silicon
if [ "$(uname -m)" = arm64 ]; then
    assert_file_exists '/opt/homebrew/bin/brew' '/opt/homebrew/bin/brew'
else
    skip mac_brew_apple_silicon 'not arm64'
fi

mark_case mac_brew_intel
assert_group mac_brew_intel
if [ "$(uname -m)" = x86_64 ]; then
    assert_file_exists '/usr/local/bin/brew' '/usr/local/bin/brew'
else
    skip mac_brew_intel 'not x86_64'
fi

assert_summary
