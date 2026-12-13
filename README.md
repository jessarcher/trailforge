# ![TrailForge](branding/logo.png)

A first-person mountain bike trail sculpting sandbox in a 192 × 192 metre alpine clearing. Walk to the side of the trail, dig a few scoops, then place them in a line. Stack more at the far end to form a lip. Smooth the approach and walk over it to check its shape.

![The alpine clearing and trail builder shadow in TrailForge](docs/clearing.png)

[Download the latest Windows build](https://github.com/jessarcher/trailforge/releases/latest/download/Trailforge-Windows.zip). Extract the ZIP and launch Trailforge.exe, or open project.godot in Godot 4.7.2 and press F5.

- WASD moves and mouse aims. Hold Shift to sprint. Space jumps. Hold Ctrl or C to crouch and walk slowly. The yellow ring shows the affected area.
- Hold left mouse to dig up to three scoops. Right mouse deposits one scoop per stroke. Hold to empty the shovel.
- Scroll to resize the shovel area from 0.25 to 2 metres. Hold F for freehand smoothing.
- Z undoes a stroke. Escape pauses the game. Settings adjusts vertical field of view from 60° to 100°, view bobbing from 0% (off) to 100% (default 55%), and master volume from 0% (mute) to 100%. Enable **Show FPS** in Settings to display the frame rate in the top right. It starts off. Open **Settings → Controls** to change your keyboard and mouse bindings, turn on toggle crouch or toggle sprint independently, or reset the defaults. Select an action and press the new key or button. Occupied keys swap. Escape cancels a rebind. Back saves your preferences. The design picker and menu shortcuts stay fixed.

The game starts in fullscreen by default. Use **Esc → Settings → Window mode** to switch between Fullscreen and Windowed. The game remembers your choice, window size and maximised state.

Terrain resets on exit. **Esc → Reset map** restores the clearing without leaving the game. You can cancel at any of the five prompts. The final reset clears undo history and keeps your settings.

## Test ride

Open **Esc → Bike garage** to preview a bike. Drag the preview to turn and tilt the bike. Double-click to reset the view. Pick a preset and select **Spawn and ride**, or change the frame, accent, rims, helmet and jersey individually. Switching presets loads the new bike's default colours. You'll start where you're standing, facing the same way.

![Polygon Siskiu T7 and individual colour controls](docs/garage.png)

| Preset | Wheels | Suspension |
| --- | --- | --- |
| Polygon Siskiu T7 (2024, small) | 27.5″ | Full |
| Trek Marlin 7 | 29″ | Hardtail |
| Santa Cruz V10 | 29″ | Full, long travel |
| Polygon Trid ZZ | 26″ | Full, short travel |
| Tiny Baby Bike | 12″ | Rigid |
| CUBE Stereo Hybrid ONE44 | 29″ | Full, pedal assist up to 25 km/h |

These are stylised interpretations. The game simulates tyre contact and suspension at 240 steps per second. Wheelbase affects turn radius, weight transfer changes brake traction and pedalling gives less acceleration at high speed. Each wheel spins independently when the bike is airborne or skidding.

![Counter-lean and outside pedal position during a turn](docs/cornering.png)

Watch the rider through a turn. The bike leans farther than the torso, the rider looks toward the exit and the outside pedal drops when coasting. The rider's knees and elbows flex on impact and settle as the suspension rebounds.

- **W** pedals, **S** slows down and reverses, and **A / D** steer.
- **C** brakes with both wheels. Use **left mouse** for the front brake to tighten a turn. Hold **right mouse** at speed and steer to slide the rear wheel out. Release the brake and ease off the steering to regain grip. Holding **C** also lets the rear slide but slows you down faster.
- On the ground, move the mouse forward or back to shift your weight. The rider eases back towards neutral.
- Hold **Shift + W** for a wheelie. Hold **Shift** while coasting for a manual. Balance with small forward and backward mouse movements. Cadence, slope and the bike’s wheelbase influence the lift. Tap the rear brake to bring the front down. Pulling back too far can flip the bike.
- Hold **Ctrl** as you enter a roller, then release on the downslope to pump.
- **Hold Space** to compress on the bike. **Release** just before leaving the lip to hop. The load meter fills in about 0.36 seconds and stays full while held on the ground. A quick tap gives a smaller hop. Wheel bindings always give the small hop.
- In the air, use **A / D** for a sideways whip. Tap **W / S** to adjust pitch. Hold **W** for a front flip or **S** for a backflip. If you're pedalling at takeoff, release **W** and press it again in the air to start rotating. Hold **Ctrl** to tuck and rotate faster. Aim for about 1.5 seconds of airtime. Start letting go around 320° so the remaining momentum carries you into the landing. Flat-ground hops only give enough time for small tweaks.
- Tap **E** on the ground to dismount. Hard or poorly aligned landings, steep walls and hitting the map edge at speed can throw you off. Landing a little sideways costs speed. A bigger mismatch can send the rider sliding away from the bike. After a crash you automatically remount the same bike at your last stable spot in about two seconds.
- The ride controls follow your bindings for Sprint, Crouch, Alt crouch, Dig, Deposit, Jump and Design. The HUD shows your speed and how much suspension travel you're using.

## Build trails with the free camera

Press **B** to open the drone over bare ground, or hold **E** for half a second over a dirt pile. Click a design or use the number keys.

![More trail designs and lip steepness in free camera mode](docs/drone.png)

| Keys | Designs |
| --- | --- |
| 1 – 3 | Roller, kicker, tabletop |
| 4 – 5 | Left and right berms |
| 6 | Landing with a steep back and a long downslope |
| 7 | Step-up with a lower lip and raised landing |
| 8 | Bomb hole that cuts into the ground and returns spare soil |
| 9 | **More** opens 16 additional dirt designs. Press **Esc** to return to the current outline. |

**More** includes four groups of features.

- **Jumps & drops** includes double, triple, step-down and drop.
- **Pump track** includes pump straight, rhythm line, whoops and camelback.
- **Directional** includes left and right hips and shark fins.
- **Dirt park** includes spine, dirt quarter, volcano and halfpipe.

Jump takeoffs rise all the way to the lip, with a wider riding line and straight-cut sides. Rollers and pump lines keep rounded crests. The gravel flecks are embedded in the surface and won't disturb your wheels.

Use **Lip steepness** to shape a takeoff from 60% to 220%. Start at 100% and turn it up for a later, steeper rise without moving the crest. The preview and dirt estimate update together. **Reset shape** restores the default dimensions and lip. Berm, landing and bomb hole designs hide the slider.

1. Fly with **WASD**. Hold **Space** to climb, **Ctrl** to descend or **Shift** for speed. **Right drag** to look around and scroll to fly along the viewing direction. **F** frames your design and **Home** returns the camera to your builder. Moving the camera leaves the outline in place.
2. Click the ground to move the outline there, or drag it with the left mouse button. Set the overall scale from **45% to 800%**. Adjust width, height or depth, length and crest or dip position independently. A berm's width is limited by the inside of its turn.
3. Use **Q / E** to turn 15° and the arrow keys to nudge by 12.5 cm. The panel buttons turn 5° in free placement. **G** cycles through 0.25 m, 0.5 m and 1 m grid snapping and free placement. Short ticks around the centre show the spacing. With snapping on, positions and nudges follow the world grid and rotation snaps to 15°.
4. **Enter** places the outline and **Esc** cancels. Red means the design extends outside the clearing.
5. Right-click inside the outline to spread scoops if the design needs dirt. When the outline turns green, hold **E** over it for eight strokes. A bomb hole can usually be excavated immediately. Spare soil applies automatically to your next design and resets on exit.
6. **X** removes the guide and leaves the terrain as it is. **Z** undoes individual strokes, including the final one.

Where a new outline crosses a finished design, the higher surface wins. Turn on **Merge** in the preview or press **M** to round the seam with extra dirt. The outline and dirt estimate update before you place it. You can still dig into the join or smooth it by hand.

## Codex Cloud

Select the Trailforge repository and use `bash setup.sh` as the Linux setup command. Setup needs GitHub release downloads. Run `$HOME/.local/bin/godot --headless -s test.gd` to check terrain editing, menus, riding physics and crash recovery.

For Windows exports run `bash setup.sh --windows`, then `mkdir -p build` and `$HOME/.local/bin/godot --headless --export-release Windows build/Trailforge.exe`.

Godot Engine is distributed under the [MIT license](https://godotengine.org/license/).
