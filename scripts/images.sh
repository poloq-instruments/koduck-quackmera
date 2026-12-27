#!/bin/bash
# Draws the pictures in docs/images with the app's own code. Run it after changing a design.
set -euo pipefail
here="$(cd "$(dirname "$0")/.." && pwd)"
source "$here/scripts/swift-flags.sh"
swiftc "${flags[@]}" "$here"/Sources/{Engine,Logo,Styles,App}.swift "$here/Tools/Images/main.swift" -o "$work/koduck-images"
"$work/koduck-images" "$here/docs/images"
