<div align="center">

# Ghostty RTL

**Hebrew, Arabic and Persian that read the right way, in [Ghostty](https://github.com/ghostty-org/ghostty).**

An audited patch set for official Ghostty that adds Unicode BiDi (UAX #9), RTL shaping and automatic right-alignment, for macOS, Fedora and Ubuntu.

[![CI](https://github.com/sahartich/ghostty-rtl/actions/workflows/ci.yml/badge.svg)](https://github.com/sahartich/ghostty-rtl/actions/workflows/ci.yml)
[![Release](https://img.shields.io/github/v/release/sahartich/ghostty-rtl?label=release)](https://github.com/sahartich/ghostty-rtl/releases/latest)
[![Ghostty](https://img.shields.io/badge/Ghostty-1.4.1--dev%20%40%20ef85c9c-7c3aed)](https://github.com/ghostty-org/ghostty/commit/ef85c9cad60caa9b4a9f14fc06868b969e2d74d8)
[![Platforms](https://img.shields.io/badge/platforms-macOS%20%7C%20Fedora%20%7C%20Ubuntu-informational)](#install)
[![License: MIT](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)

[Install](#install) · [What it fixes](#what-it-fixes) · [How it works](#how-it-works) · [Security](#security) · [Build from source](#build-from-source)

</div>

---

Stock Ghostty lays out every terminal row strictly left to right ([ghostty#1442](https://github.com/ghostty-org/ghostty/issues/1442)), so Hebrew, Arabic and Persian come out reversed. Two community RTL pull requests ([#11079](https://github.com/ghostty-org/ghostty/pull/11079), [#15386](https://github.com/ghostty-org/ghostty/pull/15386)) were closed upstream in November 2026 without being merged.

**Ghostty RTL** brings that work to the Ghostty you already use, without asking you to trust a random fork of the program that sees every keystroke, password and SSH session:

- **A patch set, not a fork.** Official `ghostty-org/ghostty` at a pinned commit, plus three small, readable diffs in [`patches/`](patches/).
- **Installs next to stock Ghostty.** Its own app (`Ghostty RTL.app`, `ghostty-rtl`) that reads your existing config, themes and keybinds. Your regular Ghostty keeps updating normally.
- **Built for real TUIs.** Claude Code, `tmux`, `vim` and friends keep their box-drawing borders, cursor and selection while RTL text flows correctly inside them.
- **Verifiable.** Every release is built and tested in public CI from pinned, checksum-verified inputs, and the patches are audited on every push.

> [!NOTE]
> This is a **bridge build**. It will be retired once upstream Ghostty ships native BiDi support.

## Install

Grab the latest build from the **[Releases page](https://github.com/sahartich/ghostty-rtl/releases/latest)**. Every file has a matching `.sha256`.

| Platform | Download | Install |
| --- | --- | --- |
| **macOS** 13+ (Apple Silicon & Intel) | `ghostty-rtl-<version>-macos-universal.zip` | Unzip, drag **Ghostty RTL.app** to Applications |
| **Fedora 44** (x86_64, aarch64) | `ghostty-rtl-<version>-1.fc44.<arch>.rpm` | `sudo dnf install ./ghostty-rtl-*.rpm` |
| **Ubuntu 26.10** (amd64, arm64) | `ghostty-rtl_<version>-1~ubuntu26.10_<arch>.deb` | `sudo apt install ./ghostty-rtl_*.deb` |
| Other Linux | `ghostty-rtl-<version>-<distro>-<arch>.tar.gz` | `sudo tar -xzf ghostty-rtl-*.tar.gz -C /` (needs GTK 4, libadwaita and gtk4-layer-shell at least as new as that distro's) |

<details>
<summary><b>macOS from the command line</b></summary>

```bash
gh release download --repo sahartich/ghostty-rtl --pattern '*-macos-universal.zip*'
shasum -a 256 -c ghostty-rtl-*-macos-universal.zip.sha256
ditto -x -k ghostty-rtl-*-macos-universal.zip /Applications
```

The app is ad-hoc signed by CI, not notarized by Apple. Downloads made with `gh` or `curl` open normally; if you downloaded it in a browser, clear the quarantine flag once:

```bash
xattr -dr com.apple.quarantine "/Applications/Ghostty RTL.app"
```

</details>

**Side by side with stock Ghostty:**

- **macOS:** `Ghostty RTL.app` has its own bundle ID (`com.sahartich.ghostty-rtl`) and Dock icon. It can't auto-update itself into stock Ghostty.
- **Linux:** everything lives in `/opt/ghostty-rtl`. Run `ghostty-rtl` or pick **Ghostty RTL** in your app launcher. It uses its own GTK application ID, so both terminals can be open at once, and it doesn't conflict with the distro's `ghostty` package.

## What it fixes

| Scenario | Stock Ghostty | Ghostty RTL |
| --- | --- | --- |
| Hebrew / Arabic / Persian sentences | Reversed | Correct UAX #9 visual order and HarfBuzz RTL shaping |
| Paragraph alignment | Always left | RTL rows right-align with a matching margin; LTR rows stay left |
| Trailing punctuation (`?`, `!`, `.`) and brackets | Jumps to the wrong edge, unmirrored | Stays at the visual end of the sentence; brackets mirror |
| Mixed Hebrew + English (`בדקתי את ה-drift...`) | Scrambled | Hebrew flows RTL; embedded English and code tokens stay LTR |
| TUIs (Claude Code, `tmux`, `vim`, `agy`) | Broken RTL | Box borders stay pinned; works on the primary and alternate screen |
| Typing cursor | Misplaced | Tracks the visual position of the last RTL character |
| Copy-paste | — | Full-line copy stays in logical order, ready to paste anywhere |
| Plain ASCII / LTR rows | — | Untouched: a fast pre-check skips BiDi entirely |

## Configuration

Your existing `~/.config/ghostty/config` works as is. There is one new, optional setting:

```ini
# Default: each row (or TUI pane) takes its direction from its first strong
# character. RTL rows right-align; English and code rows stay left.
bidi-direction = auto

# Keep every row left-aligned with an LTR base direction, while still
# reordering RTL words inside it (handy when paths and URLs dominate).
# bidi-direction = ltr
```

Since `auto` is the default, you don't need to add it. Leaving it out also keeps a shared config free of unknown-key warnings in stock Ghostty.

## How it works

```mermaid
flowchart LR
    U["ghostty-org/ghostty<br/>pinned commit"] --> P1["0001 · UAX #9 BiDi<br/>+ HarfBuzz RTL shaping"]
    P1 --> P2["0002 · RTL auto-align"]
    P2 --> P3["0003 · Hebrew TUI<br/>regression tests"]
    P3 --> M["macOS · Xcode + Zig<br/>Ghostty RTL.app"]
    P3 --> F["Fedora 44 · .rpm"]
    P3 --> B["Ubuntu 26.10 · .deb"]
```

| Patch | Scope | What it does |
| --- | --- | --- |
| [`0001-rtl-bidi.patch`](patches/0001-rtl-bidi.patch) | Shaper, renderer, config, `pkg/itijah` | An audited subset of upstream PR #15386. Vendors the pure-Zig, MIT-licensed [itijah](https://github.com/DiaaEddin/itijah) UAX #9 resolver (wired to Ghostty's own Unicode tables), adds HarfBuzz RTL shaping, visual↔logical cell mapping in the renderer so cursor, selection and hyperlinks line up, vertical box-border splitting, and the `bidi-direction` setting. |
| [`0002-rtl-auto-align.patch`](patches/0002-rtl-auto-align.patch) | `src/font/shaper/run.zig` | Right-aligns RTL rows and bordered TUI panes, mirrors leading indent into a matching right margin, and keeps the typing cursor next to the last RTL character. |
| [`0003-hebrew-tui-tests.patch`](patches/0003-hebrew-tui-tests.patch) | `src/font/shaper/harfbuzz.zig` | Regression tests: trailing punctuation, mixed Hebrew/English tokens, pinned TUI borders, brackets with mid-word styling, symmetric margins, cursor placement, and the visual↔logical round trip. |

**On macOS**, Ghostty normally shapes text with CoreText. Ghostty RTL builds the Mac app with Ghostty's `coretext_harfbuzz` font backend instead: CoreText still finds and draws fonts, and HarfBuzz shapes the text. That way the same audited patches drive macOS and Linux.

## Security

A terminal is a high-value target, so every input is pinned and every output is traceable. Full details are in **[SECURITY.md](SECURITY.md)**.

- **Upstream:** cloned from `github.com/ghostty-org/ghostty` at commit [`ef85c9c`](https://github.com/ghostty-org/ghostty/commit/ef85c9cad60caa9b4a9f14fc06868b969e2d74d8).
- **Compiler:** official Zig `0.17.1` tarballs, checked against `ziglang.org`'s SHA256 sums.
- **Patches:** no changes to `build.zig.zon`, and no URLs, filesystem, network, process, syscall, `extern`, `asm` or `@cImport` calls. CI enforces this; check it yourself with `./scripts/audit-patches.sh`.
- **Releases:** built by [`release.yml`](.github/workflows/release.yml) on GitHub's runners, with every Action pinned to a commit SHA and public build logs.

## Tests

CI runs Ghostty's font, renderer and config suites plus the Hebrew regression suite on Fedora and Ubuntu (x86_64 and aarch64), and the Hebrew, Arabic, Bengali, Chakma, renderer and config suites on macOS, for every push. Results on Linux:

| Suite | Result |
| --- | --- |
| `font` | 228 / 240 passed (12 skipped: macOS-only fonts and APIs) |
| `renderer` | 116 / 116 passed |
| `config` | 276 / 276 passed |
| `hebrew` | 85 / 85 passed |
| Patch audit, linkage (`ldd`), `+validate-config` | passed |

## Known limitations

- **Partial drag-selection inside RTL words** selects by logical column. Full-line selection and copy are correct.
- **Wrapped paragraphs** take their direction per row. If a wrapped Hebrew line's continuation starts with an English word, that row aligns left.
- **Ubuntu needs 26.10 or newer.** Ubuntu 26.04 LTS ships blueprint-compiler 0.19, too old to build this Ghostty version, and the `.deb` needs 26.10's newer GTK and glibc.
- **Window icon on Linux/X11 and in notifications** is stock Ghostty's (Ghostty hard-codes that icon name). Wayland docks and app launchers show the Ghostty RTL entry correctly.
- **macOS shaping uses HarfBuzz**, so glyph shaping can differ slightly from stock macOS Ghostty for some fonts.
- **The macOS app isn't notarized.** See [Install](#install) for the one-time quarantine step.
- **Pinned upstream.** Ghostty RTL tracks one Ghostty commit and is rebased onto newer ones from time to time; it doesn't follow every upstream release.

## Build from source

Releases are the easy path. `build.sh` is there if you'd rather build it yourself, or you're working on the patches.

| You're on | Command | You need | Output |
| --- | --- | --- | --- |
| **macOS** | `./build.sh macos` | Xcode 26+ (with its Metal Toolchain) and Zig 0.17.x | `dist/Ghostty RTL.app` |
| **Fedora 44 / Ubuntu 26.10** | `./build.sh deps --install`, then `./build.sh build` | What `deps` installs, plus Zig 0.17.x | `dist/<distro>-<arch>/bin/ghostty` |
| **Any OS with Docker or Podman** | `BUILD_MODE=container ./build.sh build` | Docker or Podman | Linux build, compiled in a Fedora or Ubuntu container |

<details>
<summary><b>All commands and options</b></summary>

| Command | What it does |
| --- | --- |
| `./build.sh deps [--install]` | Prints (or runs, via `sudo`) the `dnf`/`apt` command for the build dependencies |
| `./build.sh test` | Runs the `font`, `renderer` and `config` suites. `./build.sh test -Dtest-filter=hebrew --summary all` runs the Hebrew suite |
| `./build.sh build` | Builds a ReleaseFast Linux binary into `dist/<distro>-<arch>/` |
| `./build.sh check` | Sanity-checks that build: library linkage, `--version`, `+validate-config` |
| `./build.sh package` | Builds the `.rpm` (Fedora) or `.deb` (Ubuntu) plus a `.tar.gz` into `dist/packages/` |
| `./build.sh macos` / `macos-test` | Builds `Ghostty RTL.app` / runs the test suites natively on macOS |
| `./build.sh prepare` | Fetches the pinned Ghostty commit and applies `patches/` in `$WORK_DIR` |
| `./build.sh image` / `shell` | Builds the builder image / opens a shell in it (container mode) |

| Variable | Default | Meaning |
| --- | --- | --- |
| `BUILD_MODE` | `native` | `native` builds on this machine; `container` builds in Docker/Podman. Linux builds on macOS always use a container |
| `DISTRO` | host distro, or `fedora` in a container | `fedora` or `ubuntu` |
| `TARGET_ARCH` | host CPU | `x86_64` or `aarch64` (container mode; cross-arch needs Docker BuildKit) |
| `CONTAINER_ENGINE` | `docker` | `docker` or `podman` |
| `WORK_DIR` | `/tmp/ghostty-rtl-work`, or `~/Library/Caches/ghostty-rtl-work` on macOS | Patched source checkout and Zig caches |

</details>

Contributions are welcome: see **[CONTRIBUTING.md](CONTRIBUTING.md)**.

## Uninstall

```bash
sudo dnf remove ghostty-rtl                # Fedora
sudo apt remove ghostty-rtl                # Ubuntu
rm -rf "/Applications/Ghostty RTL.app"     # macOS
```

## Credits

- **[Ghostty](https://github.com/ghostty-org/ghostty)** (MIT), by Mitchell Hashimoto and the Ghostty contributors.
- **[itijah](https://github.com/DiaaEddin/itijah)** (MIT), the Zig-native UAX #9 BiDi engine vendored in `pkg/itijah`.
- The Ghostty RTL community work in [#1442](https://github.com/ghostty-org/ghostty/issues/1442), [#11079](https://github.com/ghostty-org/ghostty/pull/11079) and [#15386](https://github.com/ghostty-org/ghostty/pull/15386), which these patches build on.

Ghostty RTL is an independent project, not affiliated with or endorsed by the Ghostty project.

Released under the [MIT License](LICENSE). See [CHANGELOG.md](CHANGELOG.md) for release history.
