# Changelog

All notable changes to `ghostty-rtl` are documented in this file.

The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and commits follow [Conventional Commits](https://www.conventionalcommits.org/en/v1.0.0/).

## [Unreleased]

### Fixed
- `.deb` file names use `.` instead of `~` (e.g. `ghostty-rtl_0.2.0-1.ubuntu26.10_amd64.deb`): GitHub Releases rewrites `~`, which broke `sha256sum -c` for the 0.2.0 `.deb` downloads. The package version itself is unchanged (`0.2.0-1~ubuntu26.10`). The 0.2.0 release's `.sha256` files were corrected in place.

## [0.2.0] - 2026-12-14

### Added
- **macOS app, `Ghostty RTL.app`** (universal: Apple Silicon and Intel, macOS 13+). Built natively with Xcode + Zig and the `coretext_harfbuzz` font backend: CoreText finds and draws fonts, HarfBuzz shapes, so the same audited patches drive macOS and Linux. It has its own bundle ID (`com.sahartich.ghostty-rtl`) and name, installs next to stock Ghostty, and has Sparkle's `SUPublicEDKey` removed so it can never auto-update into stock Ghostty. Build with `./build.sh macos`, test with `./build.sh macos-test`.
- **Ubuntu 26.10 builds** (`containers/ubuntu-26.10.Containerfile`). Ubuntu 26.04 LTS isn't supported: it ships blueprint-compiler 0.19, and Ghostty needs 0.20 or newer.
- **Native packages** via `./build.sh package`: `.rpm` for Fedora 44 and `.deb` for Ubuntu 26.10 (x86_64 and aarch64), plus a `.tar.gz` of the same tree, each with a `.sha256`. They install to `/opt/ghostty-rtl` with a `ghostty-rtl` launcher, a **Ghostty RTL** desktop entry and icons, and run under their own GTK application ID (`--class=com.sahartich.ghostty-rtl`), so they don't conflict with the distro's `ghostty` package and both can run at once. Library dependencies come from the binary itself (rpm's automatic requires, `dpkg-shlibdeps`). Verified by installing into fresh Fedora 44 and Ubuntu 26.10 containers, including next to Ubuntu's own `ghostty`.
- **Native Linux builds, no container needed:** `BUILD_MODE=native` (the default) compiles directly on a Fedora 44 or Ubuntu 26.10 host. `./build.sh deps` prints the exact `dnf`/`apt` command for the build dependencies, and `./build.sh deps --install` runs it. Containers are opt-in with `BUILD_MODE=container`, Docker by default or Podman via `CONTAINER_ENGINE=podman`, and work from macOS too (Docker Desktop, OrbStack or Colima).
- **aarch64 Linux** builds and packages (`TARGET_ARCH`, defaults to the host CPU). Zig's version and checksums for both architectures now live in one file, `containers/install-zig.sh`.
- **GitHub Releases from CI.** `.github/workflows/release.yml` builds and tests macOS, Fedora and Ubuntu (x86_64 and aarch64) on GitHub's runners and publishes a release when a `vX.Y.Z` tag is pushed. It checks that the tag matches `VERSION` and `CHANGELOG.md`. `.github/workflows/ci.yml` runs the patch audit, shellcheck and the test suites on all three platforms for every push and pull request. Every Action is pinned to a commit SHA, and Dependabot keeps the pins current.
- `./build.sh check`: linkage, `--version` and `+validate-config` sanity checks for a build.
- `scripts/audit-patches.sh`: the patch security check (invariant 4) as a script, used by CI.
- `SECURITY.md`, `CONTRIBUTING.md`, issue forms for rendering bugs and build problems, and a pull request checklist.

### Fixed
- **Chakma (and similar LTR ligature) rendering regression** in `0001-rtl-bidi.patch`: an LTR-only re-anchoring branch moved some glyphs one cell right where stock Ghostty keeps them in place. Removed, so LTR shaping matches upstream again, along with the patch's "Bengali sentence keeps base clusters anchored" test, which asserted that LTR layout change. The mixed-direction Bengali test, which covers RTL, still runs. The bug was hidden because Linux builders lacked the Chakma font and the test skipped; macOS CI caught it.
- Builder images and `./build.sh deps` now include the Noto Chakma, Javanese, Tai Tham and Tibetan fonts, so those shaping tests run instead of skipping.

### Changed
- README rewritten around installing releases, with per-platform instructions and a build-from-source reference.
- Linux build output moved from `dist/` to `dist/<distro-id>-<arch>/` (e.g. `dist/fedora44-x86_64/bin/ghostty`).
- Builder images are now per distro and architecture: `ghostty-rtl-builder:f44-<arch>` and `ghostty-rtl-builder:ubuntu26.10-<arch>`. The old `ghostty-rtl-builder:f44` image can be removed.
- `Containerfile` moved to `containers/fedora-44.Containerfile`.
- Release builds use `-Dcpu=baseline`, so binaries don't depend on the build machine's CPU features.
- In containers, builds run as root (Ghostty's `os.passwd` test needs a real user), and rootful Docker on Linux hands output back to you with `chown`.

## [0.1.0] - 2026-12-14

### Added
- **Reproducible Fedora 44 container build** (`Containerfile`, `build.sh`): builds official `ghostty-org/ghostty` pinned to commit `ef85c9cad60caa9b4a9f14fc06868b969e2d74d8` (`1.4.1-dev`) using SHA256-verified official Zig `0.17.1` in an ephemeral rootless Podman container with zero host build dependencies.
- **`patches/0001-rtl-bidi.patch`**: audited Linux/HarfBuzz RTL & UAX #9 BiDi patch derived from Ghostty PR `#15386` (vendored pure-Zig MIT `itijah`, HarfBuzz RTL directional shaping, visual↔logical cell mapping in `renderer/generic.zig`, vertical box-drawing pane border isolation, `bidi-direction = auto | ltr`). Stripped unused `pkg/itijah/src/test/*` and macOS `coretext.zig`; verified zero `build.zig.zon`, filesystem, network, process, syscall, or `@cImport` calls.
- **`patches/0002-rtl-auto-align.patch`**: automatic right-alignment for RTL-base rows and bordered TUI panes in `src/font/shaper/run.zig`, preserving symmetric indent/pane margins, skipping shaping of empty padding runs, and placing the typing cursor immediately to the left of the last RTL character while leaving LTR-base rows and `bidi-direction = ltr` left-aligned.
- **`patches/0003-hebrew-tui-tests.patch`**: Linux/HarfBuzz Hebrew TUI regression tests in `src/font/shaper/harfbuzz.zig` covering trailing punctuation placement, mixed Hebrew/English token direction, pinned vertical box borders, parentheses and mid-word inverse SGR styling, symmetric margins, cursor placement, and visual↔logical column bijection.

### Verified
- Linux/HarfBuzz test suites in Fedora 44 container: `font` (226/241 passed, 15 skipped), `renderer` (116/116), `config` (276/276), `hebrew` filter (84/84), `zig fmt --check`, host `ldd` resolution, and `+validate-config`.
- Live Fedora 44 host verification in `agy` (Hebrew rendering, punctuation, and auto right-alignment).
