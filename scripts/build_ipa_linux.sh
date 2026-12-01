#!/usr/bin/env bash
# Build an ad-hoc-signed iOS IPA on Linux using xtool and an Xcode-derived Swift SDK.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

for tool in actool ldid make xcodegen xtool; do
    command -v "$tool" >/dev/null || {
        echo "Missing required Linux build tool: $tool" >&2
        exit 1
    }
done

IOS_SDKROOT="${IOS_SDKROOT:-$(find "$HOME/.swiftpm/swift-sdks/darwin.artifactbundle" -type d -name 'iPhoneOS*.sdk' -print -quit)}"
if [ -z "$IOS_SDKROOT" ] || [ ! -d "$IOS_SDKROOT" ]; then
    echo "No iPhoneOS SDK found in ~/.swiftpm/swift-sdks/darwin.artifactbundle." >&2
    exit 1
fi
export IOS_SDKROOT

VERSION="${VERSION:-1.1}"
BUILD_NUMBER="${BUILD_NUMBER:-1}"
NCPU="$(getconf _NPROCESSORS_ONLN)"

scripts/fetch_firmware.sh
if [ ! -f ios/deps/lib/libslirp.a ]; then
    IOS_SDKROOT="$IOS_SDKROOT" bash scripts/build_ios_deps.sh device
fi
make -j"$NCPU" ios-lib IOS_SDKROOT="$IOS_SDKROOT"

ASSETS="$ROOT/build/linux-assets"
mkdir -p "$ASSETS"
actool "$ROOT/ios/Sources/Assets.xcassets" \
    --compile "$ASSETS" \
    --platform iphoneos \
    --minimum-deployment-target 17.0 \
    --app-icon AppIcon \
    --target-device iphone \
    --target-device ipad \
    --output-partial-info-plist "$ASSETS/partial.plist"

SPEC="$ROOT/ios/project-linux.yml"
STAGE="$(mktemp -d "$ROOT/build/ipa.XXXXXX")"
trap 'rm -f "$SPEC"; rm -rf "$STAGE"' EXIT
python3 - "$ROOT/ios/project.yml" "$SPEC" <<'PY'
from pathlib import Path
import sys

source = Path(sys.argv[1]).read_text()
assets = "      - path: Sources/Assets.xcassets\n"
signing = "        CODE_SIGN_STYLE: Automatic\n"
if source.count(assets) != 1 or source.count(signing) != 2:
    raise SystemExit("project.yml layout changed; update Linux project generation")
source = source.replace(assets, "")
source = source.replace(
    signing,
    signing + "        CODE_SIGNING_ALLOWED: NO\n        CODE_SIGNING_REQUIRED: NO\n",
)
Path(sys.argv[2]).write_text(source)
PY

(cd ios && xcodegen generate --quiet --spec project-linux.yml)
rm -rf ios/xtool/Paralleli.app
(cd ios && xtool dev build --configuration release --scheme Paralleli --triple arm64-apple-ios)

APP="$ROOT/ios/xtool/Paralleli.app"
INFO="$APP/Info.plist"
PARTIAL="$ASSETS/partial.plist"
if [ ! -d "$APP" ] || [ ! -f "$INFO" ] || [ ! -s "$ASSETS/Assets.car" ] || [ ! -f "$PARTIAL" ]; then
    echo "xtool or actool did not produce the expected app bundle and assets." >&2
    exit 1
fi

cp "$ASSETS/Assets.car" "$APP/Assets.car"
VERSION="$VERSION" BUILD_NUMBER="$BUILD_NUMBER" python3 - "$INFO" "$PARTIAL" <<'PY'
import os
import plistlib
import sys
from pathlib import Path

info_path, partial_path = map(Path, sys.argv[1:])
original = info_path.read_bytes()
info = plistlib.loads(original)
partial = plistlib.loads(partial_path.read_bytes())
for key in ("CFBundleIcons", "CFBundleIcons~ipad"):
    if key in partial:
        info[key] = partial[key]
info["CFBundleShortVersionString"] = os.environ["VERSION"]
info["CFBundleVersion"] = os.environ["BUILD_NUMBER"]
info_path.write_bytes(
    plistlib.dumps(
        info,
        fmt=plistlib.FMT_BINARY if original.startswith(b"bplist") else plistlib.FMT_XML,
    )
)
PY

ldid -S"$ROOT/ios/Paralleli.entitlements" "$APP/Paralleli"

mkdir -p "$STAGE/Payload" dist
cp -R "$APP" "$STAGE/Payload/Paralleli.app"
rm -f dist/Paralleli.ipa dist/Paralleli.zip
(cd "$STAGE" && zip -qry "$ROOT/dist/Paralleli.ipa" Payload)
(cd dist && zip -q Paralleli.zip Paralleli.ipa)
ls -lh dist/Paralleli.ipa dist/Paralleli.zip
