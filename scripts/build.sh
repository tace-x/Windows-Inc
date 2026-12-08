#!/usr/bin/env bash
set -euo pipefail

# scripts/build.sh [debug|release] [extra xcodebuild args...]

CONFIG_RAW="${1:-debug}"
shift || true

case "${CONFIG_RAW}" in
    [Dd][Ee][Bb][Uu][Gg])
        CONFIGURATION="Debug"
        ;;
    [Rr][Ee][Ll][Ee][Aa][Ss][Ee])
        CONFIGURATION="Release"
        ;;
    *)
        echo "Unknown configuration: ${CONFIG_RAW}. Use 'debug' or 'release'." >&2
        exit 1
        ;;
esac

echo "Building Windows Inc (${CONFIGURATION})..."

mkdir -p build/DerivedData
touch build/.metadata_never_index

BUILD_VERSION_ARGS=()
if command -v git >/dev/null 2>&1 && git rev-parse --is-inside-work-tree >/dev/null 2>&1; then
    GIT_COMMIT=$(git rev-parse --short HEAD 2>/dev/null || true)
    GIT_COUNT=$(git rev-list --count HEAD 2>/dev/null || true)
    MARKETING_VER=$(grep -E '^MARKETING_VERSION[[:space:]]*=' Config/DOOM.xcconfig | head -n1 | cut -d= -f2 | tr -d '[:space:]')
    if [ -n "${GIT_COUNT}" ] && [ -n "${GIT_COMMIT}" ]; then
        BUILD_VERSION_ARGS+=("CURRENT_PROJECT_VERSION=${GIT_COUNT}")
        BUILD_VERSION_ARGS+=("DOOM_BUILD_COMMIT=${GIT_COMMIT}")
        BUILD_VERSION_ARGS+=("DOOM_BUILD_INFO=Version ${MARKETING_VER:-0.1.0} (Build ${GIT_COUNT}, commit ${GIT_COMMIT}, ${CONFIGURATION})")
    fi
fi

xcodebuild \
    -project DOOM.xcodeproj \
    -scheme DOOM \
    -configuration "${CONFIGURATION}" \
    -derivedDataPath build/DerivedData \
    build \
    ${BUILD_VERSION_ARGS[@]+"${BUILD_VERSION_ARGS[@]}"} \
    "$@"

APP_PATH="build/DerivedData/Build/Products/${CONFIGURATION}/Windows Inc.app"
if [ ! -d "${APP_PATH}" ]; then
    echo "Build failed: ${APP_PATH} does not exist" >&2
    exit 1
fi

echo "Build succeeded: ${APP_PATH}"
