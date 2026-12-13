# Trailforge

A first-person mountain bike trail sculpting sandbox. Walk to the side of the trail, dig a few scoops, then place them in a line. Stack more at the far end to form a lip. Smooth the approach and walk over it to check its shape.

[Download the latest Windows build](https://github.com/jessarcher/trailforge/releases/latest/download/Trailforge-Windows.zip). Extract the ZIP and launch Trailforge.exe, or open project.godot in Godot 4.7.2 and press F5.

- WASD moves and mouse aims. The yellow ring shows the affected area.
- Hold left mouse to dig up to three scoops. Right mouse deposits one scoop per stroke. Hold to empty the shovel.
- Scroll to resize the shovel area. Hold E to smooth.
- Z undoes a stroke. Escape frees the pointer. Click to resume.

Terrain resets on exit. This prototype focuses on shaping dirt. Riding and scoring are future work.

## Codex Cloud

Select the private repository and use `bash setup.sh` as the Linux setup command. Setup needs GitHub release downloads. Run `$HOME/.local/bin/godot --headless -s test.gd` to check terrain editing.

For Windows exports run `bash setup.sh --windows`, then `mkdir -p build` and `$HOME/.local/bin/godot --headless --export-release Windows build/Trailforge.exe`.

Godot Engine is distributed under the [MIT license](https://godotengine.org/license/).
