#!/usr/bin/env bash
set -euo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
UPSTREAM_REPO="https://github.com/ghostty-org/ghostty.git"
UPSTREAM_COMMIT="ef85c9cad60caa9b4a9f14fc06868b969e2d74d8"
# On macOS the engine runs in a VM that only sees shared host folders. Colima
# and Podman machine share just your home directory by default, so keep the
# work tree there instead of /tmp.
if [[ "$(uname -s)" == "Darwin" ]]; then
  WORK_DIR="${WORK_DIR:-${HOME}/Library/Caches/ghostty-rtl-work}"
else
  WORK_DIR="${WORK_DIR:-/tmp/ghostty-rtl-work}"
fi
DIST_DIR="${REPO_DIR}/dist"

# Container engine: Docker by default, Podman opt-in (CONTAINER_ENGINE=podman).
ENGINE="${CONTAINER_ENGINE:-docker}"
case "${ENGINE}" in
  docker | podman) ;;
  *)
    echo "error: CONTAINER_ENGINE must be 'docker' or 'podman' (got '${ENGINE}')" >&2
    exit 1
    ;;
esac

# Linux architecture of the produced binary. Defaults to the host CPU so Apple
# Silicon Macs build natively; set TARGET_ARCH=x86_64 to build for x86_64 Linux
# (runs emulated on arm64 hosts).
host_arch="$(uname -m)"
TARGET_ARCH="${TARGET_ARCH:-${host_arch}}"
case "${TARGET_ARCH}" in
  x86_64 | amd64) TARGET_ARCH="x86_64" PLATFORM="linux/amd64" ;;
  aarch64 | arm64) TARGET_ARCH="aarch64" PLATFORM="linux/arm64" ;;
  *)
    echo "error: unsupported TARGET_ARCH '${TARGET_ARCH}' (use x86_64 or aarch64)" >&2
    exit 1
    ;;
esac

IMAGE_NAME="ghostty-rtl-builder:f44-${TARGET_ARCH}"

# SELinux relabeling only applies on Linux hosts; Docker Desktop and Podman
# machine on macOS mount host folders without it.
VOL_OPT=""
[[ "$(uname -s)" == "Linux" ]] && VOL_OPT=":Z"

# The build runs as root in the container: Ghostty's tests look up the current
# user in /etc/passwd (os.passwd), which fails for an arbitrary --user UID.
# Rootless Podman maps container root to you, and on macOS the VM's file
# sharing writes files as you too. Rootful Docker on Linux would leave
# root-owned files, so hand them back with chown after each run.
RUN_USER_ARGS=()
if [[ "${ENGINE}" == "docker" && "$(uname -s)" == "Linux" ]]; then
  RUN_USER_ARGS=(-e "HOST_UID=$(id -u)" -e "HOST_GID=$(id -g)")
fi

require_engine() {
  if ! command -v "${ENGINE}" >/dev/null 2>&1; then
    echo "error: '${ENGINE}' not found. Install it, or set CONTAINER_ENGINE=docker|podman." >&2
    exit 1
  fi
  if ! "${ENGINE}" info >/dev/null 2>&1; then
    echo "error: '${ENGINE}' is installed but not running (start Docker Desktop / OrbStack / 'podman machine start')." >&2
    exit 1
  fi
}

build_image() {
  require_engine
  # Docker's legacy (non-BuildKit) builder ignores --platform for the base
  # image and always builds for the engine's own architecture. Fail early with
  # a clear message instead of the Containerfile's arch-mismatch check.
  if [[ "${ENGINE}" == "docker" ]] && ! docker buildx version >/dev/null 2>&1; then
    local engine_arch
    engine_arch="$(docker info --format '{{.Architecture}}' 2>/dev/null || true)"
    case "${engine_arch}" in
      x86_64 | amd64) engine_arch="x86_64" ;;
      aarch64 | arm64) engine_arch="aarch64" ;;
    esac
    if [[ -n "${engine_arch}" && "${engine_arch}" != "${TARGET_ARCH}" ]]; then
      echo "error: building a ${TARGET_ARCH} image on a ${engine_arch} Docker engine needs BuildKit (docker buildx)." >&2
      echo "       Docker Desktop and OrbStack include it; with Colima: brew install docker-buildx" >&2
      echo "       Or build on a ${TARGET_ARCH} machine, or drop TARGET_ARCH to build for ${engine_arch}." >&2
      exit 1
    fi
  fi
  "${ENGINE}" build \
    --platform "${PLATFORM}" \
    --build-arg "ZIG_ARCH=${TARGET_ARCH}" \
    -t "${IMAGE_NAME}" \
    -f "${REPO_DIR}/Containerfile" \
    "${REPO_DIR}"
}

ensure_image() {
  require_engine
  if ! "${ENGINE}" image inspect "${IMAGE_NAME}" >/dev/null 2>&1; then
    build_image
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
  local tty_args=()
  [[ -t 0 && -t 1 ]] && tty_args=(-it)
  "${ENGINE}" run --rm ${tty_args[@]+"${tty_args[@]}"} \
    --platform "${PLATFORM}" \
    ${RUN_USER_ARGS[@]+"${RUN_USER_ARGS[@]}"} \
    -v "${WORK_DIR}/src:/work/src${VOL_OPT}" \
    -v "${WORK_DIR}/zig-global-cache:/work/zig-cache${VOL_OPT}" \
    -v "${DIST_DIR}:/work/dist${VOL_OPT}" \
    -e ZIG_GLOBAL_CACHE_DIR=/work/zig-cache \
    -w /work/src \
    "${IMAGE_NAME}" \
    bash -c '
      if [ ! -f /work/src/build.zig ]; then
        echo "error: ${1} is empty inside the container: the container VM does not share that host folder." >&2
        echo "       Set WORK_DIR to a folder under your home directory, or share it in your Docker/Colima/Podman settings." >&2
        exit 1
      fi
      shift
      if [ -z "${HOST_UID:-}" ]; then
        exec "$@"
      fi
      status=0
      "$@" || status=$?
      chown -R "${HOST_UID}:${HOST_GID}" /work/src /work/zig-cache /work/dist
      exit "${status}"
    ' guard "${WORK_DIR}/src" "$@"
}

# --- Native macOS app (no container) -----------------------------------------
# The macOS app cannot be built in a container: it needs Xcode 26+ (with the
# Metal Toolchain) and Zig on a Mac. CI (.github/workflows/release.yml) does
# this on GitHub's macOS runners. It uses the coretext_harfbuzz font backend:
# CoreText finds and rasterizes fonts, HarfBuzz shapes, so the audited
# HarfBuzz RTL patches apply unchanged.
MACOS_ZIG_ARGS=(-Dfont-backend=coretext_harfbuzz)
MACOS_APP_NAME="Ghostty RTL"
MACOS_BUNDLE_ID="com.sahartich.ghostty-rtl"

require_macos_toolchain() {
  if [[ "$(uname -s)" != "Darwin" ]]; then
    echo "error: '${cmd}' only runs on macOS." >&2
    exit 1
  fi
  if ! command -v zig >/dev/null 2>&1; then
    echo "error: zig not found on PATH (Zig 0.17.x required)." >&2
    exit 1
  fi
  if ! xcodebuild -version >/dev/null 2>&1; then
    echo "error: full Xcode 26+ is required (Command Line Tools alone are not enough)." >&2
    exit 1
  fi
}

plist_set() {
  local plist="$1" key="$2" value="$3"
  /usr/libexec/PlistBuddy -c "Set :${key} ${value}" "${plist}" 2>/dev/null ||
    /usr/libexec/PlistBuddy -c "Add :${key} string ${value}" "${plist}"
}

macos_build() {
  require_macos_toolchain
  prepare_src
  (cd "${WORK_DIR}/src" && zig build -Doptimize=ReleaseFast "${MACOS_ZIG_ARGS[@]}" "$@")

  local app_src="${WORK_DIR}/src/macos/build/ReleaseLocal/Ghostty.app"
  local app_out="${DIST_DIR}/${MACOS_APP_NAME}.app"
  local plist="${app_out}/Contents/Info.plist"
  rm -rf "${app_out}"
  ditto "${app_src}" "${app_out}"

  # Own identity, so it installs next to stock Ghostty.app without sharing its
  # bundle ID or preferences.
  plist_set "${plist}" CFBundleIdentifier "${MACOS_BUNDLE_ID}"
  plist_set "${plist}" CFBundleName "${MACOS_APP_NAME}"
  plist_set "${plist}" CFBundleDisplayName "${MACOS_APP_NAME}"
  plist_set "${plist}" GhosttyRTLCommit "$(git -C "${REPO_DIR}" rev-parse HEAD)"
  # Never let Sparkle "update" this build to stock Ghostty: without the public
  # EdDSA key Sparkle refuses every update, and automatic checks stay off.
  /usr/libexec/PlistBuddy -c "Delete :SUPublicEDKey" "${plist}" 2>/dev/null || true
  /usr/libexec/PlistBuddy -c "Delete :SUEnableAutomaticChecks" "${plist}" 2>/dev/null || true
  /usr/libexec/PlistBuddy -c "Add :SUEnableAutomaticChecks bool false" "${plist}"

  # Info.plist changed, so re-sign the outer bundle (ad-hoc, keeping the
  # entitlements Xcode applied). Nested frameworks keep their signatures.
  codesign --force --sign - --preserve-metadata=entitlements,flags "${app_out}"
  codesign --verify --strict --verbose=1 "${app_out}"
  echo "==> Built: ${app_out}"
}

macos_test() {
  require_macos_toolchain
  prepare_src
  if [[ $# -gt 0 ]]; then
    (cd "${WORK_DIR}/src" && zig build test "${MACOS_ZIG_ARGS[@]}" "$@")
  else
    local filter
    for filter in hebrew font renderer config; do
      (cd "${WORK_DIR}/src" && zig build test "${MACOS_ZIG_ARGS[@]}" -Dtest-filter="${filter}" --summary all)
    done
  fi
}

cmd="${1:-build}"
shift || true

case "${cmd}" in
  macos | macos-test) echo "==> Native macOS build (font backend: coretext_harfbuzz)" ;;
  *) echo "==> Engine: ${ENGINE} | Target: linux/${TARGET_ARCH} | Image: ${IMAGE_NAME}" ;;
esac

case "${cmd}" in
  macos)
    macos_build "$@"
    ;;
  macos-test)
    macos_test "$@"
    ;;
  image)
    build_image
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
    echo "==> Built: ${DIST_DIR}/bin/ghostty (Linux ${TARGET_ARCH})"
    ;;
  check)
    ensure_image
    run_in_container bash -lc '
      set -euo pipefail
      ldd /work/dist/bin/ghostty | grep "not found" && exit 1 || true
      /work/dist/bin/ghostty --version
      /work/dist/bin/ghostty +validate-config
    '
    ;;
  shell)
    ensure_image
    prepare_src
    run_in_container bash
    ;;
  *)
    echo "Usage: [CONTAINER_ENGINE=docker|podman] [TARGET_ARCH=x86_64|aarch64] $0 {image|prepare|test|build|check|shell} [extra zig args...]" >&2
    echo "       $0 {macos|macos-test} [extra zig args...]   (native macOS app; needs Xcode 26+ and Zig)" >&2
    exit 1
    ;;
esac
