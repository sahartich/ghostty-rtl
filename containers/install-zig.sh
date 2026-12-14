#!/bin/sh
# Installs the official Zig release into /opt and links it to /usr/local/bin.
# Shared by every builder image, so this file is the single source of truth
# for the Zig version and checksums (AGENTS.md invariant 2).
#
# Checksums come from https://ziglang.org/download/index.json. A bump must
# update both, and the download fails the image build on any mismatch.
set -eu

ZIG_VERSION=0.17.1
ZIG_SHA256_X86_64=3581863e3cbcfd0fce0efc682ce7e9e93da96668a977791d356a26d2a7e9b17a
ZIG_SHA256_AARCH64=a1546d5646eb184437918d6635ca6b762a0e889eac09cef720ee7a1ed3fe7795

# ZIG_ARCH is passed by build.sh (x86_64 or aarch64) and must match the
# image's architecture (--platform).
zig_arch="${1:?usage: install-zig.sh x86_64|aarch64}"
case "${zig_arch}" in
  x86_64) zig_sha256="${ZIG_SHA256_X86_64}" ;;
  aarch64) zig_sha256="${ZIG_SHA256_AARCH64}" ;;
  *) echo "unsupported ZIG_ARCH: ${zig_arch}" >&2; exit 1 ;;
esac
if [ "$(uname -m)" != "${zig_arch}" ]; then
  echo "ZIG_ARCH=${zig_arch} does not match image arch $(uname -m)" >&2
  exit 1
fi

tarball="/tmp/zig.tar.xz"
curl -fsSL "https://ziglang.org/download/${ZIG_VERSION}/zig-${zig_arch}-linux-${ZIG_VERSION}.tar.xz" -o "${tarball}"
echo "${zig_sha256}  ${tarball}" | sha256sum -c -
tar -xJf "${tarball}" -C /opt
ln -s "/opt/zig-${zig_arch}-linux-${ZIG_VERSION}/zig" /usr/local/bin/zig
rm -f "${tarball}"
zig version
