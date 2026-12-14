# Security Policy

A terminal emulator sees every keystroke, password, and SSH session you type into it. `ghostty-rtl` is built so that you don't have to trust this repository's maintainers any more than you trust upstream Ghostty and the patches you can read yourself.

## What you are trusting

| Component | How it's pinned or verified |
| --- | --- |
| Ghostty source | Cloned from `https://github.com/ghostty-org/ghostty.git` at the exact commit in `build.sh` (`UPSTREAM_COMMIT`) |
| RTL changes | The diffs in [`patches/`](patches/), applied in order. Nothing else modifies Ghostty's source |
| Zig compiler | Official `ziglang.org` tarballs, checked against SHA256 sums copied from `ziglang.org/download/index.json` |
| Build environment | Official Fedora / Ubuntu container images (Linux) and GitHub's hosted macOS runner with Xcode (macOS) |
| CI actions | Every GitHub Action is pinned to a full commit SHA |
| Release files | Built by [`.github/workflows/release.yml`](.github/workflows/release.yml) on GitHub's runners, with public build logs and a `.sha256` file per download |

## Patch rules

Patches must not modify `build.zig.zon`, add URLs, or introduce filesystem, network, process, syscall, `extern`, `asm`, or `@cImport` calls. CI enforces this on every push, and you can check it yourself:

```bash
grep -nE '^\+.*(http://|https://|@cImport|@embedFile|extern |asm |std\.c\.|std\.posix|std\.Io|std\.fs|std\.net|std\.http|std\.process|socket|connect|exec|spawn)' patches/*.patch \
  && echo "UNEXPECTED MATCH" || echo "CLEAN"
```

## Verifying a release

```bash
shasum -a 256 -c <file>.sha256     # macOS
sha256sum -c <file>.sha256         # Linux
```

The workflow run that produced a release is linked from the Actions tab; its logs show the upstream commit, the patch audit, the Zig checksum check, and the test results.

The macOS app is ad-hoc signed, not notarized by Apple: there is no Apple Developer ID behind it. Build it yourself with `./build.sh macos` if you'd rather not run a CI-built binary.

## Supported versions

Only the latest release gets fixes. `ghostty-rtl` tracks one pinned upstream Ghostty commit at a time; security fixes in upstream Ghostty reach `ghostty-rtl` when the pin is bumped.

## Reporting a vulnerability

Please report security issues privately through GitHub: **Security → Report a vulnerability** on this repository. Don't open a public issue.

- Problems in Ghostty itself, not caused by these patches, belong upstream: see [ghostty-org/ghostty's security policy](https://github.com/ghostty-org/ghostty/security).
- You'll get an acknowledgement within a week. Fixed issues are credited in `CHANGELOG.md` unless you ask otherwise.
