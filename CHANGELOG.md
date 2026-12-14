# Changelog

All notable changes to `ghostty-rtl` are documented in this file.

The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and commits follow [Conventional Commits](https://www.conventionalcommits.org/en/v1.0.0/).

## [Unreleased]

### Added
- **macOS app, `Ghostty RTL.app`:** `./build.sh macos` builds Ghostty's native macOS app with the `coretext_harfbuzz` font backend (CoreText fonts, HarfBuzz shaping), so the existing HarfBuzz RTL patches apply unchanged. The app gets its own bundle ID (`com.sahartich.ghostty-rtl`) and name, so it installs next to stock Ghostty, and drops Sparkle's `SUPublicEDKey` so it can never auto-update to stock Ghostty. `./build.sh macos-test` runs the `hebrew`, `font`, `renderer`, and `config` suites natively.
- **CI and GitHub Releases** (`.github/workflows/release.yml`): on GitHub's runners, audits the patches, then tests and builds the macOS app (Xcode 26.6, SHA256-verified Zig `0.17.1` for `aarch64-macos`) and the Fedora 44 Linux binary. A `vX.Y.Z` tag publishes both as a GitHub Release with `.sha256` files; manual runs build and test only. All actions are pinned by commit SHA.
- **Docker support, and building from macOS:** `build.sh` now uses Docker by default, with Podman opt-in via `CONTAINER_ENGINE=podman`. The work tree is checked out and patched on the host with git, and compilation runs in Docker Desktop/OrbStack on macOS, Docker Engine on Linux, or Podman. The build runs as root in the container (Ghostty's `os.passwd` test needs a real `/etc/passwd` user). On Linux, Docker hands `dist/` and the work dir back to you with `chown` after each run; rootless Podman and macOS file sharing already write files as you. SELinux `:Z` relabeling is applied only on Linux hosts. On macOS the work dir defaults to `~/Library/Caches/ghostty-rtl-work`, since Colima and Podman machine only share the home directory, and `build.sh` stops with a clear error if the container sees an empty source mount.
- **`aarch64` builds:** new `TARGET_ARCH` (defaults to the host CPU) selects `linux/amd64` or `linux/arm64`. `Containerfile` now verifies the official Zig `0.17.1` `aarch64-linux` tarball (SHA256 `a1546d56…7795`) alongside `x86_64`, so Apple Silicon Macs build natively. Building for another architecture on Docker needs BuildKit (`docker buildx`); without it, `build.sh` stops with a clear message, because the legacy builder silently builds for the engine's own architecture.
- `./build.sh check`: runs the `ldd` / `--version` / `+validate-config` sanity checks inside the builder, so they also work from macOS.

### Changed
- Builder image renamed from `ghostty-rtl-builder:f44` to `ghostty-rtl-builder:f44-<arch>`. Remove the old image with `podman rmi ghostty-rtl-builder:f44` if you no longer need it.
- Project documentation suite: redesigned `README.md` with architecture diagram, patch-stack breakdown, and self-service audit command; added `CHANGELOG.md`, `AGENTS.md`, and MIT `LICENSE`.

## [0.1.0] - 2026-12-14

### Added
- **Reproducible Fedora 44 container build** (`Containerfile`, `build.sh`): builds official `ghostty-org/ghostty` pinned to commit `ef85c9cad60caa9b4a9f14fc06868b969e2d74d8` (`1.4.1-dev`) using SHA256-verified official Zig `0.17.1` in an ephemeral rootless Podman container with zero host build dependencies.
- **`patches/0001-rtl-bidi.patch`**: audited Linux/HarfBuzz RTL & UAX #9 BiDi patch derived from Ghostty PR `#15386` (vendored pure-Zig MIT `itijah`, HarfBuzz RTL directional shaping, visual↔logical cell mapping in `renderer/generic.zig`, vertical box-drawing pane border isolation, `bidi-direction = auto | ltr`). Stripped unused `pkg/itijah/src/test/*` and macOS `coretext.zig`; verified zero `build.zig.zon`, filesystem, network, process, syscall, or `@cImport` calls.
- **`patches/0002-rtl-auto-align.patch`**: automatic right-alignment for RTL-base rows and bordered TUI panes in `src/font/shaper/run.zig`, preserving symmetric indent/pane margins, skipping shaping of empty padding runs, and placing the typing cursor immediately to the left of the last RTL character while leaving LTR-base rows and `bidi-direction = ltr` left-aligned.
- **`patches/0003-hebrew-tui-tests.patch`**: Linux/HarfBuzz Hebrew TUI regression tests in `src/font/shaper/harfbuzz.zig` covering trailing punctuation placement, mixed Hebrew/English token direction, pinned vertical box borders, parentheses and mid-word inverse SGR styling, symmetric margins, cursor placement, and visual↔logical column bijection.

### Verified
- Linux/HarfBuzz test suites in Fedora 44 container: `font` (226/241 passed, 15 skipped), `renderer` (116/116), `config` (276/276), `hebrew` filter (84/84), `zig fmt --check`, host `ldd` resolution, and `+validate-config`.
- Live Fedora 44 host verification in `agy` (Hebrew rendering, punctuation, and auto right-alignment).
