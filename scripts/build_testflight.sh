#!/usr/bin/env bash

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(dirname "${SCRIPT_DIR}")"
RN_DIR="${PROJECT_DIR}/.jac/mobile-rn"
BUILD_PROFILE="${TYYLI_EAS_BUILD_PROFILE:-production}"
AUTO_SUBMIT="${TYYLI_EAS_AUTO_SUBMIT:-true}"
MODE="build"

if [[ "${1:-}" == "--inspect" ]]; then
  MODE="inspect"
  shift
fi

for required_command in jac npx rsync; do
  if ! command -v "${required_command}" >/dev/null 2>&1; then
    echo "Required command not found: ${required_command}"
    exit 1
  fi
done

echo "Compiling the latest Jac mobile app..."
cd "${PROJECT_DIR}"
jac clean --cache --force >/dev/null 2>&1 || true
jac run --no-takeover scripts/compile_mobile.jac
jac run --no-takeover scripts/ensure_expo_sdk_58.jac
"${SCRIPT_DIR}/check_mobile_js.sh"

for required_path in package.json app.json eas.json .easignore node_modules; do
  if [[ ! -e "${RN_DIR}/${required_path}" ]]; then
    echo "Generated mobile app is missing ${required_path}."
    echo "Run 'jac setup' and try again."
    exit 1
  fi
done

TEMP_PARENT="${TMPDIR:-/tmp}"
TEMP_PARENT="${TEMP_PARENT%/}"
STAGING_DIR="$(mktemp -d "${TEMP_PARENT}/tyyli-eas.XXXXXX")"
INSPECT_DIR=""

cleanup() {
  if [[ "${TYYLI_KEEP_EAS_STAGING:-false}" == "true" ]]; then
    echo "Kept EAS staging directory: ${STAGING_DIR}"
    return
  fi

  if [[ -d "${STAGING_DIR}" && "$(basename "${STAGING_DIR}")" == tyyli-eas.* ]]; then
    rm -rf -- "${STAGING_DIR}"
  fi
  if [[ -n "${INSPECT_DIR}" && -d "${INSPECT_DIR}" && "$(basename "${INSPECT_DIR}")" == tyyli-eas.*.inspect ]]; then
    rm -rf -- "${INSPECT_DIR}"
  fi
}
trap cleanup EXIT INT TERM

echo "Preparing an independent EAS project at ${STAGING_DIR}..."
rsync -a \
  --exclude-from="${RN_DIR}/.easignore" \
  "${RN_DIR}/" \
  "${STAGING_DIR}/"

# EAS resolves Expo config plugins before it creates the upload archive. Link
# the installed packages for that local check; .easignore keeps this link out
# of the archive, and EAS installs clean dependencies in the cloud.
ln -s "${RN_DIR}/node_modules" "${STAGING_DIR}/node_modules"

if [[ ! -f "${STAGING_DIR}/package.json" ]]; then
  echo "EAS staging failed: package.json is not at the project root."
  exit 1
fi

cd "${STAGING_DIR}"

if [[ "${MODE}" == "inspect" ]]; then
  INSPECT_DIR="${STAGING_DIR}.inspect"
  echo "Inspecting the EAS archive without starting a paid build..."
  EAS_NO_VCS=1 \
    EAS_BUILD_NO_EXPO_GO_WARNING=true \
    npx eas-cli@latest build:inspect \
      --platform ios \
      --stage archive \
      --profile "${BUILD_PROFILE}" \
      --output "${INSPECT_DIR}"

  if [[ ! -f "${INSPECT_DIR}/package.json" ]]; then
    echo "Archive inspection failed: package.json is not at the archive root."
    exit 1
  fi

  echo "EAS archive structure is valid. No cloud build was started."
  exit 0
fi

EAS_ARGS=(
  build
  --platform ios
  --profile "${BUILD_PROFILE}"
)

if [[ "${AUTO_SUBMIT}" == "true" ]]; then
  EAS_ARGS+=(--auto-submit)
fi

echo "Starting the iOS ${BUILD_PROFILE} build..."
if [[ "${AUTO_SUBMIT}" == "true" ]]; then
  echo "The successful build will be submitted to TestFlight automatically."
fi

EAS_NO_VCS=1 \
  EAS_BUILD_NO_EXPO_GO_WARNING=true \
  npx eas-cli@latest "${EAS_ARGS[@]}" "$@"
