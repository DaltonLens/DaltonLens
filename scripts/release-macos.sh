#!/bin/bash
# Build, sign and check the macOS app of a release. It does not publish anything.
# See docs/macos-release.md.
#
# Usage: scripts/release-macos.sh [commit]     (default: HEAD)

set -euo pipefail

SIGNING_IDENTITY=2802CD1D58D05EF96A177B40AA4F900DB0CADC33

fail() { echo "ERROR: $*" >&2; exit 1; }

REPO="$(cd "$(dirname "$0")/.." && pwd)"
COMMIT="$(git -C "$REPO" rev-parse --verify "${1:-HEAD}^{commit}")"
OUTPUT="$REPO/build/release-macos/DaltonLens-macOS.zip"

security find-identity -p codesigning | grep -q "$SIGNING_IDENTITY" \
    || fail "the signing key is not in the keychain, see docs/macos-release.md"

# Use a clean checkout, so that local changes do not end up in the release. The build also
# overwrites the libraries in deps/prebuilt.
WORK="$(mktemp -d "${TMPDIR:-/tmp}/daltonlens-release.XXXXXX")"
cleanup() {
    git -C "$REPO" worktree remove --force "$WORK/src" 2>/dev/null || true
    rm -rf "$WORK"
}
trap cleanup EXIT

echo "== Building $(git -C "$REPO" log -1 --format='%h %s' "$COMMIT")"
git -C "$REPO" worktree add --quiet --detach "$WORK/src" "$COMMIT"
cmake -G Ninja -S "$WORK/src" -B "$WORK/build" -DCMAKE_BUILD_TYPE=Release \
    "-DCMAKE_OSX_ARCHITECTURES=arm64;x86_64" \
    -DDALTONLENS_CODESIGN_IDENTITY="$SIGNING_IDENTITY"
cmake --build "$WORK/build" --target glfw-deps clip-deps
cmake --build "$WORK/build" --target all

echo "== Running the tests"
(cd "$WORK/build" && ctest --output-on-failure)

echo "== Creating the zip"
# The options leave out extended attributes. Otherwise unzip extracts them as ._ files
# inside the app, which breaks the signature.
ditto -c -k --norsrc --noextattr --keepParent \
    "$WORK/build/DaltonLens/macOS/DaltonLens.app" "$WORK/DaltonLens-macOS.zip"

echo "== Checking the content of the zip"
mkdir "$WORK/check"
unzip -q "$WORK/DaltonLens-macOS.zip" -d "$WORK/check"
APP="$WORK/check/DaltonLens.app"
codesign --verify --strict --verbose=2 \
    -R="identifier \"org.daltonlens.DaltonLens\" and certificate leaf = H\"$SIGNING_IDENTITY\"" "$APP" \
    || fail "wrong signature"
# The hardened runtime prevents other programs from using the permissions of DaltonLens.
SIGNATURE="$(codesign --display --verbose "$APP" 2>&1)"
[[ "$SIGNATURE" =~ flags=[^[:space:]]*runtime ]] || fail "the hardened runtime is not enabled"
lipo "$APP/Contents/MacOS/DaltonLens" -verify_arch arm64 x86_64 || fail "missing architecture"

mkdir -p "$(dirname "$OUTPUT")"
mv -f "$WORK/DaltonLens-macOS.zip" "$OUTPUT"

echo
echo "Version: $(plutil -extract CFBundleShortVersionString raw "$APP/Contents/Info.plist")"
echo "Commit:  $COMMIT"
echo "sha256:  $(shasum -a 256 "$OUTPUT" | cut -d ' ' -f 1)"
echo "Zip:     $OUTPUT"
