#!/bin/bash
# Copyright (C) 2026 DoubleYellow-key
# SPDX-License-Identifier: GPL-3.0-only

set -euo pipefail
cd "$(dirname "$0")"
TEMP_BUILD=$(mktemp -d "${TMPDIR:-/tmp}/cove-build.XXXXXXXX")
trap 'rm -rf "$TEMP_BUILD"' EXIT
APP="$TEMP_BUILD/Cove.app"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources" "$TEMP_BUILD/Cove.iconset"
export CLANG_MODULE_CACHE_PATH="${TMPDIR:-/tmp}/Cove-Modules"
swift Tools/Icon.swift "$TEMP_BUILD/Cove.iconset" "$APP/Contents/Resources/Cove.icns"
cp "$TEMP_BUILD/Cove.iconset/icon_128x128@2x.png" "$APP/Contents/Resources/Mark.png"
for lang in en zh-Hans; do
    mkdir -p "$APP/Contents/Resources/$lang.lproj"
    cp Resources/"$lang".lproj/*.strings "$APP/Contents/Resources/$lang.lproj/"
done
cp Info.plist "$APP/Contents/Info.plist"
cp LICENSE "$APP/Contents/Resources/LICENSE.txt"
MACOSX_DEPLOYMENT_TARGET=14.0 rustc --edition 2021 --crate-type staticlib -C opt-level=3 -C panic=abort Engine/scan.rs -o "$TEMP_BUILD/libscan.a"
swiftc -import-objc-header Engine/Scan.h "$TEMP_BUILD/libscan.a" -swift-version 5 -target "$(uname -m)-apple-macosx14.0" -parse-as-library -O -whole-module-optimization Sources/[A-Z]*.swift -o "$APP/Contents/MacOS/Cove"
codesign --force --sign - "$APP"
# Replace the executable by rename, keeping an already running process intact.
if [[ -d Cove.app ]]; then
    STAGE=$(mktemp -d "$PWD/.Cove-build.XXXXXXXX")
    trap 'rm -rf "$TEMP_BUILD" "$STAGE"' EXIT
    COPYFILE_DISABLE=1 ditto --norsrc --noextattr "$APP" "$STAGE/Cove.app"
    codesign --verify --deep --strict "$STAGE/Cove.app"
    mv "$STAGE/Cove.app/Contents/MacOS/Cove" Cove.app/Contents/MacOS/Cove
    mkdir -p Cove.app/Contents/Resources/{en,zh-Hans}.lproj
    for resource in Info.plist Resources/LICENSE.txt Resources/Cove.icns Resources/Mark.png Resources/{en,zh-Hans}.lproj/{Localizable,InfoPlist}.strings _CodeSignature/CodeResources; do
        mv "$STAGE/Cove.app/Contents/$resource" "Cove.app/Contents/$resource"
    done
    touch Cove.app
else
    COPYFILE_DISABLE=1 ditto --norsrc --noextattr "$APP" Cove.app
fi
codesign --verify --deep --strict Cove.app
echo "Built $PWD/Cove.app"
