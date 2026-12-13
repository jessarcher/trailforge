#!/usr/bin/env bash
# Run on Linux after setup.sh --desktop. ZIP before artifact upload so
# GitHub's artifact storage preserves the executable bits inside each ZIP.
set -euo pipefail
cd "$(dirname "$0")"
engine="${GODOT:-$HOME/.local/bin/godot}"
mkdir -p build
"$engine" --headless --export-release Windows build/Trailforge.exe
"$engine" --headless --export-release Linux build/Trailforge.x86_64
"$engine" --headless --export-release macOS build/Trailforge-macOS.zip
chmod +x build/Trailforge.x86_64
zip -qj build/Trailforge-Windows.zip build/Trailforge.exe
zip -qj build/Trailforge-Linux.zip build/Trailforge.x86_64
for platform in Windows Linux macOS; do
  unzip -tq "build/Trailforge-$platform.zip"
done
