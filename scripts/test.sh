#!/bin/bash
# Imports from a made-up camera in a temporary folder and checks the result.
set -euo pipefail
here="$(cd "$(dirname "$0")/.." && pwd)"
source "$here/scripts/swift-flags.sh"
swiftc "${flags[@]}" "$here"/Sources/{Engine,Logo,Styles}.swift "$here/Tests/main.swift" -o "$work/koduck-tests"
"$work/koduck-tests" "$work/camera"
