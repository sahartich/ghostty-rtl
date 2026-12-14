# AGENTS.md

Instructions and invariants for AI coding agents and contributors working on `ghostty-rtl`.

## Project Purpose

`ghostty-rtl` is a **patch + reproducible container build repository** for official `ghostty-org/ghostty` on Fedora 44 (`x86_64`), adding audited UAX #9 BiDi / RTL support and automatic RTL right-alignment for interactive TUIs (`agy`, Claude Code, `tmux`, `vim`).

Keep this repository **small, auditable, and declarative** — never vendor Ghostty's full git tree into this repo.

## Repository Layout

```text
.
├── AGENTS.md                        # Agent/contributor workflow and invariants (this file)
├── CHANGELOG.md                     # Release and patch history (Keep a Changelog)
├── Containerfile                    # Fedora 44 builder image with SHA256-verified Zig 0.17.1 (x86_64 + aarch64)
├── .github/workflows/release.yml    # CI: patch audit, macOS + Linux tests/builds, GitHub Release on v* tags
├── LICENSE                          # MIT License
├── README.md                        # User-facing overview, build/run guide, security audit
├── build.sh                         # Entrypoint: prepare, test, build, check, image, shell, macos, macos-test
└── patches/
    ├── 0001-rtl-bidi.patch          # Audited UAX #9 + HarfBuzz RTL + renderer cell mapping
    ├── 0002-rtl-auto-align.patch    # Auto right-alignment + symmetric margins in run.zig
    └── 0003-hebrew-tui-tests.patch  # Linux/HarfBuzz Hebrew TUI regression tests
```

Generated build artifacts live in `./dist/` (gitignored) and `$WORK_DIR` (ephemeral workspace + Zig global cache): `/tmp/ghostty-rtl-work/` on Linux, `~/Library/Caches/ghostty-rtl-work/` on macOS. On macOS the work dir must be under `$HOME`, because Colima and Podman machine VMs only share the home directory; `build.sh` refuses to run if the container sees an empty source mount.

## Hard Invariants (Never Violate)

1. **Upstream provenance:** `UPSTREAM_REPO` in `build.sh` MUST point only to official `https://github.com/ghostty-org/ghostty.git` and pin an exact 40-char commit SHA (`UPSTREAM_COMMIT`).
2. **Compiler verification:** Any Zig version bump in `Containerfile` MUST update both `ZIG_SHA256_X86_64` and `ZIG_SHA256_AARCH64` from official `https://ziglang.org/download/index.json` and fail the build on checksum mismatch.
3. **Host isolation:** Never install build dependencies (`zig`, `gtk4-devel`, etc.) on the developer's host. The Linux binary is compiled and tested inside the builder container (Docker by default, Podman via `CONTAINER_ENGINE=podman`). `build.sh` must keep working with both engines on Linux and macOS hosts, under macOS's bash 3.2 (no empty-array expansion under `set -u`). The one exception is the macOS app (`./build.sh macos`), which cannot be containerized: it builds natively with Xcode and Zig, normally on GitHub's macOS runners via `.github/workflows/release.yml`, with Zig SHA256-verified there.
4. **Patch security boundary:** Patches in `patches/*.patch` MUST NOT modify `build.zig.zon`, add external URLs, or introduce filesystem, network, process, syscall, `extern`, `asm`, or `@cImport` calls. Before committing any patch edit, run:
   ```bash
   grep -nE '^\+.*(http://|https://|@cImport|@embedFile|extern |asm |std\.c\.|std\.posix|std\.Io|std\.fs|std\.net|std\.http|std\.process|socket|connect|exec|spawn)' patches/*.patch
   ```
   This command MUST return zero matches.
5. **Patch ordering:** Patches apply lexicographically (`patches/*.patch`). Keep runtime changes in lower-numbered patches and test additions in higher-numbered patches so each patch is easy to review and rebase independently.
6. **LTR fast path:** Never regress the `needsBidi()` fast path in `src/font/shaper/run.zig` — rows with no RTL-capable codepoints (`< U+0590`) must skip UAX #9 resolution and keep trimmed `max`.
7. **Visual↔logical bijection:** Any layout change in `src/font/shaper/run.zig` MUST preserve `logicalIndex(visualIndex(i)) == i` across the full row width (`0..row_len`) so cursor placement, selection highlights, backgrounds, and hyperlinks in `src/renderer/generic.zig` stay consistent.

## Development Workflow

### Editing or Adding a Patch

1. Populate the working tree with all current patches applied:
   ```bash
   ./build.sh prepare
   ```
2. Edit files under `$WORK_DIR/src/` (e.g. `src/font/shaper/run.zig`, `src/font/shaper/harfbuzz.zig`).
3. Format modified Zig files inside the container:
   ```bash
   arch=$(uname -m | sed 's/arm64/aarch64/')   # match the image you built (TARGET_ARCH)
   docker run --rm -v "$WORK_DIR/src:/work/src" -w /work/src \
     "ghostty-rtl-builder:f44-${arch}" zig fmt src/font/shaper/run.zig src/font/shaper/harfbuzz.zig
   ```
   With Podman, use `podman run` and add `:Z` to the volume on SELinux hosts. Don't use `./build.sh shell` for this: it re-runs `prepare`, which resets the work tree and discards unexported edits.
4. Export clean, minimal unified diffs back into `patches/000N-<topic>.patch` (relative to the preceding patches, with standard `a/` and `b/` prefixes).
5. Verify clean re-application from scratch, formatting, security scan, and full tests:
   ```bash
   ./build.sh test
   ./build.sh test -Dtest-filter=hebrew --summary all
   ./build.sh build
   ```
6. Verify binary sanity before finishing (runs inside the builder, so it also works on macOS):
   ```bash
   ./build.sh check
   ```
   On a Fedora host, also run `./dist/bin/ghostty --version` directly to confirm host linkage.

### Bumping Upstream Ghostty Commit

1. Update `UPSTREAM_COMMIT` in `build.sh` (and `ZIG_VERSION`/`ZIG_SHA256` in `Containerfile` if `build.zig.zon`'s `minimum_zig_version` changed).
2. Run `./build.sh image` if `Containerfile` changed.
3. Rebase each patch in `patches/` sequentially against the new commit, re-run the security grep, `./build.sh test`, and `./build.sh build`.
4. Update `README.md` (upstream badge, commit SHA, test counts) and `CHANGELOG.md`.

### Releasing

1. Move `[Unreleased]` entries in `CHANGELOG.md` to a new `[X.Y.Z] - YYYY-MM-DD` section and commit.
2. Optionally run the workflow manually first (`workflow_dispatch`) to confirm both platforms build and pass tests.
3. Push the `vX.Y.Z` tag. `release.yml` audits patches, tests and builds macOS + Linux, and publishes the GitHub Release with `.sha256` files.
4. The macOS app must keep its own bundle ID (`com.sahartich.ghostty-rtl`), and its `Info.plist` must not carry `SUPublicEDKey`, so Sparkle can never replace it with stock Ghostty.
5. Bumping the Zig version also means updating `ZIG_SHA256_AARCH64_MACOS` in `release.yml` (invariant 2).

## Commit & Issue Conventions

- Use **Conventional Commits** (`feat:`, `fix:`, `docs:`, `chore:`, `test:`). Anything changing runtime rendering or alignment behavior is `feat:` or `fix:`, not `chore:`.
- Do not add `Co-Authored-By` trailers.
- Keep `CHANGELOG.md` updated for every user-visible patch or build change.
- Never push or write to upstream `ghostty-org/ghostty` or any external repository; only push to this repository's `origin`.
