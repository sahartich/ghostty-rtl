FROM docker.io/library/ubuntu:26.10

# Build dependencies: packaging/deps-ubuntu.txt (shared with native builds),
# plus curl to fetch Zig. The build context is the repo root, filtered by
# .dockerignore.
ARG DEBIAN_FRONTEND=noninteractive
COPY packaging/deps-ubuntu.txt /tmp/deps.txt
RUN apt-get update \
  && apt-get install -y --no-install-recommends \
    curl $(sed 's/#.*//' /tmp/deps.txt) \
  && rm -rf /var/lib/apt/lists/* /tmp/deps.txt

# Official Zig release, SHA256-verified (version and checksums live in
# containers/install-zig.sh). ZIG_ARCH is passed by build.sh.
ARG ZIG_ARCH=x86_64
COPY containers/install-zig.sh /usr/local/sbin/install-zig.sh
RUN sh /usr/local/sbin/install-zig.sh "${ZIG_ARCH}"

WORKDIR /work/src
