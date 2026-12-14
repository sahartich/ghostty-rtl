#!/usr/bin/env bash
set -euo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
UPSTREAM_REPO="https://github.com/ghostty-org/ghostty.git"
UPSTREAM_COMMIT="ef85c9cad60caa9b4a9f14fc06868b969e2d74d8"
IMAGE_NAME="ghostty-rtl-builder:f44"
WORK_DIR="${WORK_DIR:-/tmp/ghostty-rtl-work}"
DIST_DIR="${REPO_DIR}/dist"

ensure_image() {
  if ! podman image exists "${IMAGE_NAME}"; then
    podman build -t "${IMAGE_NAME}" -f "${REPO_DIR}/Containerfile" "${REPO_DIR}"
  fi
}

prepare_src() {
  mkdir -p "${WORK_DIR}/zig-global-cache" "${DIST_DIR}"
  if [[ ! -d "${WORK_DIR}/src/.git" ]]; then
    git init "${WORK_DIR}/src"
    git -C "${WORK_DIR}/src" remote add origin "${UPSTREAM_REPO}"
  fi
  if ! git -C "${WORK_DIR}/src" cat-file -e "${UPSTREAM_COMMIT}^{commit}" 2>/dev/null; then
    git -C "${WORK_DIR}/src" fetch --depth=1 origin "${UPSTREAM_COMMIT}"
  fi
  git -C "${WORK_DIR}/src" checkout --force "${UPSTREAM_COMMIT}"
  git -C "${WORK_DIR}/src" clean -fdx -e .zig-cache

  for patch in "${REPO_DIR}"/patches/*.patch; do
    [[ -f "${patch}" ]] || continue
    echo "==> Applying $(basename "${patch}")"
    git -C "${WORK_DIR}/src" apply --check "${patch}"
    git -C "${WORK_DIR}/src" apply "${patch}"
  done
}

run_in_container() {
  podman run --rm \
    -v "${WORK_DIR}/src:/work/src:Z" \
    -v "${WORK_DIR}/zig-global-cache:/work/zig-cache:Z" \
    -v "${DIST_DIR}:/work/dist:Z" \
    -e ZIG_GLOBAL_CACHE_DIR=/work/zig-cache \
    -w /work/src \
    "${IMAGE_NAME}" \
    "$@"
}

cmd="${1:-build}"
shift || true

case "${cmd}" in
  image)
    podman build -t "${IMAGE_NAME}" -f "${REPO_DIR}/Containerfile" "${REPO_DIR}"
    ;;
  prepare)
    prepare_src
    ;;
  test)
    ensure_image
    prepare_src
    if [[ $# -gt 0 ]]; then
      run_in_container zig build test "$@"
    else
      run_in_container bash -lc '
        set -euo pipefail
        zig build test -Dtest-filter=font --summary all
        zig build test -Dtest-filter=renderer --summary all
        zig build test -Dtest-filter=config --summary all
      '
    fi
    ;;
  build)
    ensure_image
    prepare_src
    run_in_container zig build -Doptimize=ReleaseFast --prefix /work/dist "$@"
    echo "==> Built: ${DIST_DIR}/bin/ghostty"
    ;;
  shell)
    ensure_image
    prepare_src
    run_in_container bash
    ;;
  *)
    echo "Usage: $0 {image|prepare|test|build|shell} [extra zig args...]" >&2
    exit 1
    ;;
esac
