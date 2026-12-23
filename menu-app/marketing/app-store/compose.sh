#!/bin/bash
# Draws the App Store images: 1320 x 2868 (iPhone) and 2064 x 2752 (iPad).
# Usage: compose.sh <raw-dir> <out-dir>
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"; work="$(mktemp -d)"; trap 'rm -rf "$work"' EXIT
{ echo 'import SwiftUI'; awk '/^struct Cloche/,/^\/\/\/ A full-page message/' "$here/../../Menu3D/Art.swift"; } > "$work/AppArt.swift"
xcrun swiftc -parse-as-library -O "$here/Artwork.swift" "$work/AppArt.swift" -o "$work/compose"
"$work/compose" "$here/content.json" "$1" "$2" "$here/../../Menu3D/Assets.xcassets"
