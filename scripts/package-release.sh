#!/usr/bin/env bash
set -euo pipefail

# scripts/package-release.sh
# Builds, verifies, and packages the latest Release Windows Inc.app into dist/Windows-Inc-Latest.dmg.

SOURCE_APP="build/DerivedData/Build/Products/Release/Windows Inc.app"
DIST_DIR="dist"
DMG_FINAL="${DIST_DIR}/Windows-Inc-Latest.dmg"

echo "=================================================="
echo "Windows Inc (TACE) — Distribution Packaging"
echo "=================================================="

echo "Step 1: Building Release configuration..."
./scripts/build.sh release SWIFT_TREAT_WARNINGS_AS_ERRORS=YES

echo "Step 2: Verifying Release bundle..."
./scripts/verify-bundle.sh release
./scripts/smoke-test.sh release

VERSION=$(plutil -extract CFBundleShortVersionString raw "${SOURCE_APP}/Contents/Info.plist")
BUILD=$(plutil -extract CFBundleVersion raw "${SOURCE_APP}/Contents/Info.plist")
BUNDLE_ID=$(plutil -extract CFBundleIdentifier raw "${SOURCE_APP}/Contents/Info.plist")

echo "Verified Release candidate: ${BUNDLE_ID} v${VERSION} (Build ${BUILD})"

STAGING_DIR=$(mktemp -d)
TEMP_DMG=$(mktemp -u "${TMPDIR:-/tmp}/Windows-Inc-Latest-XXXXXX.dmg")
cleanup() {
    rm -rf "${STAGING_DIR}"
    rm -f "${TEMP_DMG}"
}
trap cleanup EXIT

mkdir -p "${DIST_DIR}"
touch "${DIST_DIR}/.metadata_never_index"

echo "Step 3: Preparing clean staging directory..."
ditto "${SOURCE_APP}" "${STAGING_DIR}/Windows Inc.app"
ln -s /Applications "${STAGING_DIR}/Applications"

# Double-check codesign of staged app before creating DMG
codesign --verify --deep --strict "${STAGING_DIR}/Windows Inc.app"

echo "Step 4: Creating compressed DMG (${DMG_FINAL})..."
hdiutil create \
    -volname "Windows Inc" \
    -srcfolder "${STAGING_DIR}" \
    -ov \
    -format UDZO \
    "${TEMP_DMG}" >/dev/null

echo "Step 5: Verifying DMG integrity..."
hdiutil verify "${TEMP_DMG}" >/dev/null

# Verify staging contained only Windows Inc.app and Applications symlink
ENTRY_COUNT=$(ls -1A "${STAGING_DIR}" | wc -l | tr -d '[:space:]')
if [ "${ENTRY_COUNT}" != "2" ]; then
    echo "ERROR: Unexpected files in DMG staging directory (count=${ENTRY_COUNT})" >&2
    exit 1
fi

# Atomically replace dist/Window-Inc-Latest.dmg and remove any older DMGs/ZIPs in dist/
for old_pkg in "${DIST_DIR}"/*.dmg "${DIST_DIR}"/*.zip "${DIST_DIR}"/*.pkg; do
    [ -e "${old_pkg}" ] || continue
    if [ "${old_pkg}" != "${DMG_FINAL}" ]; then
        rm -f "${old_pkg}"
    fi
done
mv -f "${TEMP_DMG}" "${DMG_FINAL}"

# Unregister staging/build bundles from LaunchServices
LSREG="/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister"
if [ -x "${LSREG}" ]; then
    REPO_ROOT=$(pwd)
    "${LSREG}" -u "${STAGING_DIR}/Windows Inc.app" >/dev/null 2>&1 || true
    "${LSREG}" -u "${REPO_ROOT}/${SOURCE_APP}" >/dev/null 2>&1 || true
fi

echo "=================================================="
echo "DISTRIBUTION PACKAGE READY"
echo "Package: ${DMG_FINAL}"
echo "Version: ${VERSION} (Build ${BUILD})"
echo "Bundle ID: ${BUNDLE_ID}"
echo "=================================================="
