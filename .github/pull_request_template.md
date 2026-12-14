## What and why

<!-- One or two sentences. Link the issue if there is one. -->

## Checklist

- [ ] PR title is a Conventional Commit (`feat:`, `fix:`, `docs:`, `chore:`, `test:`, `ci:`)
- [ ] Patch audit is clean (CI checks it; see [SECURITY.md](../SECURITY.md#patch-rules))
- [ ] `./build.sh test` and `./build.sh test -Dtest-filter=hebrew --summary all` pass
- [ ] Rendering changes keep the `needsBidi()` LTR fast path and the visual↔logical bijection (AGENTS.md invariants 6 and 7)
- [ ] New behaviour has a regression test in `patches/0003-hebrew-tui-tests.patch` (or a new higher-numbered test patch)
- [ ] `CHANGELOG.md` updated under `[Unreleased]`
- [ ] Screenshots attached for visible rendering changes
