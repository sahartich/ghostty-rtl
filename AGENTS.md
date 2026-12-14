# AGENTS.md

Instructions and invariants for AI coding agents and contributors working on `ghostty-rtl`. Human contributors: [CONTRIBUTING.md](CONTRIBUTING.md) is the friendlier version of the same rules.

## Project Purpose

`ghostty-rtl` is a **patch set plus reproducible build and packaging** for official `ghostty-org/ghostty`. It adds audited UAX #9 BiDi / RTL shaping and automatic RTL right-alignment for interactive TUIs (Claude Code, `agy`, `tmux`, `vim`), and ships it as:

- **macOS:** `Ghostty RTL.app` (universal), built natively with Xcode + Zig, using the `coretext_harfbuzz` font backend so the HarfBuzz patches apply.
- **Fedora 44:** `.rpm` (x86_64, aarch64).
- **Ubuntu 26.10:** `.deb` (amd64, arm64). Ubuntu 26.04 LTS can't build this Ghostty commit: it has blueprint-compiler 0.19, and Ghostty needs >= 0.20.
- **Linux tarballs** of the same install tree.

Releases are built by CI (`.github/workflows/release.yml`) on GitHub's runners. `build.sh` is for people building from source and for patch development.

Keep this repository **small, auditable, and declarative**: never vendor Ghostty's git tree into it.

## Repository Layout

```text
.
├── AGENTS.md / CONTRIBUTING.md / SECURITY.md / README.md / CHANGELOG.md / LICENSE
├── VERSION                          # ghostty-rtl release version (packages, tags: vX.Y.Z)
├── build.sh                         # Entry point: deps, test, build, check, package, prepare, image, shell, macos, macos-test
├── patches/
│   ├── 0001-rtl-bidi.patch          # Audited UAX #9 + HarfBuzz RTL + renderer cell mapping
│   ├── 0002-rtl-auto-align.patch    # Auto right-alignment + symmetric margins in run.zig
│   └── 0003-hebrew-tui-tests.patch  # Hebrew TUI regression tests
├── containers/
│   ├── install-zig.sh               # Single source of truth: Zig version + Linux SHA256s + arch guard
│   ├── fedora-44.Containerfile      # Fedora 44 builder image
│   └── ubuntu-26.10.Containerfile   # Ubuntu 26.10 builder image
├── packaging/
│   ├── deps-fedora.txt / deps-ubuntu.txt   # Build deps, shared by the images and `./build.sh deps`
│   ├── package.sh                   # Stages /opt/ghostty-rtl + launcher + desktop entry, builds rpm/deb/tar.gz
│   ├── ghostty-rtl                  # /usr/bin/ghostty-rtl launcher (own GTK app ID via --class)
│   ├── com.sahartich.ghostty-rtl.desktop
│   ├── rpm/ghostty-rtl.spec
│   └── deb/control
├── scripts/audit-patches.sh         # Patch security boundary check (invariant 4)
└── .github/
    ├── workflows/ci.yml             # Push/PR: audit, shellcheck, tests on Fedora, Ubuntu, macOS
    ├── workflows/release.yml        # Tags v*: full matrix build + package + GitHub Release
    ├── release-notes.md             # Install section appended to every release's notes
    ├── ISSUE_TEMPLATE/, pull_request_template.md, dependabot.yml
```

Generated artifacts live in `./dist/` (gitignored): `dist/<distro-id>-<arch>/` for Linux builds, `dist/packages/` for packages, `dist/Ghostty RTL.app` for macOS. Sources and Zig caches live in `$WORK_DIR`: `/tmp/ghostty-rtl-work/` on Linux, `~/Library/Caches/ghostty-rtl-work/` on macOS. On macOS the work dir must be under `$HOME`, because Colima and Podman machine VMs only share the home directory; `build.sh` refuses to run if the container sees an empty source mount.

## Hard Invariants (Never Violate)

1. **Upstream provenance:** `UPSTREAM_REPO` in `build.sh` MUST point only to official `https://github.com/ghostty-org/ghostty.git` and pin an exact 40-char commit SHA (`UPSTREAM_COMMIT`).
2. **Compiler verification:** Zig is only ever installed from official `ziglang.org` tarballs checked against SHA256 sums from `https://ziglang.org/download/index.json`, failing on mismatch. A Zig bump MUST update every pin together: `containers/install-zig.sh` (Linux x86_64 + aarch64) and `ZIG_SHA256_AARCH64_MACOS` in both `.github/workflows/ci.yml` and `release.yml`. Native mode never downloads Zig; it requires the user's own `zig` on PATH.
3. **Build modes:** `BUILD_MODE=native` (default) builds on the user's Fedora/Ubuntu host with the packages from `packaging/deps-<distro>.txt`; `BUILD_MODE=container` builds in Docker (default) or Podman (`CONTAINER_ENGINE=podman`). CI and releases MUST use container mode for Linux, so published packages come from a clean, pinned image. The deps lists are the single source of truth for both modes. The macOS app always builds natively (Xcode + Zig). `build.sh` must keep working under macOS's bash 3.2 (no empty-array expansion under `set -u`; use `${arr[@]+"${arr[@]}"}`) and pass `shellcheck` with zero findings.
4. **Patch security boundary:** Patches in `patches/*.patch` MUST NOT modify `build.zig.zon`, add external URLs, or introduce filesystem, network, process, syscall, `extern`, `asm`, or `@cImport` calls. `./scripts/audit-patches.sh` MUST print `CLEAN` before committing any patch edit. CI enforces it.
5. **Patch ordering:** Patches apply lexicographically (`patches/*.patch`). Keep runtime changes in lower-numbered patches and test additions in higher-numbered patches so each patch is easy to review and rebase independently.
6. **LTR fast path:** Never regress the `needsBidi()` fast path in `src/font/shaper/run.zig`: rows with no RTL-capable codepoints (`< U+0590`) must skip UAX #9 resolution and keep trimmed `max`.
7. **Visual↔logical bijection:** Any layout change in `src/font/shaper/run.zig` MUST preserve `logicalIndex(visualIndex(i)) == i` across the full row width (`0..row_len`) so cursor placement, selection highlights, backgrounds, and hyperlinks in `src/renderer/generic.zig` stay consistent.
8. **Side-by-side installs:** Packages MUST NOT collide with stock Ghostty. Linux: everything under `/opt/ghostty-rtl` except `/usr/bin/ghostty-rtl`, the `com.sahartich.ghostty-rtl` desktop entry and icons (`package.sh` enforces this); the launcher sets `--class=com.sahartich.ghostty-rtl`. macOS: bundle ID `com.sahartich.ghostty-rtl`, and `Info.plist` must not carry `SUPublicEDKey`, so Sparkle can never replace it with stock Ghostty.

## Development Workflow

### Editing or Adding a Patch

1. Populate the working tree with all current patches applied: `./build.sh prepare`.
2. Edit files under `$WORK_DIR/src/` (e.g. `src/font/shaper/run.zig`, `src/font/shaper/harfbuzz.zig`).
3. Format modified Zig files with Zig 0.17.x. Natively: `zig fmt <files>` in `$WORK_DIR/src`. In a container (don't use `./build.sh shell`: it re-runs `prepare`, which resets the work tree):
   ```bash
   arch=$(uname -m | sed 's/arm64/aarch64/')
   docker run --rm -v "$WORK_DIR/src:/work/src" -w /work/src \
     "ghostty-rtl-builder:f44-${arch}" zig fmt src/font/shaper/run.zig src/font/shaper/harfbuzz.zig
   ```
4. Export clean, minimal unified diffs back into `patches/000N-<topic>.patch` (relative to the preceding patches, with standard `a/` and `b/` prefixes).
5. Verify from scratch:
   ```bash
   ./scripts/audit-patches.sh
   ./build.sh test
   ./build.sh test -Dtest-filter=hebrew --summary all
   ./build.sh build && ./build.sh check
   ```
   On macOS without Xcode, Linux commands automatically use container mode. With Xcode, also run `./build.sh macos-test`.

### Bumping Upstream Ghostty Commit

1. Update `UPSTREAM_COMMIT` in `build.sh`. If `build.zig.zon`'s `minimum_zig_version` changed, bump Zig per invariant 2.
2. Check that the Ubuntu and Fedora builder images still satisfy Ghostty's build requirements (notably `blueprint-compiler`), and that GitHub's `macos-26` runner has the Xcode version Ghostty needs.
3. Rebase each patch in order; run the full verification list above.
4. Update `README.md` (Ghostty badge, commit, test counts) and `CHANGELOG.md`.

### Releasing

1. Set `VERSION`, move `[Unreleased]` in `CHANGELOG.md` to `## [X.Y.Z] - YYYY-MM-DD`, and commit.
2. Optionally run `release.yml` manually (`workflow_dispatch`) to build and test everything without publishing.
3. Push the `vX.Y.Z` tag. `release.yml` checks that the tag matches `VERSION` and has a CHANGELOG section, audits the patches, tests and builds macOS + Fedora + Ubuntu (x86_64 and aarch64), and publishes the GitHub Release with `.sha256` files. Release notes are that CHANGELOG section plus `.github/release-notes.md`.

## Commit & Issue Conventions

- Use **Conventional Commits** (`feat:`, `fix:`, `docs:`, `chore:`, `test:`, `ci:`). Anything changing runtime rendering or alignment behavior is `feat:` or `fix:`, not `chore:`.
- Do not add `Co-Authored-By` trailers.
- Keep `CHANGELOG.md` updated for every user-visible patch, build or packaging change.
- Pin every GitHub Action to a full commit SHA with a version comment.
- Never push or write to upstream `ghostty-org/ghostty` or any external repository; only push to this repository's `origin`.
