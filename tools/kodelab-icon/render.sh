#!/bin/bash
# KodeLab: branding. Compiles render.swift with the app's brand files for macOS and renders the PNGs.
# Usage: bash tools/kodelab-icon/render.sh <out-dir>
set -euo pipefail
cd "$(dirname "$0")/../.."
out="${1:?out dir}"
bin=$(mktemp -d)/kodelab-icon
swiftc -parse-as-library -swift-version 5 -o "$bin" \
  TV/Sources/KodeLab/BrandLogic.swift TV/Sources/KodeLab/KodeLabMark.swift tools/kodelab-icon/render.swift
"$bin" "$out"
