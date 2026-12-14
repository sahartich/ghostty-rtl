FROM registry.fedoraproject.org/fedora:44

ARG ZIG_VERSION=0.17.1
ARG ZIG_SHA256=3581863e3cbcfd0fce0efc682ce7e9e93da96668a977791d356a26d2a7e9b17a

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

RUN curl -fsSL "https://ziglang.org/download/${ZIG_VERSION}/zig-x86_64-linux-${ZIG_VERSION}.tar.xz" -o /tmp/zig.tar.xz \
  && echo "${ZIG_SHA256}  /tmp/zig.tar.xz" | sha256sum -c - \
  && tar -xJf /tmp/zig.tar.xz -C /opt \
  && ln -s "/opt/zig-x86_64-linux-${ZIG_VERSION}/zig" /usr/local/bin/zig \
  && rm -f /tmp/zig.tar.xz \
  && zig version

WORKDIR /work/src
