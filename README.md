# ![TrailForge](branding/logo.png)

A first-person mountain bike trail sculpting sandbox in a 64 × 64 metre alpine clearing. Walk to the side of the trail, dig a few scoops, then place them in a line. Stack more at the far end to form a lip. Smooth the approach and walk over it to check its shape.

![The alpine clearing and trail builder shadow in TrailForge](docs/clearing.png)

[Download the latest Windows build](https://github.com/jessarcher/trailforge/releases/latest/download/Trailforge-Windows.zip). Extract the ZIP and launch Trailforge.exe, or open project.godot in Godot 4.7.2 and press F5.

- WASD moves and mouse aims. Hold Shift to sprint. Space jumps. Hold Ctrl or C to crouch and walk slowly. The yellow ring shows the affected area.
- Hold left mouse to dig up to three scoops. Right mouse deposits one scoop per stroke. Hold to empty the shovel.
- Scroll to resize the shovel area from 0.25 to 2 metres. Hold F for freehand smoothing.
- Z undoes a stroke. Escape pauses the game. Settings adjusts vertical field of view from 60° to 100°, view bobbing from 0% (off) to 100% (default 55%), and master volume from 0% (mute) to 100%. Enable **Show FPS** in Settings to display the frame rate in the top right. It starts off. Open **Settings → Controls** to change your keyboard and mouse bindings, turn on toggle crouch or toggle sprint independently, or reset the defaults. Select an action and press the new key or button. Occupied keys swap. Escape cancels a rebind. Back saves your preferences. The design picker and menu shortcuts stay fixed.

Terrain resets on exit. **Esc → Reset map** restores the clearing without leaving the game. You can cancel at any of the five prompts. The final reset clears undo history and keeps your settings.

## Test ride

Open **Esc → Bike garage**, pick a colour for the frame, rims and helmet, then select **Spawn and ride**. You'll start where you're standing, facing the same way. The bike follows the slope and can launch off a lip at speed.

- **W** pedals, **S** slows down and reverses, and **A / D** steer.
- Hold **Ctrl** or **C** to brake. Tap **Space** to hop.
- Return to **Bike garage** to change colour or select **Back to building** to pick up your shovel where you stopped.

## Build jumps and berms

1. Put down at least one scoop. Face the direction you want to ride and hold **E** over the pile for half a second.
2. Scroll or use **1 / 2 / 3** to preview a roller, kicker or tabletop. **4** banks a quarter turn left and **5** banks it right. The arrow on the preview points in the direction of travel. Drag the size slider from **45% to 300%**, or use **W / S** for five-point steps. Check the preview for height, length and remaining dirt. At triple scale a jump takes roughly 27 times the soil. Rotate with **A / D** and use the **arrow keys** to nudge the outline 12.5 cm at a time. **Enter** places the outline and **Esc** closes the picker. Red means the design is too close to the edge.
3. Right-click inside the outline to spread scoops across the design. The dirt meter counts soil already there and any holes you need to fill.
4. When the outline turns green, hold **E** over it for eight smoothing strokes. The terrain takes the exact shape on the last stroke. Smoothing collects surplus dirt and applies it automatically to your next design. Spare soil resets when you leave the game.
5. **X** removes the guide and leaves the terrain as it is. **Z** undoes individual strokes, including the final one.

Where two designs overlap, the higher finished surface wins. You can still dig into the join or smooth it by hand.

## Codex Cloud

Select the Trailforge repository and use `bash setup.sh` as the Linux setup command. Setup needs GitHub release downloads. Run `$HOME/.local/bin/godot --headless -s test.gd` to check terrain editing.

For Windows exports run `bash setup.sh --windows`, then `mkdir -p build` and `$HOME/.local/bin/godot --headless --export-release Windows build/Trailforge.exe`.

Godot Engine is distributed under the [MIT license](https://godotengine.org/license/).
