#!/usr/bin/env bash
# Enforces the patch security boundary (AGENTS.md invariant 4): patches must not
# touch build.zig.zon, add URLs, or add filesystem/network/process/syscall/FFI
# calls. Runs in CI on every push; run it yourself before trusting a patch.
set -euo pipefail

cd "$(dirname "${BASH_SOURCE[0]}")/.."

status=0

risky='^\+.*(http://|https://|@cImport|@embedFile|extern |asm |std\.c\.|std\.posix|std\.Io|std\.fs|std\.net|std\.http|std\.process|socket|connect|exec|spawn)'
if grep -nE "${risky}" patches/*.patch; then
  echo "FAIL: risky API or URL added in patches/ (lines above)" >&2
  status=1
fi

if grep -nE '^\+\+\+ b/build\.zig\.zon' patches/*.patch; then
  echo "FAIL: patches must not modify build.zig.zon" >&2
  status=1
fi

if [[ ${status} -eq 0 ]]; then
  patches=(patches/*.patch)
  echo "CLEAN: ${#patches[@]} patches, no risky APIs, URLs, or build.zig.zon changes"
fi
exit "${status}"
