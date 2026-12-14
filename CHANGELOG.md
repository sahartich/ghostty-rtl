# Changelog

All notable changes to `ghostty-rtl` are documented in this file.

The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and commits follow [Conventional Commits](https://www.conventionalcommits.org/en/v1.0.0/).

## [Unreleased]

### Added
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
