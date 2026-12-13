# Trailforge

A first-person mountain bike trail sculpting sandbox. Walk to the side of the trail, dig a few scoops, then place them in a line. Stack more at the far end to form a lip. Smooth the approach and walk over it to check its shape.

[Download the latest Windows build](https://github.com/jessarcher/trailforge/releases/latest/download/Trailforge-Windows.zip). Extract the ZIP and launch Trailforge.exe, or open project.godot in Godot 4.7.2 and press F5.

- WASD moves and mouse aims. Space jumps. Hold Ctrl or C to crouch and walk slowly. The yellow ring shows the affected area.
- Hold left mouse to dig up to three scoops. Right mouse deposits one scoop per stroke. Hold to empty the shovel.
- Scroll to resize the shovel area from 0.25 to 2 metres. Hold F for freehand smoothing.
- Z undoes a stroke. Escape pauses the game. Settings adjusts vertical field of view from 60° to 100°. Back saves your preference.

Terrain resets on exit. This prototype focuses on shaping dirt. Riding and scoring are future work.

## Build a jump

1. Put down at least one scoop. Face the direction you want to ride and hold **E** over the pile for half a second.
2. Scroll or use **1 / 2 / 3** to preview a roller, kicker or tabletop. Press **W** to go bigger or **S** to go smaller. Standard, Large and XL scale all three dimensions, so Large takes about twice the dirt and XL about four times as much. Rotate with **A / D**. **Enter** places the outline and **Esc** closes the picker. Red means the design is too close to the edge.
3. Right-click inside the outline to spread scoops across the design. The dirt meter counts soil already there and any holes you need to fill.
4. When the outline turns green, hold **E** over it for eight smoothing strokes. The terrain takes the exact shape on the last stroke. Extra dirt settles along the sides.
5. **X** removes the guide and leaves the terrain as it is. **Z** undoes individual strokes, including the final one.

## Codex Cloud

Select the Trailforge repository and use `bash setup.sh` as the Linux setup command. Setup needs GitHub release downloads. Run `$HOME/.local/bin/godot --headless -s test.gd` to check terrain editing.

For Windows exports run `bash setup.sh --windows`, then `mkdir -p build` and `$HOME/.local/bin/godot --headless --export-release Windows build/Trailforge.exe`.

Godot Engine is distributed under the [MIT license](https://godotengine.org/license/).
