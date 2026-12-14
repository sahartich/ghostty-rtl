# ghostty-rtl

Reproducible, audited Fedora 44 build of official [Ghostty](https://github.com/ghostty-org/ghostty) with UAX #9 BiDi / RTL support (`bidi-direction = auto | ltr`), built for Hebrew workflows in `agy` and Claude Code until upstream ships official BiDi in 2027.

## Security & Provenance

- **Upstream source:** Clones official `https://github.com/ghostty-org/ghostty` pinned to commit `ef85c9cad60caa9b4a9f14fc06868b969e2d74d8` (`1.4.1-dev`).
- **Compiler:** Official Zig `0.17.1` tarball verified by SHA256 inside `Containerfile`.
- **Host isolation:** Builds inside an ephemeral `registry.fedoraproject.org/fedora:44` Podman container — zero build packages installed on the host.
- **Patch audit:** `patches/0001-rtl-bidi.patch` is curated from Ghostty PR `#15386` with `pkg/itijah/src/test/*` and macOS `coretext.zig` stripped. Zero `build.zig.zon` edits and zero filesystem, network, process, syscall, or `@cImport` calls across all compiled files — pure in-memory Zig Unicode/shaping logic.

## Usage

```bash
# Build ReleaseFast binary to ./dist/bin/ghostty
./build.sh build

# Run Linux/HarfBuzz font, renderer, and config test suites
./build.sh test

# Run only Hebrew regression tests
./build.sh test -Dtest-filter=hebrew --summary all

# Launch side-by-side (uses your existing Ghostty config/theme/fonts)
./dist/bin/ghostty
```

## Config

Default is `bidi-direction = auto` (first strong character per line/pane sets direction, so Hebrew sentences keep trailing punctuation at visual left while English/code lines stay LTR). To force LTR paragraph base while still reordering RTL words:

```ini
bidi-direction = ltr
```

## Known Limits

- **Pinned build:** Does not auto-update via `dnf`; your system `/usr/bin/ghostty` continues updating normally alongside it.
- **Partial RTL mouse selection:** Full-line copy-paste preserves logical order; partial drag-selection inside an RTL run selects by logical column (`Surface.zig` mouse hit-testing is not remapped).
- **Cleanup:** Delete `./dist` and `/tmp/ghostty-rtl-work` (and optionally `podman rmi ghostty-rtl-builder:f44`).
