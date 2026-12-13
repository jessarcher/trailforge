#!/usr/bin/env bash
set -euo pipefail
project_dir="$(cd "$(dirname "$0")" && pwd)"
base=https://github.com/godotengine/godot-builds/releases/download/4.7.2-stable/Godot_v4.7.2-stable
temp=$(mktemp -d)
cd "$temp"
mkdir -p "$HOME/.local/bin"
curl -fsSL --retry 3 "${base}_linux.x86_64.zip" -o editor.zip
echo 'cadd3204e728a35d3f13adb7fd0d7902636b79f6b95c40c265eb73b6c35329e4  editor.zip' | sha256sum -c -
unzip -q editor.zip
install -m755 Godot_v4.7.2-stable_linux.x86_64 "$HOME/.local/bin/godot"
"$HOME/.local/bin/godot" --headless --path "$project_dir" --import
if [[ "${1:-}" == --windows || "${1:-}" == --desktop ]]; then
  templates=(templates/windows_release_x86_64.exe)
  if [[ "$1" == --desktop ]]; then
    templates+=(templates/linux_release.x86_64 templates/macos.zip)
  fi
  curl -fsSL --retry 3 "${base}_export_templates.tpz" -o templates.tpz
  echo 'f298490b8d44d934be425a5a65a51bf15f422428b229a06a6e11d9ffea248011  templates.tpz' | sha256sum -c -
  mkdir -p "$HOME/.local/share/godot/export_templates/4.7.2.stable"
  unzip -jo templates.tpz "${templates[@]}" -d "$HOME/.local/share/godot/export_templates/4.7.2.stable"
  rm -f templates.tpz
fi
