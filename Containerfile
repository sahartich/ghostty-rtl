FROM registry.fedoraproject.org/fedora:44

# Official Zig release, verified against https://ziglang.org/download/index.json.
# ZIG_ARCH is passed by build.sh (x86_64 or aarch64) and must match --platform.
ARG ZIG_VERSION=0.17.1
ARG ZIG_ARCH=x86_64
ARG ZIG_SHA256_X86_64=3581863e3cbcfd0fce0efc682ce7e9e93da96668a977791d356a26d2a7e9b17a
ARG ZIG_SHA256_AARCH64=a1546d5646eb184437918d6635ca6b762a0e889eac09cef720ee7a1ed3fe7795

RUN dnf install -y --setopt=install_weak_deps=False \
    blueprint-compiler \
    curl \
    fontconfig-devel \
    freetype-devel \
    gettext \
    git \
    gtk4-devel \
    gtk4-layer-shell-devel \
    harfbuzz-devel \
    libX11-devel \
    libadwaita-devel \
    libpng-devel \
    mesa-libEGL-devel \
    ncurses \
    oniguruma-devel \
    pixman-devel \
    pkgconf-pkg-config \
    tar \
    wayland-devel \
    xz \
    zlib-ng-compat-devel \
  && dnf clean all

RUN set -eu; \
  case "${ZIG_ARCH}" in \
    x86_64) zig_sha256="${ZIG_SHA256_X86_64}" ;; \
    aarch64) zig_sha256="${ZIG_SHA256_AARCH64}" ;; \
    *) echo "unsupported ZIG_ARCH: ${ZIG_ARCH}" >&2; exit 1 ;; \
  esac; \
  if [ "$(uname -m)" != "${ZIG_ARCH}" ]; then \
    echo "ZIG_ARCH=${ZIG_ARCH} does not match image arch $(uname -m)" >&2; exit 1; \
  fi; \
  curl -fsSL "https://ziglang.org/download/${ZIG_VERSION}/zig-${ZIG_ARCH}-linux-${ZIG_VERSION}.tar.xz" -o /tmp/zig.tar.xz; \
  echo "${zig_sha256}  /tmp/zig.tar.xz" | sha256sum -c -; \
  tar -xJf /tmp/zig.tar.xz -C /opt; \
  ln -s "/opt/zig-${ZIG_ARCH}-linux-${ZIG_VERSION}/zig" /usr/local/bin/zig; \
  rm -f /tmp/zig.tar.xz; \
  zig version

WORKDIR /work/src
