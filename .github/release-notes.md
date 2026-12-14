---

## Install

### macOS (Apple Silicon and Intel)

```bash
gh release download v@VERSION@ --repo sahartich/ghostty-rtl --pattern 'ghostty-rtl-@VERSION@-macos-universal.zip*'
shasum -a 256 -c ghostty-rtl-@VERSION@-macos-universal.zip.sha256
ditto -x -k ghostty-rtl-@VERSION@-macos-universal.zip /Applications
```

`Ghostty RTL.app` runs next to your normal Ghostty and reads the same config. It is ad-hoc signed, not notarized: if you download it with a browser instead, clear the quarantine flag once with `xattr -dr com.apple.quarantine "/Applications/Ghostty RTL.app"`.

### Fedora 44

```bash
sudo dnf install ./ghostty-rtl-@VERSION@-1.fc44.$(uname -m).rpm
```

### Ubuntu

```bash
sudo apt install ./ghostty-rtl_@VERSION@-1~ubuntu*_$(dpkg --print-architecture).deb
```

On Linux, run `ghostty-rtl` or open **Ghostty RTL** from your app launcher. It installs to `/opt/ghostty-rtl` and doesn't conflict with the distro's own `ghostty` package.

### Verify

Every file has a matching `.sha256`. The workflow run that built this release, including the patch audit and test results, is in the repository's Actions tab.
