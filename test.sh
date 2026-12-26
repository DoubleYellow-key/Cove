#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
B=$(mktemp -d "${TMPDIR:-/tmp}/cove-tests.XXXXXXXX")
trap 'rm -rf "$B"' EXIT
export CLANG_MODULE_CACHE_PATH="${TMPDIR:-/tmp}/Cove-Modules"
rustc --edition 2021 --test Engine/scan.rs -o "$B/scanner"
"$B/scanner"
swiftc -swift-version 5 Sources/Files.swift Tests/Checks.swift -o "$B/files"
"$B/files"
rustc --edition 2021 --crate-type staticlib -C opt-level=2 -C panic=abort Engine/scan.rs -o "$B/libscan.a"
swiftc -swift-version 5 -import-objc-header Engine/Scan.h "$B/libscan.a" Sources/{Files,Browser,Analysis}.swift Tests/AnalysisChecks.swift -o "$B/analysis"
"$B/analysis"
