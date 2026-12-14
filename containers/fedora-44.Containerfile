FROM registry.fedoraproject.org/fedora:44

# Build dependencies: packaging/deps-fedora.txt (shared with native builds),
# plus curl to fetch Zig. The build context is the repo root, filtered by
# .dockerignore.
COPY packaging/deps-fedora.txt /tmp/deps.txt
RUN dnf install -y --setopt=install_weak_deps=False \
    curl $(sed 's/#.*//' /tmp/deps.txt) \
  && dnf clean all \
  && rm /tmp/deps.txt

# Official Zig release, SHA256-verified (version and checksums live in
# containers/install-zig.sh). ZIG_ARCH is passed by build.sh.
ARG ZIG_ARCH=x86_64
COPY containers/install-zig.sh /usr/local/sbin/install-zig.sh
RUN sh /usr/local/sbin/install-zig.sh "${ZIG_ARCH}"

WORKDIR /work/src
