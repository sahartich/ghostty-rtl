#!/usr/bin/env bash
# The inline `bash -c '...'` scripts are single-quoted on purpose: their
# variables expand inside the container or subshell, not here.
# shellcheck disable=SC2016
set -euo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
UPSTREAM_REPO="https://github.com/ghostty-org/ghostty.git"
UPSTREAM_COMMIT="ef85c9cad60caa9b4a9f14fc06868b969e2d74d8"
HOST_OS="$(uname -s)"
# On macOS the engine runs in a VM that only sees shared host folders. Colima
# and Podman machine share just your home directory by default, so keep the
# work tree there instead of /tmp.
if [[ "${HOST_OS}" == "Darwin" ]]; then
  WORK_DIR="${WORK_DIR:-${HOME}/Library/Caches/ghostty-rtl-work}"
else
  WORK_DIR="${WORK_DIR:-/tmp/ghostty-rtl-work}"
fi
DIST_DIR="${REPO_DIR}/dist"
VERSION="$(tr -d '[:space:]' < "${REPO_DIR}/VERSION")"
# -Dcpu=baseline: released binaries must run on any CPU of the architecture,
# not just the build machine's (Ghostty's PACKAGING.md recommendation).
ZIG_BUILD_ARGS=(-Doptimize=ReleaseFast -Dcpu=baseline)

cmd="${1:-build}"
shift || true
# DISTRO as the user set it, before the container-mode default fills it in.
DISTRO_REQUESTED="${DISTRO:-}"

host_arch="$(uname -m)"
case "${host_arch}" in
  arm64) host_arch="aarch64" ;;
  amd64) host_arch="x86_64" ;;
esac

# --- Build mode ----------------------------------------------------------------
# BUILD_MODE=native (default): Linux commands run zig build directly on this
# Fedora or Ubuntu host, with the packages from `./build.sh deps` and Zig on
# PATH. BUILD_MODE=container: they run in the builder image (Docker, or
# Podman with CONTAINER_ENGINE=podman), which pins every tool; CI uses this
# for release packages. `image` and `shell` always use the container. A Mac
# can't build Linux binaries natively, so there Linux commands always use it.
BUILD_MODE="${BUILD_MODE:-native}"
case "${BUILD_MODE}" in
  native | container) ;;
  *)
    echo "error: BUILD_MODE must be 'native' or 'container' (got '${BUILD_MODE}')" >&2
    exit 1
    ;;
esac
LINUX_CMD=false
case "${cmd}" in
  image | shell) BUILD_MODE="container" ;;
  test | build | check | package)
    LINUX_CMD=true
    if [[ "${BUILD_MODE}" == "native" && "${HOST_OS}" != "Linux" ]]; then
      echo "note: native Linux builds are impossible on ${HOST_OS}; using BUILD_MODE=container."
      BUILD_MODE="container"
    fi
    ;;
esac

# --- Distribution and architecture ---------------------------------------------
# Supported Linux distributions, one deps list and Containerfile each.
#   fedora: Fedora 44
#   ubuntu: Ubuntu 26.10, not 26.04 LTS: a Ghostty git checkout needs
#           blueprint-compiler >= 0.20.0, and 26.04 ships 0.19.0.
distro_settings() {
  case "${DISTRO}" in
    fedora) SUPPORTED_ID="fedora44" IMAGE_TAG="f44" CONTAINERFILE="fedora-44.Containerfile" ;;
    ubuntu) SUPPORTED_ID="ubuntu26.10" IMAGE_TAG="ubuntu26.10" CONTAINERFILE="ubuntu-26.10.Containerfile" ;;
    *)
      echo "error: unsupported DISTRO '${DISTRO}' (use fedora or ubuntu)" >&2
      exit 1
      ;;
  esac
}

# Native builds are for the host's own distribution, read from /etc/os-release.
detect_host_distro() {
  local os_id os_version
  # shellcheck source=/dev/null
  os_id="$(. /etc/os-release && echo "${ID:-}")"
  # shellcheck source=/dev/null
  os_version="$(. /etc/os-release && echo "${VERSION_ID:-}")"
  case "${os_id}" in
    fedora | ubuntu) ;;
    *)
      echo "error: native builds support Fedora and Ubuntu; this host is '${os_id:-unknown}'." >&2
      echo "       Use BUILD_MODE=container (Docker or Podman), or install the equivalents of" >&2
      echo "       packaging/deps-fedora.txt or packaging/deps-ubuntu.txt and Zig yourself." >&2
      exit 1
      ;;
  esac
  if [[ -n "${DISTRO:-}" && "${DISTRO}" != "${os_id}" ]]; then
    echo "error: DISTRO=${DISTRO} doesn't match this ${os_id} host; native builds target the host." >&2
    echo "       Use BUILD_MODE=container to build for ${DISTRO}." >&2
    exit 1
  fi
  DISTRO="${os_id}"
  DISTRO_ID="${os_id}${os_version}"
}

if ${LINUX_CMD} && [[ "${BUILD_MODE}" == "native" ]]; then
  detect_host_distro
  distro_settings
  if [[ "${DISTRO_ID}" != "${SUPPORTED_ID}" ]]; then
    echo "warning: ghostty-rtl is tested on ${SUPPORTED_ID}; building on ${DISTRO_ID} may fail." >&2
  fi
  if [[ -n "${TARGET_ARCH:-}" && "${TARGET_ARCH}" != "${host_arch}" ]]; then
    echo "error: native builds are for the host CPU (${host_arch}); use BUILD_MODE=container for TARGET_ARCH=${TARGET_ARCH}." >&2
    exit 1
  fi
  TARGET_ARCH="${host_arch}"
else
  DISTRO="${DISTRO:-fedora}"
  distro_settings
  DISTRO_ID="${SUPPORTED_ID}"
  # Linux architecture of the produced binary. Defaults to the host CPU so
  # Apple Silicon Macs build natively; set TARGET_ARCH=x86_64 to build for
  # x86_64 Linux (runs emulated on arm64 hosts).
  TARGET_ARCH="${TARGET_ARCH:-${host_arch}}"
fi
case "${TARGET_ARCH}" in
  x86_64 | amd64) TARGET_ARCH="x86_64" PLATFORM="linux/amd64" ;;
  aarch64 | arm64) TARGET_ARCH="aarch64" PLATFORM="linux/arm64" ;;
  *)
    echo "error: unsupported TARGET_ARCH '${TARGET_ARCH}' (use x86_64 or aarch64)" >&2
    exit 1
    ;;
esac

IMAGE_NAME="ghostty-rtl-builder:${IMAGE_TAG}-${TARGET_ARCH}"
# Per-distro/arch outputs, so builds never overwrite each other:
#   dist/<distro-id>-<arch>/  `build` install tree (bin/ghostty, share/...)
#   dist/packages/            `package` artifacts for every distro/arch
OUT_NAME="${DISTRO_ID}-${TARGET_ARCH}"
# Zig's per-project cache, kept apart per mode/distro/arch: the build links
# against the system libraries, which differ between them.
LOCAL_CACHE="${WORK_DIR}/zig-local-cache/${BUILD_MODE}-${OUT_NAME}"

# Where the source, outputs and packaging scripts are, as the build sees them.
if [[ "${BUILD_MODE}" == "container" ]]; then
  DIST_PATH="/work/dist" PKG_PATH="/work/packaging"
else
  DIST_PATH="${DIST_DIR}" PKG_PATH="${REPO_DIR}/packaging"
fi

# --- Container mode ------------------------------------------------------------
# Container engine: Docker by default, Podman opt-in (CONTAINER_ENGINE=podman).
ENGINE="${CONTAINER_ENGINE:-docker}"
case "${ENGINE}" in
  docker | podman) ;;
  *)
    echo "error: CONTAINER_ENGINE must be 'docker' or 'podman' (got '${ENGINE}')" >&2
    exit 1
    ;;
esac

# SELinux relabeling only applies on Linux hosts; Docker Desktop and Podman
# machine on macOS mount host folders without it.
VOL_OPT=""
RO_VOL_OPT=":ro"
if [[ "${HOST_OS}" == "Linux" ]]; then
  VOL_OPT=":Z"
  RO_VOL_OPT=":ro,Z"
fi

# The build runs as root in the container: Ghostty's tests look up the current
# user in /etc/passwd (os.passwd), which fails for an arbitrary --user UID.
# Rootless Podman maps container root to you, and on macOS the VM's file
# sharing writes files as you too. Rootful Docker on Linux would leave
# root-owned files, so hand them back with chown after each run.
RUN_USER_ARGS=()
if [[ "${ENGINE}" == "docker" && "${HOST_OS}" == "Linux" ]]; then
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
  # The build context is the repo root, filtered by .dockerignore.
  "${ENGINE}" build \
    --platform "${PLATFORM}" \
    --build-arg "ZIG_ARCH=${TARGET_ARCH}" \
    -t "${IMAGE_NAME}" \
    -f "${REPO_DIR}/containers/${CONTAINERFILE}" \
    "${REPO_DIR}"
}

ensure_image() {
  require_engine
  if ! "${ENGINE}" image inspect "${IMAGE_NAME}" >/dev/null 2>&1; then
    build_image
  fi
}

prepare_src() {
  mkdir -p "${WORK_DIR}/zig-global-cache" "${LOCAL_CACHE}" "${DIST_DIR}"
  if [[ ! -d "${WORK_DIR}/src/.git" ]]; then
    git init "${WORK_DIR}/src"
    git -C "${WORK_DIR}/src" remote add origin "${UPSTREAM_REPO}"
  fi
  if ! git -C "${WORK_DIR}/src" cat-file -e "${UPSTREAM_COMMIT}^{commit}" 2>/dev/null; then
    git -C "${WORK_DIR}/src" fetch --depth=1 origin "${UPSTREAM_COMMIT}"
  fi
  git -C "${WORK_DIR}/src" checkout --force "${UPSTREAM_COMMIT}"
  # Keep Zig's caches: .zig-cache, and zig-pkg/, where Zig 0.17 unpacks the
  # (content-addressed) dependencies. Deleting zig-pkg/ makes every build a
  # full rebuild.
  git -C "${WORK_DIR}/src" clean -fdx -e .zig-cache -e zig-pkg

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
    -v "${LOCAL_CACHE}:/work/zig-local-cache${VOL_OPT}" \
    -v "${DIST_DIR}:/work/dist${VOL_OPT}" \
    -v "${REPO_DIR}/packaging:/work/packaging${RO_VOL_OPT}" \
    -e ZIG_GLOBAL_CACHE_DIR=/work/zig-cache \
    -e ZIG_LOCAL_CACHE_DIR=/work/zig-local-cache \
    -e "PKG_VERSION=${VERSION}" \
    -e "PKG_DISTRO=${DISTRO}" \
    -e "PKG_DISTRO_ID=${DISTRO_ID}" \
    -e "PKG_ARCH=${TARGET_ARCH}" \
    -e "PKG_UPSTREAM_COMMIT=${UPSTREAM_COMMIT}" \
    -e "PKG_DIR=${PKG_PATH}" \
    -e "PKG_OUT=${DIST_PATH}/packages" \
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
      chown -R "${HOST_UID}:${HOST_GID}" /work/src /work/zig-cache /work/zig-local-cache /work/dist
      exit "${status}"
    ' guard "${WORK_DIR}/src" "$@"
}

# --- Native mode ---------------------------------------------------------------
# Zig version and checksums have one home: containers/install-zig.sh.
ZIG_VERSION="$(sed -n 's/^ZIG_VERSION=//p' "${REPO_DIR}/containers/install-zig.sh")"
ZIG_SERIES="${ZIG_VERSION%.*}"

# Native mode never downloads Zig: it must already be on PATH.
require_native_tools() {
  local have=""
  command -v zig >/dev/null 2>&1 && have="$(zig version)"
  case "${have}" in
    "${ZIG_SERIES}".*) ;;
    *)
      echo "error: native builds need Zig ${ZIG_SERIES}.x on PATH (found: ${have:-none})." >&2
      echo "       Install the official release: download" >&2
      echo "         https://ziglang.org/download/${ZIG_VERSION}/zig-${TARGET_ARCH}-linux-${ZIG_VERSION}.tar.xz" >&2
      echo "       check its SHA256 against https://ziglang.org/download/index.json (also pinned" >&2
      echo "       in containers/install-zig.sh), extract it and add the folder to PATH." >&2
      echo "       A distro or Homebrew zig package works too, if it is ${ZIG_SERIES}.x." >&2
      echo "       Or build in a container: BUILD_MODE=container $0 ${cmd}" >&2
      exit 1
      ;;
  esac
  local tool missing=()
  for tool in "$@"; do
    command -v "${tool}" >/dev/null 2>&1 || missing+=("${tool}")
  done
  if [[ ${#missing[@]} -gt 0 ]]; then
    echo "error: missing ${missing[*]}. Install the build dependencies with: $0 deps --install" >&2
    exit 1
  fi
}

run_native() {
  (
    cd "${WORK_DIR}/src"
    export ZIG_GLOBAL_CACHE_DIR="${WORK_DIR}/zig-global-cache"
    export ZIG_LOCAL_CACHE_DIR="${LOCAL_CACHE}"
    export PKG_VERSION="${VERSION}" PKG_DISTRO="${DISTRO}" PKG_DISTRO_ID="${DISTRO_ID}"
    export PKG_ARCH="${TARGET_ARCH}" PKG_UPSTREAM_COMMIT="${UPSTREAM_COMMIT}"
    export PKG_DIR="${PKG_PATH}" PKG_OUT="${DIST_PATH}/packages"
    "$@"
  )
}

# Runs a command on the patched source tree, in the container or natively.
run_linux() {
  if [[ "${BUILD_MODE}" == "container" ]]; then
    run_in_container "$@"
  else
    run_native "$@"
  fi
}

# Sets things up for a Linux command: the image (container mode) or the
# host tools (native mode), then the patched source unless told otherwise.
setup_linux() {
  local tools=(git blueprint-compiler pkg-config msgfmt)
  if [[ "${cmd}" == "package" ]]; then
    case "${DISTRO}" in
      fedora) tools+=(rpmbuild) ;;
      ubuntu) tools+=(dpkg-shlibdeps dpkg-deb) ;;
    esac
  fi
  if [[ "${BUILD_MODE}" == "container" ]]; then
    ensure_image
  else
    require_native_tools "${tools[@]}"
  fi
  [[ "${1:-}" == "--no-prepare" ]] || prepare_src
}

# `./build.sh deps [--install]`: the package-manager command that installs
# packaging/deps-<distro>.txt, the same list the builder image uses.
deps_command() {
  local install=false
  [[ "${1:-}" == "--install" ]] && install=true
  if [[ "${HOST_OS}" == "Linux" ]]; then
    DISTRO="${DISTRO_REQUESTED}"
    detect_host_distro
  elif ${install}; then
    echo "error: 'deps --install' installs Linux packages; run it on Fedora or Ubuntu." >&2
    exit 1
  fi
  local pkgs=() pkg
  # One package name per word; comments stripped.
  # shellcheck disable=SC2013
  for pkg in $(sed 's/#.*//' "${REPO_DIR}/packaging/deps-${DISTRO}.txt"); do
    pkgs+=("${pkg}")
  done
  local sudo=()
  [[ "$(id -u)" -ne 0 ]] && sudo=(sudo)
  local install_cmd update_cmd=()
  case "${DISTRO}" in
    fedora) install_cmd=(dnf install --setopt=install_weak_deps=False "${pkgs[@]}") ;;
    ubuntu)
      update_cmd=(apt-get update)
      install_cmd=(apt-get install --no-install-recommends "${pkgs[@]}")
      ;;
  esac
  echo "# Build dependencies for ${DISTRO} (packaging/deps-${DISTRO}.txt):"
  [[ ${#update_cmd[@]} -gt 0 ]] && echo "${sudo[*]+${sudo[*]} }${update_cmd[*]}"
  echo "${sudo[*]+${sudo[*]} }${install_cmd[*]}"
  echo "# Plus Zig ${ZIG_SERIES}.x on PATH (not installed by this command): see"
  echo "# https://ziglang.org/download/ and containers/install-zig.sh for the checksums."
  if ${install}; then
    if [[ ${#update_cmd[@]} -gt 0 ]]; then
      ${sudo[@]+"${sudo[@]}"} "${update_cmd[@]}"
    fi
    ${sudo[@]+"${sudo[@]}"} "${install_cmd[@]}"
  fi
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
    # Not the whole `font` suite: upstream's "emoji modifier implies emoji
    # presentation" test fails on stock Ghostty with coretext_harfbuzz too.
    # Bengali needs Arial Unicode MS, so it only runs here, on macOS.
    for filter in hebrew arabic Bengali Chakma renderer config; do
      (cd "${WORK_DIR}/src" && zig build test "${MACOS_ZIG_ARGS[@]}" -Dtest-filter="${filter}" --summary all)
    done
  fi
}

case "${cmd}" in
  macos | macos-test) echo "==> Native macOS build (font backend: coretext_harfbuzz)" ;;
  image | shell | test | build | check | package)
    if [[ "${BUILD_MODE}" == "container" ]]; then
      echo "==> Mode: container | Engine: ${ENGINE} | Distro: ${DISTRO_ID} | Target: linux/${TARGET_ARCH} | Image: ${IMAGE_NAME}"
    else
      echo "==> Mode: native | Distro: ${DISTRO_ID} | Target: linux/${TARGET_ARCH}"
    fi
    ;;
esac

case "${cmd}" in
  macos)
    macos_build "$@"
    ;;
  macos-test)
    macos_test "$@"
    ;;
  deps)
    deps_command "$@"
    ;;
  image)
    build_image
    ;;
  prepare)
    prepare_src
    ;;
  test)
    setup_linux
    if [[ $# -gt 0 ]]; then
      run_linux zig build test "$@"
    else
      run_linux bash -c '
        set -euo pipefail
        zig build test -Dtest-filter=font --summary all
        zig build test -Dtest-filter=renderer --summary all
        zig build test -Dtest-filter=config --summary all
      '
    fi
    ;;
  build)
    setup_linux
    run_linux zig build "${ZIG_BUILD_ARGS[@]}" --prefix "${DIST_PATH}/${OUT_NAME}" "$@"
    echo "==> Built: ${DIST_DIR}/${OUT_NAME}/bin/ghostty"
    ;;
  check)
    setup_linux --no-prepare
    # An empty config dir, so a native check doesn't validate your own config.
    run_linux bash -c '
      set -euo pipefail
      exe="$1"
      if [ ! -x "${exe}" ]; then
        echo "error: ${exe} not found; run ./build.sh build first (same DISTRO and TARGET_ARCH)." >&2
        exit 1
      fi
      ldd "${exe}" | grep "not found" && exit 1 || true
      "${exe}" --version
      cfg="$(mktemp -d)"
      XDG_CONFIG_HOME="${cfg}" "${exe}" +validate-config
      rm -rf "${cfg}"
    ' check "${DIST_PATH}/${OUT_NAME}/bin/ghostty"
    ;;
  package)
    setup_linux
    run_linux bash "${PKG_PATH}/package.sh" "${ZIG_BUILD_ARGS[@]}" "$@"
    ;;
  shell)
    ensure_image
    prepare_src
    run_in_container bash
    ;;
  *)
    cat >&2 <<USAGE
Usage: [BUILD_MODE=native|container] [DISTRO=fedora|ubuntu] [TARGET_ARCH=x86_64|aarch64] \\
       [CONTAINER_ENGINE=docker|podman] $0 <command> [extra zig args...]

Linux commands:
  deps [--install]  print (or run, via sudo) the dnf/apt command for the build dependencies
  test              run the font, renderer and config suites (or: test <zig args>)
  build             build into dist/<distro-id>-<arch>/ (e.g. dist/fedora44-x86_64/)
  check             sanity-check that build: linkage, --version, +validate-config
  package           .rpm (Fedora) or .deb (Ubuntu), plus .tar.gz, into dist/packages/
  prepare           fetch the pinned upstream commit and apply patches/ in WORK_DIR
  image             build the builder image (ghostty-rtl-builder:<distro>-<arch>)
  shell             open a shell in the builder image with the patched source

BUILD_MODE=native (default) builds on this Fedora 44 or Ubuntu 26.10 host: it
needs the packages from 'deps' and Zig ${ZIG_SERIES}.x on PATH. BUILD_MODE=container
builds in Docker/Podman instead; only then do DISTRO (default fedora), TARGET_ARCH
(default: host CPU) and CONTAINER_ENGINE (default docker) apply. On macOS, Linux
commands always use the container. WORK_DIR (sources, Zig caches) defaults to
~/Library/Caches/ghostty-rtl-work on macOS, /tmp/ghostty-rtl-work elsewhere.

macOS app (native, needs Xcode 26+ and Zig):
  $0 {macos|macos-test} [extra zig args...]
USAGE
    exit 1
    ;;
esac
