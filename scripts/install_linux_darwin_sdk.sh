#!/usr/bin/env bash
# Install a privately hosted, Xcode-derived Swift SDK artifact bundle.
set -euo pipefail

: "${DARWIN_SDK_URL:?Set the IOS_DARWIN_SDK_URL Actions secret to a private SDK archive URL.}"
: "${DARWIN_SDK_SHA256:?Set the IOS_DARWIN_SDK_SHA256 repository variable to the archive SHA-256.}"

if [[ ! "$DARWIN_SDK_SHA256" =~ ^[[:xdigit:]]{64}$ ]]; then
    echo "DARWIN_SDK_SHA256 must be a 64-character hexadecimal SHA-256." >&2
    exit 2
fi

SDK_DIR="$HOME/.swiftpm/swift-sdks"
SDK_BUNDLE="$SDK_DIR/darwin.artifactbundle"
if [ -d "$SDK_BUNDLE" ]; then
    echo "Darwin SDK already installed in $SDK_BUNDLE"
    exit 0
fi

mkdir -p "$SDK_DIR"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

curl -fL --retry 3 --progress-bar \
    -H "Accept: application/octet-stream" \
    -o "$TMP/darwin-sdk.tar.zst" "$DARWIN_SDK_URL"
printf '%s  %s\n' "$DARWIN_SDK_SHA256" "$TMP/darwin-sdk.tar.zst" | sha256sum --check
tar --zstd -C "$SDK_DIR" -xf "$TMP/darwin-sdk.tar.zst"

if [ ! -d "$SDK_BUNDLE" ]; then
    echo "Darwin SDK archive did not contain darwin.artifactbundle." >&2
    exit 1
fi

swift sdk list
