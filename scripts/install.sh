#!/usr/bin/env bash
set -euo pipefail

# scripts/install.sh
# Production Release build and safe local installation to ~/Applications/Windows Inc.app.

echo "=================================================="
echo "Windows Inc (TACE) — Release Build & Installation"
echo "=================================================="

# 1. Build Release configuration with warnings as errors
echo "Step 1: Building Release configuration..."
./scripts/build.sh release SWIFT_TREAT_WARNINGS_AS_ERRORS=YES

# 2. Verify Release bundle before touching installed copy
echo "Step 2: Verifying Release bundle structure..."
./scripts/verify-bundle.sh release

# 3. Smoke test Release build before touching installed copy
echo "Step 3: Running smoke test on Release build..."
./scripts/smoke-test.sh release

# 4. Safely stop running instances if active
for proc_name in "com.window.capture" "DOOM"; do
    if pgrep -x "${proc_name}" >/dev/null 2>&1; then
        echo "Stopping currently running ${proc_name} process..."
        pkill -x "${proc_name}" || true
        for _ in {1..10}; do
            if ! pgrep -x "${proc_name}" >/dev/null 2>&1; then
                break
            fi
            sleep 0.3
        done
    fi
done

# 5. Preserve WebKit sessions non-destructively from legacy identity (without deleting old data)
LEGACY_ID="com.tace.doom"
NEW_ID="com.window.capture"
if [ -d "${HOME}/Library/WebKit/${LEGACY_ID}" ] && [ ! -d "${HOME}/Library/WebKit/${NEW_ID}" ]; then
    echo "Migrating WebKit session storage (${LEGACY_ID} -> ${NEW_ID})..."
    mkdir -p "${HOME}/Library/WebKit"
    ditto "${HOME}/Library/WebKit/${LEGACY_ID}" "${HOME}/Library/WebKit/${NEW_ID}"
fi
if [ -e "${HOME}/Library/HTTPStorages/${LEGACY_ID}.binarycookies" ] && [ ! -e "${HOME}/Library/HTTPStorages/${NEW_ID}.binarycookies" ]; then
    mkdir -p "${HOME}/Library/HTTPStorages"
    ditto "${HOME}/Library/HTTPStorages/${LEGACY_ID}.binarycookies" "${HOME}/Library/HTTPStorages/${NEW_ID}.binarycookies"
fi

# 6. Destination setup in user home directory (preserves legacy ~/Applications/DOOM.app untouched)
TARGET_DIR="${HOME}/Applications"
TARGET_APP="${TARGET_DIR}/Windows Inc.app"
mkdir -p "${TARGET_DIR}"

SOURCE_APP="build/DerivedData/Build/Products/Release/Windows Inc.app"

# 7. Preserve previous Windows Inc working copy during installation
BACKUP_DIR=""
if [ -d "${TARGET_APP}" ]; then
    BACKUP_DIR=$(mktemp -d "${TARGET_DIR}/.windowsinc-backup-XXXXXX")
    ditto "${TARGET_APP}" "${BACKUP_DIR}/Windows Inc.app"
fi

rollback_on_failure() {
    if [ -n "${BACKUP_DIR}" ] && [ -d "${BACKUP_DIR}/Windows Inc.app" ]; then
        echo "WARNING: Installation step failed. Rolling back previous Windows Inc.app..." >&2
        rm -rf "${TARGET_APP}"
        ditto "${BACKUP_DIR}/Windows Inc.app" "${TARGET_APP}"
        rm -rf "${BACKUP_DIR}"
    fi
}
trap rollback_on_failure ERR

echo "Step 4: Installing to ${TARGET_APP}..."
rm -rf "${TARGET_APP}"
ditto "${SOURCE_APP}" "${TARGET_APP}"

# 8. Verify installed copy signature and bundle integrity
echo "Step 5: Verifying installed copy signature and bundle..."
codesign --verify --deep --strict "${TARGET_APP}"
./scripts/verify-bundle.sh "${TARGET_APP}"
./scripts/smoke-test.sh "${TARGET_APP}"

# 9. Keep LaunchServices pointing exclusively to canonical ~/Applications/Windows Inc.app
LSREG="/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister"
if [ -x "${LSREG}" ]; then
    REPO_ROOT=$(pwd)
    "${LSREG}" -u "${REPO_ROOT}/build/DerivedData/Build/Products/Debug/Windows Inc.app" >/dev/null 2>&1 || true
    "${LSREG}" -u "${REPO_ROOT}/build/DerivedData/Build/Products/Release/Windows Inc.app" >/dev/null 2>&1 || true
    "${LSREG}" -u "${REPO_ROOT}/build/DerivedData/Build/Products/Debug/Window Inc.app" >/dev/null 2>&1 || true
    "${LSREG}" -u "${REPO_ROOT}/build/DerivedData/Build/Products/Release/Window Inc.app" >/dev/null 2>&1 || true
    "${LSREG}" -u "${REPO_ROOT}/build/DerivedData/Build/Products/Debug/DOOM.app" >/dev/null 2>&1 || true
    "${LSREG}" -u "${REPO_ROOT}/build/DerivedData/Build/Products/Release/DOOM.app" >/dev/null 2>&1 || true
    "${LSREG}" -f "${TARGET_APP}" >/dev/null 2>&1 || true
fi

# Installation succeeded: clean up backup
trap - ERR
if [ -n "${BACKUP_DIR}" ] && [ -d "${BACKUP_DIR}" ]; then
    rm -rf "${BACKUP_DIR}"
fi

echo "=================================================="
echo "INSTALLATION SUCCESSFUL"
echo "Target: ${TARGET_APP}"
echo "Identifier: ${NEW_ID}"
echo "Executable / Process: com.window.capture"
echo "Architecture: arm64"
echo ""
echo "To launch Windows Inc:"
echo "  open \"${TARGET_APP}\""
echo "=================================================="
