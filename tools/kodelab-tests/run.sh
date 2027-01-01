#!/bin/bash
# Compiles TV/Sources/KodeLab/*Logic.swift with the checks and runs them. Usage: bash tools/kodelab-tests/run.sh
set -euo pipefail
cd "$(dirname "$0")/../.."
out=$(mktemp -d)/kodelab-tests
shopt -s nullglob
logic=(TV/Sources/KodeLab/*Logic.swift)
tests=(tools/kodelab-tests/Check.swift tools/kodelab-tests/*Tests.swift)
swiftc -swift-version 5 -o "$out" "${logic[@]}" "${tests[@]}" tools/kodelab-tests/main.swift
"$out"
