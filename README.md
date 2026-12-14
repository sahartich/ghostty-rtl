<div align="center">

# ghostty-rtl

**Audited, reproducible RTL & BiDi build of [Ghostty](https://github.com/ghostty-org/ghostty) for macOS and Linux.**

Proper Hebrew, Arabic, and Persian rendering — with automatic RTL right-alignment, logical copy-paste, and TUI pane isolation — without trusting a prebuilt third-party fork.

[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)](LICENSE)
[![Upstream Ghostty](https://img.shields.io/badge/Ghostty-1.4.1--dev%20%40%20ef85c9c-7c3aed)](https://github.com/ghostty-org/ghostty/commit/ef85c9cad60caa9b4a9f14fc06868b969e2d74d8)
[![Zig](https://img.shields.io/badge/Zig-0.17.1%20(SHA256--verified)-f7a41d)](https://ziglang.org/download/)
[![Platform](https://img.shields.io/badge/Platform-Fedora%2044%20x86__64%20%7C%20aarch64-51a2da)](Containerfile)
[![Build](https://img.shields.io/badge/Build-Docker%20%7C%20Podman%20on%20Linux%20%26%20macOS-2496ed)](build.sh)

</div>

---

## Why This Exists

Stock Ghostty renders terminal cells strictly left-to-right ([ghostty#1442](https://github.com/ghostty-org/ghostty/issues/1442)), which reverses Hebrew, Arabic, and Persian text. In late November 2026, Ghostty's maintainers closed the long-running community RTL pull requests ([#11079](https://github.com/ghostty-org/ghostty/pull/11079), [#15386](https://github.com/ghostty-org/ghostty/pull/15386)) to design an in-house implementation in 2027.

If you live in interactive terminal TUIs like **Claude Code** or **`agy`** and work in Hebrew/RTL languages, PTY wrappers (`bicon`, `dosu`) fight alt-screen protocols and invert your clipboard on copy — while blindly running a random GitHub fork of a terminal emulator (which sees every keystroke, password, and SSH session) is a supply-chain risk.

**`ghostty-rtl` takes the cleanest middle path:**

- **Patch repo, not a fork** — clones official `ghostty-org/ghostty` at a pinned commit SHA and applies small, inspectable diffs from `patches/`.
- **Zero host pollution** — compiles inside an ephemeral `registry.fedoraproject.org/fedora:44` container (Docker by default, Podman opt-in) using an official, SHA256-verified Zig `0.17.1` tarball. Works from a Linux or macOS build host.
- **100% plug-and-play config** — shares your existing `~/.config/ghostty/config`, themes, fonts, and keybinds side-by-side with your system `/usr/bin/ghostty`.
- **Built for real TUIs** — preserves vertical box-drawing pane borders, mid-word SGR cursor/style highlights, logical copy-paste, and auto right-aligns RTL paragraphs with symmetric margins.

> [!NOTE]
> This is a **bridge build** meant to be retired as soon as upstream Ghostty ships official BiDi support. Your system `/usr/bin/ghostty` continues updating normally alongside it.

---

## What It Fixes

| Scenario | Stock Ghostty | `ghostty-rtl` (`bidi-direction = auto`) |
| --- | --- | --- |
| Hebrew / Arabic / Persian sentences | Reversed left-to-right | Proper UAX #9 visual order & HarfBuzz RTL shaping |
| Paragraph alignment | Always left-aligned | Auto right-aligns RTL rows (with symmetric indent); LTR rows stay left |
| Trailing punctuation (`?`, `!`, `.`) & brackets `(...)` | Jumps to wrong edge / unmirrored | Anchored at visual end of RTL sentence, brackets mirrored |
| Mixed Hebrew + English (`בדקתי את ה-drift...`) | Scrambled | Hebrew flows RTL, embedded English/code tokens stay LTR |
| Interactive TUIs (`agy`, Claude Code, `tmux`, `vim`) | Broken RTL | Vertical box borders stay pinned; works in primary & alt-screen |
| Typing cursor & copy-paste | Misaligned / reversed | Cursor tracks visual column (directly left of last RTL char); full-line copy stays logical |
| Pure ASCII / LTR rows | Fast path | Fast-path skip (`needsBidi` pre-check before UAX #9 runs) |

---

## Architecture & Patch Stack

```mermaid
flowchart LR
    A["Official ghostty-org/ghostty @ ef85c9cad"] --> B["0001-rtl-bidi.patch: UAX #9 + HarfBuzz RTL"]
    B --> C["0002-rtl-auto-align.patch: RTL right-align"]
    C --> D["0003-hebrew-tui-tests.patch: Hebrew TUI suite"]
    D --> E["Docker / Podman Fedora 44 Builder: Zig 0.17.1"]
    E --> F["dist/bin/ghostty: Native GTK4 / Wayland"]
```

| Patch | Scope | Summary |
| --- | --- | --- |
| [`patches/0001-rtl-bidi.patch`](patches/0001-rtl-bidi.patch) | Shaper, renderer, config, `pkg/itijah` | Audited Linux/HarfBuzz subset of Ghostty PR `#15386`: integrates pure-Zig MIT `itijah` UAX #9 resolver with Ghostty's `uucode` tables, HarfBuzz `.rtl` directional shaping, visual↔logical cell mapping in `renderer/generic.zig`, vertical box-border splitting, and `bidi-direction = auto \| ltr`. Unused `pkg/itijah/src/test/*` and macOS `coretext.zig` stripped. |
| [`patches/0002-rtl-auto-align.patch`](patches/0002-rtl-auto-align.patch) | `src/font/shaper/run.zig` | Auto right-aligns RTL-base rows and bordered TUI panes across full segment width, mirrors leading indent into a matching right margin, skips shaping empty padding runs, and keeps the typing cursor directly left of the last RTL character. Leaves LTR-base rows and `bidi-direction = ltr` left-aligned. |
| [`patches/0003-hebrew-tui-tests.patch`](patches/0003-hebrew-tui-tests.patch) | `src/font/shaper/harfbuzz.zig` | Linux/HarfBuzz regression tests for Hebrew sentences with trailing punctuation, mixed Hebrew/English tokens, pinned TUI box borders, parentheses + mid-word inverse SGR styling, symmetric right margins, cursor placement, and visual↔logical bijection. |

---

## Install a Release

Prebuilt, CI-built downloads are on the [Releases page](https://github.com/sahartich/ghostty-rtl/releases). Each one is built from this repo by [`.github/workflows/release.yml`](.github/workflows/release.yml) on GitHub's runners, so its build log is public.

**macOS** (Apple Silicon and Intel): download `ghostty-rtl-macos-universal.zip`, unzip, and move `Ghostty RTL.app` to `/Applications`. It runs next to your normal Ghostty, has its own bundle ID (`com.sahartich.ghostty-rtl`), reads the same `~/.config/ghostty/config`, and can't auto-update itself back to stock Ghostty.

```bash
gh release download --repo sahartich/ghostty-rtl --pattern 'ghostty-rtl-macos-universal.zip*'
shasum -a 256 -c ghostty-rtl-macos-universal.zip.sha256
ditto -x -k ghostty-rtl-macos-universal.zip /Applications
```

The app is ad-hoc signed, not notarized by Apple. If you download it in a browser instead, clear the quarantine flag once: `xattr -dr com.apple.quarantine "/Applications/Ghostty RTL.app"`.

**Linux** (Fedora 44, `x86_64`): `ghostty-rtl-linux-x86_64-fedora44.tar.gz` contains `bin/ghostty` and its resources.

### Cutting a release

Add the version to `CHANGELOG.md`, then push a `vX.Y.Z` tag. CI runs the patch audit, the macOS and Linux test suites, builds both, and publishes the release. Running the workflow manually (Actions → build-and-release → Run workflow) builds and tests without publishing.

---

## Build It Yourself

### Prerequisites

- **Linux binary, build host:** Linux or macOS (Apple Silicon or Intel) with **`git`** and **Docker** (Docker Engine, Docker Desktop, or OrbStack). Podman works too, opt-in via `CONTAINER_ENGINE=podman`.
- **Linux binary, run host:** **Fedora 44** (`x86_64` or `aarch64`) with Ghostty's standard runtime libraries installed (already present if system Ghostty is installed). The output is a Linux GTK binary, so it does not run on macOS.
- **macOS app:** a Mac with full **Xcode 26+** (plus its Metal Toolchain) and **Zig 0.17.x** on `PATH`. No container is involved. Without Xcode, use the [releases](#install-a-release) instead.

### Build & Run

```bash
git clone git@github.com:sahartich/ghostty-rtl.git
cd ghostty-rtl

# Build ReleaseFast binary inside an ephemeral Fedora 44 container (Docker)
./build.sh build

# Same, with Podman instead
CONTAINER_ENGINE=podman ./build.sh build

# Launch side-by-side (use --gtk-single-instance=false if stock Ghostty is open)
./dist/bin/ghostty --gtk-single-instance=false
```

> [!TIP]
> To launch it easily from anywhere without replacing `/usr/bin/ghostty`, add a tiny wrapper or alias in your dotfiles:
> ```bash
> alias ghostty-rtl='/path/to/ghostty-rtl/dist/bin/ghostty --gtk-single-instance=false'
> ```

### Build Commands

| Command | What it does |
| --- | --- |
| `./build.sh build` | Builds ReleaseFast Ghostty into `./dist/bin/ghostty` |
| `./build.sh test` | Runs Linux/HarfBuzz `font`, `renderer`, and `config` Zig test suites |
| `./build.sh test -Dtest-filter=hebrew --summary all` | Runs the Hebrew-specific HarfBuzz regression suite |
| `./build.sh prepare` | Clones/resets pinned upstream Ghostty in `$WORK_DIR/src` and applies all patches |
| `./build.sh check` | Checks `dist/bin/ghostty` inside the builder: `ldd` linkage, `--version`, `+validate-config` |
| `./build.sh image` | Rebuilds the `ghostty-rtl-builder:f44-<arch>` builder image |
| `./build.sh shell` | Drops into an interactive container shell with Zig `0.17.1` and patched source mounted |
| `./build.sh macos` | Builds the native macOS app into `./dist/Ghostty RTL.app` (Xcode + Zig, no container) |
| `./build.sh macos-test` | Runs the `hebrew`, `font`, `renderer`, and `config` suites natively on macOS |

| Environment variable | Default | Effect |
| --- | --- | --- |
| `CONTAINER_ENGINE` | `docker` | `docker` or `podman` |
| `TARGET_ARCH` | host CPU (`uname -m`) | `x86_64` or `aarch64`: Linux architecture of the builder image and the output binary |
| `WORK_DIR` | `/tmp/ghostty-rtl-work` (Linux), `~/Library/Caches/ghostty-rtl-work` (macOS) | Where the patched upstream checkout and Zig cache live. On macOS it must be a folder the container VM shares (anything under your home directory works) |

### The macOS app

`./build.sh macos` builds Ghostty's own macOS app with the `coretext_harfbuzz` font backend: CoreText finds and draws fonts, HarfBuzz shapes text. The RTL patches live in the HarfBuzz shaper, so they apply to the Mac app unchanged. Stock macOS Ghostty shapes with CoreText, which these patches don't touch.

### Building the Linux binary from macOS

Install a Docker engine and start it, then use the same commands. Any of these works: Docker Desktop, OrbStack, or Colima (`brew install colima docker && colima start --vm-type vz --vz-rosetta`). The work tree lives in `~/Library/Caches/ghostty-rtl-work`, because Colima only shares your home directory with its VM. On Apple Silicon the default is a native `aarch64` build, which is the quick way to run the test suite while working on patches. To produce a binary for an `x86_64` Fedora machine, build under emulation (slower). This needs BuildKit (`docker buildx`): Docker Desktop and OrbStack include it, with Colima run `brew install docker-buildx`. Building on the Fedora machine itself is simpler and faster:

```bash
TARGET_ARCH=x86_64 ./build.sh build
TARGET_ARCH=x86_64 ./build.sh check
```

Copy `dist/` to the Fedora machine to run it. This is a Linux GTK binary; for the Mac app, see above. Each architecture gets its own builder image; `dist/` holds whichever architecture you built last.

---

## Configuration

`ghostty-rtl` reads your existing `~/.config/ghostty/config` unchanged and introduces one optional setting:

```ini
# Default: per-line / per-pane direction from the first strong character.
# RTL rows right-align with proper punctuation; English/code rows stay LTR.
bidi-direction = auto

# Alternative: keep every line left-aligned with LTR base direction while
# still reordering embedded RTL words (useful if paths/URLs dominate RTL lines).
# bidi-direction = ltr
```

Because `bidi-direction = auto` is the default, you do **not** need to add it to a shared Ghostty config — avoiding unknown-key warnings when launching stock `/usr/bin/ghostty`.

---

## Security & Audit Verification

Because a terminal handles sensitive input, every build artifact is traceable to official upstream sources:

1. **Upstream source:** Cloned directly from `https://github.com/ghostty-org/ghostty.git` at pinned commit `ef85c9cad60caa9b4a9f14fc06868b969e2d74d8`.
2. **Compiler:** Official Zig `0.17.1` tarball verified in [`Containerfile`](Containerfile) against SHA256 `3581863e3cbcfd0fce0efc682ce7e9e93da96668a977791d356a26d2a7e9b17a` (`x86_64`) or `a1546d5646eb184437918d6635ca6b762a0e889eac09cef720ee7a1ed3fe7795` (`aarch64`).
3. **Zero external dependency changes:** `build.zig.zon` is untouched; no third-party URLs or build scripts are added.
4. **Zero I/O or FFI in patches:** Every compiled line across `patches/*.patch` is pure in-memory Zig Unicode/shaping math. Verify yourself in one command:

```bash
grep -nE '^\+.*(http://|https://|@cImport|@embedFile|extern |asm |std\.c\.|std\.posix|std\.Io|std\.fs|std\.net|std\.http|std\.process|socket|connect|exec|spawn)' patches/*.patch \
  && echo "UNEXPECTED MATCH" || echo "CLEAN: zero risky APIs across all patches"
```

---

## Test Coverage

Upstream PR `#15386` was only manually verified on macOS CoreText. Every patch in `ghostty-rtl` is verified on **Linux / HarfBuzz / FreeType / OpenGL** via `./build.sh test`, and CI also runs the suites on **macOS / CoreText + HarfBuzz / Metal** via `./build.sh macos-test`. Linux results:

| Suite | Result |
| --- | --- |
| `zig build test -Dtest-filter=font` | **226 / 241 passed** (15 skipped — macOS/font-specific skips, 0 failed) |
| `zig build test -Dtest-filter=renderer` | **116 / 116 passed** (0 failed) |
| `zig build test -Dtest-filter=config` | **276 / 276 passed** (0 failed) |
| `zig build test -Dtest-filter=hebrew` | **84 / 84 passed** (0 skipped, 0 failed) |
| `zig fmt --check` (all patched files) | **Passed** |
| Host linkage (`ldd dist/bin/ghostty`) & `+validate-config` | **Passed** |

---

## Known Limitations

- **Partial mouse drag-selection inside RTL runs:** Full-line selection and copy-paste preserve logical order, but dragging across a *partial* substring of an RTL word selects by logical column (`Surface.zig` mouse hit-testing is not yet remapped).
- **Per-row wrapped continuation lines:** Direction is resolved per row/pane segment. If a multi-line Hebrew paragraph wraps onto a second row whose first strong character is an English word, row 2 will align LTR.
- **Pinned upstream version:** `dist/bin/ghostty` does not auto-update via `dnf`. Rebase patches onto a newer Ghostty commit in `build.sh` when needed, or retire it once upstream Ghostty ships native BiDi.
- **Other Linux distros:** `Containerfile` targets Fedora 44 (`x86_64` / `aarch64`). On Ubuntu/Arch/Debian, swap the `FROM` image and package install lines in `Containerfile`; the patches themselves are distro-agnostic.
- **macOS uses HarfBuzz shaping, not CoreText shaping:** the Mac app is built with `coretext_harfbuzz`, so text shaping can differ slightly from stock macOS Ghostty for some fonts. The CoreText shaper changes from upstream PR `#15386` were stripped from `0001-rtl-bidi.patch` to keep the audit minimal.
- **macOS app is not notarized:** it's ad-hoc signed by CI, so a browser download needs the quarantine flag cleared once (see [Install a Release](#install-a-release)).

---

## Uninstall / Cleanup

```bash
rm -rf dist /tmp/ghostty-rtl-work ~/Library/Caches/ghostty-rtl-work
rm -rf "/Applications/Ghostty RTL.app"   # macOS app, if installed
docker rmi ghostty-rtl-builder:f44-x86_64 ghostty-rtl-builder:f44-aarch64   # optional (or: podman rmi ...)
```

---

## Credits & License

- **[Ghostty](https://github.com/ghostty-org/ghostty)** (MIT) — Mitchell Hashimoto and the Ghostty contributors.
- **[itijah](https://github.com/DiaaEddin/itijah)** (MIT) — Zig-native UAX #9 BiDi engine vendored under `pkg/itijah`.
- **Ghostty RTL community contributors** — foundational BiDi shaper & renderer work in Ghostty [#1442](https://github.com/ghostty-org/ghostty/issues/1442), [#11079](https://github.com/ghostty-org/ghostty/pull/11079), and [#15386](https://github.com/ghostty-org/ghostty/pull/15386).

Released under the [MIT License](LICENSE). See [`CHANGELOG.md`](CHANGELOG.md) for release history and [`AGENTS.md`](AGENTS.md) for contributor/agent conventions.
