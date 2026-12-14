# Contributing to Ghostty RTL

Thanks for helping make RTL text work in Ghostty. This repo is a **patch set**, not a fork: it never contains Ghostty's source tree, only small diffs in `patches/` plus the scripts that build and package them. Keeping it small and auditable matters more than anything else here.

The hard rules are in [AGENTS.md](AGENTS.md#hard-invariants-never-violate) (they apply to humans and AI agents alike). The short version:

1. Ghostty comes only from `github.com/ghostty-org/ghostty` at the exact commit pinned in `build.sh`.
2. Patches never touch `build.zig.zon` and never add URLs, filesystem, network, process, syscall, `extern`, `asm` or `@cImport` calls. `./scripts/audit-patches.sh` must print `CLEAN`.
3. Rows with no RTL text must keep skipping BiDi entirely (the `needsBidi()` fast path).
4. Visual↔logical cell mapping must stay a bijection, so cursor, selection and links line up.

## Reporting a rendering bug

Use the **RTL rendering bug** issue form. The most useful report has the exact text pasted (not only a screenshot), a screenshot of what you see, and which program it was in.

## Working on the patches

```bash
./build.sh prepare            # pinned Ghostty + all patches, in $WORK_DIR/src
# edit files under $WORK_DIR/src (e.g. src/font/shaper/run.zig)
```

Then export your change back into `patches/`:

- **Runtime changes** go in the lowest-numbered patch that owns that area (`0001` BiDi/shaping/renderer, `0002` alignment).
- **Tests** go in `0003-hebrew-tui-tests.patch`, or a new higher-numbered test patch.
- Patches apply in filename order. Each one is a plain unified diff against the result of the ones before it, with `a/` and `b/` prefixes.

Before opening a pull request:

```bash
./scripts/audit-patches.sh                        # must print CLEAN
./build.sh test                                   # font, renderer, config
./build.sh test -Dtest-filter=hebrew --summary all
./build.sh build && ./build.sh check
```

On macOS, either use `BUILD_MODE=container` (Docker or Podman) for the Linux suites, or run `./build.sh macos-test` if you have Xcode. CI runs all of them on Fedora, Ubuntu and macOS for every pull request.

Format any Zig you touch with `zig fmt` (Zig 0.17.x).

## Pull requests

- Title it as a [Conventional Commit](https://www.conventionalcommits.org/): `feat:`, `fix:`, `docs:`, `test:`, `ci:` or `chore:`. Anything that changes how text renders or aligns is `feat:` or `fix:`.
- Add a line under `[Unreleased]` in `CHANGELOG.md`.
- Attach before/after screenshots for visible rendering changes.

## Bumping the upstream Ghostty commit

1. Update `UPSTREAM_COMMIT` in `build.sh`.
2. If Ghostty's `minimum_zig_version` changed, update the Zig version and every SHA256 (containers, `release.yml`, `ci.yml`) from `ziglang.org/download/index.json`.
3. Rebase each patch in order, then run the full check list above.
4. Update the Ghostty badge and commit in `README.md`, and `CHANGELOG.md`.

## Releasing (maintainers)

1. Set `VERSION`, and move `[Unreleased]` in `CHANGELOG.md` to `## [X.Y.Z] - YYYY-MM-DD`.
2. Optionally run **Actions → build-and-release → Run workflow** to build everything without publishing.
3. Push the tag `vX.Y.Z`. CI checks that the tag matches `VERSION` and `CHANGELOG.md`, builds and tests all platforms, and publishes the GitHub Release.
