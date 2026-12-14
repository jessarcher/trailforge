# ![TrailForge](branding/logo.png)

The chairlift is up for sale. You have one summer to turn a small alpine clearing into a bike park and win the lift for the club. Press **P** to meet River and see your next event. Press **B** to outline a roller. Dig a few scoops beside it, put them inside the outline, then hold **E** to pack the dirt once the guide turns green.

![Riding a tabletop in Alpine Clearing](docs/alpine-ride.jpg)

## Download and play

Choose your build and extract the ZIP. No GitHub sign-in is needed.

- [Windows x64](https://github.com/jessarcher/trailforge/releases/latest/download/Trailforge-Windows.zip) — open `Trailforge.exe`.
- [Linux x64](https://github.com/jessarcher/trailforge/releases/latest/download/Trailforge-Linux.zip) — run `./Trailforge.x86_64`. If your extractor dropped the executable bit, run `chmod +x Trailforge.x86_64` first.
- [macOS for Apple silicon and Intel](https://github.com/jessarcher/trailforge/releases/latest/download/Trailforge-macOS.zip) — open `Trailforge.app`. This ad hoc signed prototype has no Apple notarization. macOS may block the first launch.

To play from source, open project.godot in Godot 4.7.2 and press F5.

## Park Life

Trailforge is a single-player game. The riders you see at your park are computer-controlled. The Studio audience, sponsor deals and posts all run locally.

![Park Life home screen](docs/phone.jpg)

**Tab** pulls out your phone. **Esc** takes you back to its home screen. Press **Tab** again to put it away. The simulation pauses while the phone is out.

1. Open **Story** to start following the tour. **P → Season** still runs the four original races and unlocks the land. The tour adds eight chapters of five objectives each. You can work on both at once.
2. Finish two spaced designs inside the gold outline. Open **Trails**, name your run, choose a grade, set a price and select **Open for visitors**. Close the phone to let the first riders in. Read their comments in **Overview**. The official season guest test is separate and still requires a landed jump.
3. Win Opening Day to unlock the village and two more plots. Pick a plot in **Trails**, then use **P → Trail area → Walk from start**. Each plot has its own area size, test results, ratings and ticket price.
4. Use **Facilities** to improve the park and **Crew** to hire help. The sign-on fee is paid once. Wages come out of every pass, so check your net earnings in Overview. Buy a chairlift and scroll to the bottom of Facilities for a ride back up.
5. Open **Machinery** on foot to rent or buy equipment, then choose **Use**. Drive with WASD. Hold Dig to load and Deposit to unload. **E** gets you out. The compactor packs filled outlines. A hired digger can finish an outline while you work elsewhere.
6. Scroll down in **Machinery** for eight timber presets. **Blueprints** keeps 12 recent designs in this save. Pin up to 12 favourites. Pick **Nearby** for a new copy in front of you or **Original** to preview the same spot on the same map. Place and finish it as usual.
7. **Conditions** shows the forecast and lets you switch weather and surface wear off. An in-game day takes eight minutes of play. Sleeping ends rentals. Use **Trails → Repair** on the affected map after the story storm.
8. After Last Chair, use **Regions** to visit Redwood Valley. Finish one build at each new stop to open the next. For the final championship, build a festival and three different designs inside the gold area at The Final Summit. When the objective is active, start the race from **P → Trail area**.

### Handling and freestyle

**Downhill handling** is on by default. Steering responds quickly, short taps make smaller adjustments, and the rear tyre regains grip as you release a slide. Untick it under **Esc → Settings** for Classic. **Workshop** lets you tune tyre pressure, spring rate and rebound, upgrade 11 components and repair crash damage.

In the air tap **1** for a barspin, **2** for a no-hander, **3** for a Superman, **4** for a can-can or **5** for a tailwhip. Finish the move and land cleanly to bank it. Link jumps within five seconds to build a multiplier. Choose **Studio → Film my jumps** for replays. Set a camera near the landing or use the follow view. Studio keeps five clips per save. Replay them on the original map and post them to the simulated feed to attract sponsors.

### Saves from earlier builds

The first launch copies existing slots, jump records and settings into a separate `user://park-life/` folder. Older versions continue to use the originals. Progress made in this version stays in the new folder. Older builds did not record the settings needed to make blueprints, so the library starts with your next build.

## Controls

- WASD moves and mouse aims. Hold Shift to sprint. Space jumps. Hold Ctrl or C to crouch and walk slowly. The yellow ring shows the affected area.
- Hold left mouse to dig. Your shovel starts with room for three scoops. Right mouse deposits one scoop per stroke. Hold to empty the shovel.
- Scroll to resize the shovel area from 0.25 to 2 metres. Hold F for freehand smoothing.
- Z undoes a stroke. Escape pauses the game. Settings adjusts vertical field of view from 60° to 100°, view bobbing from 0% (off) to 100% (default 55%), and master volume from 0% (mute) to 100%. Enable **Show FPS** in Settings to display the frame rate in the top right. It starts off. Open **Settings → Controls** to change your keyboard and mouse bindings, turn on toggle crouch or toggle sprint independently, or reset the defaults. Select an action and press the new key or button. Occupied keys swap. Escape cancels a rebind. Back saves your preferences. The design picker and menu shortcuts stay fixed.

The game starts in fullscreen by default. Use **Esc → Settings → Window mode** to switch between Fullscreen and Windowed. The game remembers your choice, window size and maximised state.

The **3D resolution** slider offers Native and nine presets including **1440 × 1080**. The game preserves the selected aspect ratio, so some displays will show black bars. The 3D render scale ranges from 25% to 200% of the available viewport. Use **HUD → Full, Speed + objective or Objective only**. The current goal and progress bar stay visible in all three modes. God Mode lets you choose **Speed only** or **Hidden** instead.

## Save games

**Esc → Save game** overwrites the active slot. Trailforge also autosaves every two minutes of play and saves after major milestones. A three-second glow around the Trailforge icon in the bottom-left marks each timed autosave. **Esc → Saves** shows five local slots. Existing players start in Slot 1 with their previous progress.

- Choose **New game** on an empty row for a fresh starter clearing. **Play** switches to an existing career. Switching saves your current game first.
- **Restart** asks before clearing the selected slot, including God Mode discovery, records, upgrades and earnings. Controls, sound and display settings are shared.
- Each slot keeps your terrain, inventory, progression, park area sizes, ghosts and records. You return to the map spawn. Finish any active run or outline before switching. Undo history stays in the current session.

## Last Chair summer series

Press **P → Season** on any career map. **P → How to play** explains building, guest tests, racing and tools. **P → Trail area** opens a map and a size slider. Adjust it from 75% to 125% to change the gold outline. The dimensions show its actual width and length. Each park keeps enough length for a run-in and landing.

![The gold build area and the green riding line in the drone](docs/trail-area.jpg)

The green arrows show the route from start to finish. The game automatically connects the centres of completed features downhill. Place the entire design inside the gold boundary. Space centres at least 1.25 m apart **downhill**. Stacked features count once. Changing a slider on a roller still gives you a roller.

The starter clearing is 160 × 160 m. The full career maps are 256 × 256 m. The default gold areas grow from 28 × 116 m to 34 × 164 m, 40 × 184 m and finally 42 × 196 m. Existing terrain and unlocks carry over. Changed boundaries reset the old test runs and lap ghosts.

River runs every official test. Open **P → River’s tests** to check how many builds and designs you still need. Learner, Local and Pro use different bikes and target speeds. Timed practice laps are available while you build.

![River and the three test speeds](docs/river.jpg)

Each chapter has a checklist and a hosted event. Finish the checklist and choose **Host** to race for the next unlock. You can practise as often as you like. Only a win in the hosted event advances the story.

| Event | Get the park ready | Race goal | First win |
| --- | --- | --- | --- |
| Opening Day | 15 Alpine builds, 2 designs and a learner pass | Clear the gates and finish on the ground | $150, full Alpine Clearing, timber, the option to buy an axe and 8 main designs |
| After School Jam | 20 Alpine builds, 3 designs, a local pass and 5 Alpine contracts | Land a jump with at least 0.35 s of air | $300, Gumtree Ridge and all designs |
| Bell Run | 22 Gumtree builds, 3 designs, a local pass and 5 local contracts | Ring at least half the bells by riding through the gold flags | $500 and Gravity Run |
| Last Chair | 25 Gravity builds, 3 designs, a pro pass and 6 local contracts | Finish within 125% of River’s pro time plus one second | $800 and Sandbox |

![Riding between gold flags on the Bell Run course](docs/bell-run.jpg)

- **Build a first trail.** Try a line of 15 features with a Compact kicker between rollers down the centre of the starter area. Space them about 7 m apart. For a gentle line try 75% scale and 65% height. Leave space before the first roller and after the last.
- **Check the map.** Gold dots count. Grey dots sit outside the area or too close together. Changing the area keeps builds and earnings. A changed route needs a new guest test and a new fastest lap.
- **Test with a guest.** Choose the test in Season. Every guest needs to get airborne, land safely and finish. If you see **Bad trail — rebuild**, add a kicker after a straight run-in. Check River’s tests for feedback. Edit the trail and send them again.
- **Race.** Ride through the gates in order and finish on the ground. Use **Trail area** to practise against your best ghost. End a run with **Esc → Bike park → Trail area → End run**.
- **Spend your winnings.** Open **P → Shop** to upgrade your shovel, axe, grass cutter and pickaxe separately. You keep each tool across every map in that save.
- **Chase gold.** Replay events to improve your medals. Contracts pay once per map. Complete seven local contracts and beat River on a long route for the Park Cup. Earn all 36 contracts for Park Legend.

Existing saves keep unlocked land, terrain, gear, medals and earnings. Build 28 and earlier did not save design types for finished trails. Build new features inside the outline and run a fresh guest test for your next event. The new areas replace manually recorded routes. Choose **Esc → Saves → New game** on an empty slot to play from Opening Day.

## Tool shop

Start with a wooden shovel. Your first ride over each new feature earns **$30**. The required Opening Day contracts and event win pay **$520** in total, enough to buy the wooden axe and upgrade both tools to iron. The shop shows your current gear, the next tier and how much more you need. Prices are per upgrade.

![The shop compares both wooden tools with their iron upgrades](docs/shop.jpg)

| Tier | Shovel | Capacity | Axe | Chops per tree | Logs per tree |
| --- | ---: | ---: | ---: | ---: | ---: |
| Wooden | Free | 3 | $100 after Opening Day | 3 | 4 |
| Iron | $200 | 5 | $175 | 2 | 4 |
| Steel | $400 | 8 | $325 | 2 | 5 |
| Titanium | $700 | 10 | $550 | 1 | 5 |
| Mythic | $1,050 | 12 | $850 | 1 | 7 |

Each tier also speeds up digging, depositing and chopping. **Bike lift** ($450) returns you to the start gate with **R**. **Power bucket** ($1,200) quadruples scoop volume and digs at Mythic speed. Toggle it in the shop.

### Clearing the trail

Open **P → Shop → Grass cutter / Pickaxe** to buy and upgrade either tool. On foot, press **3** for the cutter and hold **left mouse** while sweeping the ring across grass and ferns. The ground stays level. Press **4** for the pickaxe, aim at a rock and hold **left mouse** until the hit counter fills. Press **1** to return to the shovel. Your save remembers which areas you cut and which rocks you broke on each map.

![Shop showing the next grass cutter and pickaxe upgrades](docs/clearing-tools.jpg)

| Tier | Grass cutter | Width | Pickaxe | Hits per rock |
| --- | ---: | ---: | ---: | ---: |
| Wooden | $90 | 1.5 m | $120 | 5 |
| Iron | $150 | 2.2 m | $190 | 4 |
| Steel | $270 | 3.1 m | $350 | 3 |
| Titanium | $425 | 4.3 m | $550 | 2 |
| Mythic | $700 | 6 m | $850 | 1 |

## God Mode

After you solve the hidden trail puzzle once, a **God Mode** switch stays in the pause menu for that save slot. Each session starts with the switch off.

God Mode temporarily opens every map, design, tool and Sandbox perk. It also gives unlimited logs and dirt, and one deposit fills an outline. Your edits stay on the map. Career credit pauses until you turn God Mode off. If your current map is still locked, you return to Alpine Clearing.

In God Mode, open **Esc → Weather**. **Off** holds clear daylight, while **Auto** follows the career forecast. You can also choose cloud, rain, storm or snow. The override is remembered and only applies in God Mode. Leaving God Mode restores the career forecast.

On foot in God Mode, **double-tap Space** to start or stop flying. Use **WASD** and the mouse to fly, **Space** to rise, **Ctrl** to descend and **Shift** to boost. Press **L** while flying to pass through terrain and trees. Press it again to restore collisions. The outer map boundary stays in place. Mounting a bike or leaving God Mode turns off flight and noclip. You can rebind Jump and Noclip in Controls.

## Choose a map

Open **Esc → Choose map**. Select your current map to return to the start without losing any work.

| Map | Terrain |
| --- | --- |
| Alpine Clearing | Open building area, with harvestable pines near the sides |
| Gumtree Ridge | Rolling Australian bush, pale gums and dry grass |
| Gravity Run | A steep descent through pines with an average grade of 39% |

**Rainforest Ridge** has a high canopy, hanging vines, undergrowth and mist. The soil stays damp under the trees, even on clear days. Look for darker jumps, listen for the wet shovel and check your inventory for dark oak.

![Wet soil and a newly built trail in Rainforest Ridge](docs/rainforest.jpg)

With **God Mode** on, choose **Summit Send** to practise big air. Coast down the 83 m descent, through the flat run-in and up the 9 m kicker. The approach adds rolling resistance to help you land on the raised downslope. Amber flags mark takeoff and white flags mark the landing. Brake after the finish gate. Press **R** on the bike to try again. Turning off God Mode returns you to Alpine Clearing. Course edits reset when you leave.

With the full HUD, every bike jump shows horizontal distance, peak clearance above the terrain and airtime. The numbers update in flight and stay up for five seconds after landing. On Summit Send, you can always see your last jump and your personal best in each category while riding. Gold numbers mark new records. Only successful Summit Send landings update the records, saved locally in `user://summit-bests.cfg`.

Your career progress, trails, harvested trees and inventory save locally. Only the current session keeps undo history and unfinished outlines. Finish or cancel an outline before switching maps. **Esc → Reset map** restores just the current map, including its trees and inventory. You can cancel at any of the five prompts. Resetting clears undo history and uncredited builds on that map. Earned unlocks and settings stay with you.

<details>
<summary>Hidden test course and trail tuning</summary>

With God Mode active, open **Esc → Choose map → Switchback**. This starts you on your selected bike at the top. Press **R** while riding to reset to the start. Dismount to explore or experiment with changes. Resetting the map restores the original course. Leaving it discards edits to Switchback. Career maps and goals stay separate.

The marked line is about 700 m long with a 46 m drop. Pedal to 36 km/h before the first gate. Hold **Space** as you approach each yellow takeoff marker and release just before the crest. Aim for the white landing markers. Pedal through the weave, timber section and final rollers, ease off into the banked switchbacks and brake at the finish.

Every jump, bank, roller, bowl and connector is a build-menu design. The map provides the underlying hillside and signs. In God Mode, press **B** on any map and open **Switchback builds** to copy the exact slider settings and material. Move or rotate the outline as usual. The slope, nearby builds and approach speed still affect the ride.

The line uses the **Trail** setting. Skyline is a 100% tabletop at twice the standard width. Each 180° bend uses two quarter-circle berms, each set to 410% scale, 65% width, 40% height and a 21 m radius. Leave enough straight trail after each landing for both tyres to settle before the next turn.

</details>

## Timber and tools

1. Buy the wooden axe after Opening Day. On foot, press **2** to equip it. Aim at a trunk and hold **left mouse** until the tree falls. Each chop makes a short wooden knock. A longer crack signals that the tree has fallen and the logs are in your inventory. The distant trees beyond the boundary are scenery.
2. Press **I** to check your logs and shovel load. Press **I** or **Esc** to close.
3. Press **1** for the shovel and **B** for the drone. Pick a design and tick the local wood type, such as **White gum** on Gumtree Ridge. The panel shows how many logs you have and how many the design needs. A compact kicker at 100% scale costs four logs. Longer lines need more timber. Bomb holes require digging.
4. Press **Enter** to build the rideable timber surface immediately. **Z** undoes the build and refunds the logs. Keep other outlines clear of timber and standing trunks.

New builds have individual planks, stringers, posts and braces. The gaps beneath raised decks are visual. The riding and walking surface is still continuous. Older builds keep their saved shape. If you want the new frame on an old build, remove it with **X** and rebuild it.

| Gumtree Ridge · White gum | Rainforest Ridge · Dark oak |
| --- | --- |
| ![White gum ramp](docs/white-gum.jpg) | ![Dark oak ramp](docs/dark-oak.jpg) |

## Test ride

Open **Esc → Bike garage** to preview a bike. Drag the preview to turn and tilt the bike. Double-click to reset the view. Pick a preset and select **Spawn and ride**, or change the frame, accent, rims, helmet and jersey individually. Switching presets loads the new bike's default colours. You'll start where you're standing, facing the same way.

On foot, your rider takes off the helmet and keeps the same jersey, gloves, knee pads and shoes. Turn on **Esc → Settings → Third-person walking** or open the drone to see your rider. The same model and equipment cast your shadow in first person.

![Helmet off with the selected jersey and riding kit](docs/builder.jpg)

Choose a male or female rider, then choose the height and frame size. Each rider has a matching jersey and handlebar number plate. The jersey colour also changes the accents on the sleeves, gloves, trousers and helmet. Either rider can use S (163 cm), M (174 cm) or L (185 cm). The Tiny Baby Bike uses mini sizes of 88, 95 and 102 cm. The garage remembers the last size you applied for each rider. Changing size adjusts wheelbase, saddle, reach, bars and cranks while keeping the preset’s wheel diameter.

![Siskiu T7 in the bike garage](docs/garage-studio.jpg)

| Preset | Wheels | Suspension |
| --- | --- | --- |
| Polygon Siskiu T7 (2024) | 27.5″ | Full |
| Trek Marlin 7 | 29″ | Hardtail |
| Santa Cruz V10 | 29″ | Full, long travel |
| Polygon Trid ZZ | 26″ | Full, short travel |
| Tiny Baby Bike | 12″ | Rigid |
| CUBE Stereo Hybrid ONE44 | 29″ | Full, pedal assist up to 25 km/h |

These are stylised interpretations. The game simulates tyre contact and suspension at 240 steps per second. Wheelbase affects turn radius, weight transfer changes brake traction and pedalling gives less acceleration at high speed. Each wheel spins independently when the bike is airborne or skidding. Bikes have no fixed top speed. Pedalling power tapers with speed, and drag increases. The CUBE motor's assist cutoff only affects the extra motor power.

The chase camera moves closer and opens up the view as you accelerate. Pedalling on a gentle descent should get you close to 40 km/h. Reaching 70 km/h takes a very steep line or a lot of momentum. Summit Send retains its special run-in for big air.

Grass, loose soil, dug ground, compacted dirt and timber have different traction and rolling resistance. Braking and cornering share each tyre's grip. The rider's sprung mass loads the bars and pedals, and wheel spin resists sudden changes of lean. The steering model briefly counter-steers into fast turns. Releasing the steering keys centres the steering while the rider eases upright. Tyre width, bank angle, compression and rebound affect contact with the trail.

![Counter-lean and outside pedal position during a turn](docs/cornering.png)

Watch the rider through a turn. The bike leans farther than the torso, the rider looks toward the exit and the outside pedal drops when coasting. The rider's knees and elbows flex on impact and settle as the suspension rebounds.

- **W** pedals, **S** slows down and reverses, and **A / D** steer.
- **C** brakes with both wheels. Use **left mouse** for the front brake to tighten a turn. Hold **right mouse** at speed and steer to slide the rear wheel out. Release the brake and ease off the steering to regain grip. Holding **C** also lets the rear slide but slows you down faster.
- On the ground, move the mouse forward or back to shift your weight. The rider eases back towards neutral.
- Hold **Shift + W** for a wheelie. Hold **Shift** while coasting for a manual. Balance with small forward and backward mouse movements. Cadence, slope and the bike’s wheelbase influence the lift. Tap the rear brake to bring the front down. Pulling back too far can flip the bike.
- Hold **Ctrl** as you enter a roller, then release on the downslope to pump.
- **Hold Space** to compress on the bike. **Release** just before leaving the lip to hop. The load meter fills in about 0.36 seconds and stays full while held on the ground. A quick tap gives a smaller hop. Wheel bindings always give the small hop.
- Tap **A / D** for a whip. Hold either to keep spinning. Let go a little before your target angle to slow the rotation. Land a 180° or 540° to roll backwards (fakie). Brake to a stop or spin another half turn to ride forwards. A 360° or 720° puts you back facing down the trail.
- **W / S** control front flips and backflips throughout a jump. If you're pedalling at takeoff, release **W** and press it again to start rotating. Hold **Ctrl** to tuck and rotate faster. For a single flip, aim for about 1.5 seconds of airtime and release around 320°. Braking a spinning wheel in the air nudges the nose down.
- Tap **E** on the ground to dismount. Hard or poorly aligned landings, steep walls, tree strikes and hitting the map edge at speed can throw you off. Up to 10° sideways, the tyres straighten out along the original line. On bigger whips the chase camera follows the slide smoothly as grip returns. A bigger mismatch can send the rider sliding away from the bike. After a crash you automatically remount the same bike at your last stable spot in about two seconds.
- The ride controls follow your bindings for Sprint, Crouch, Alt crouch, Dig, Deposit, Jump and Design. The HUD shows your speed and how much suspension travel you're using.

## Build trails with the free camera

Press **B** to open the drone over bare ground, or hold **E** for half a second over a dirt pile. Click a design or use the number keys. You start with **1–6**, including Landing. Opening Day unlocks 7 and 8. After School Jam unlocks More.

**Shape a turn.** Adjust **Turn angle** from 60° to 150°. Increase the **Radius** for a faster turn. Pair two 90° pieces for a hairpin. Try 410% scale, 65% width, 40% height and a 21 m radius for a sweeping 35–45 km/h bend. New banks have a wider riding line, a taller outer wall and more grip. Old banks keep their original dimensions.

**Make a 180° berm.** Finish one 90° dirt berm, then press **B → J** and click it. The arrow shows the exit. Choose **Continue berm** or press **T** to put a matching quarter turn there. Leave **Join bank** on, press **Enter**, then fill and pack the outline as usual. The bank stays raised through the middle of the turn. For a manually placed second berm, press **M** when the preview offers **Join bank**.

**Merge two finished builds.** Press **B → J** or click **Merge builds** in the top right. Click two touching or overlapping dirt features. If they overlap, click an exposed part of each. Fly around the preview, then press **Enter** to keep the join, **Choose again** to try another pair or **Esc** to cancel. **Z** undoes the join and keeps both builds. Merging reshapes existing dirt without awarding another build. Timber, built-in tracks and older untracked patches can't be selected.

| Two touching berms | Continuous bank preview |
| --- | --- |
| ![Two tapers meeting at ground level](docs/berm-before.jpg) | ![Same turn with a raised outer bank through the join](docs/berm-merged.jpg) |

**Remove a finished build.** On foot, equip the shovel with **1**, aim at a finished feature and press **X**. Check the orange outline. If several builds overlap, **right-click** to cycle through them before digging. Hold **left mouse** to dig out the feature and restore the original terrain, including the natural slope. **X** cancels midway and **Z** undoes a completed removal. On older God Mode saves the outline can cover a whole connected patch because those saves didn’t track separate builds.

![More trail designs and lip steepness in free camera mode](docs/drone.png)

| Keys | Designs |
| --- | --- |
| 1 – 3 | Roller, kicker, tabletop |
| 4 – 5 | Left and right berms |
| 6 | Landing with a steep back and a long downslope |
| 7 | Step-up with a lower lip and raised landing |
| 8 | Bomb hole that cuts into the ground and returns spare soil |
| 9 | **More** opens 17 additional designs. Press **Esc** to return to the current outline. |

**More** includes five groups of features.

- **Jumps & drops** includes double, triple, step-down and drop.
- **Pump track** includes pump straight, rhythm line, whoops and camelback.
- **Directional** includes left and right hips and shark fins.
- **Dirt park** includes spine, dirt quarter, volcano and halfpipe.
- **Connectors** includes Trail straight. Use dirt to link features or wood for a boardwalk.

### Match the jump to your approach

Select a jump and choose a pace at the top of the drone view. **Flow** is the default. Aim for about **40 km/h** with a timed hop. **Trail** suits rolling off the lip around **45 km/h**. Pick **Compact** for short, slower lines.

Try a Flow tabletop at 100% scale on Alpine Clearing. Pedal straight in, hold **Space** about four metres before the lip and release just before the crest. Rolling through at the same speed should land you on the flat top. A well-timed hop should reach the downslope. If you're landing long, increase **Length**. If you're coming up short, shorten it a little. Kickers, drops and shark fins need a separate landing or a clear runout. Previously built trails keep their original shape.

Jump takeoffs rise all the way to the lip, with a wider riding line and straight-cut sides. Rollers and pump lines keep rounded crests. The gravel flecks are embedded in the surface and won't disturb your wheels.

Use **Lip steepness** to shape a takeoff from 60% to 220%. Start at 100% and turn it up for a later, steeper rise without moving the crest. The preview and dirt estimate update together. **Reset shape** restores Flow, the default dimensions and lip. Berm, landing, trail straight and bomb hole designs hide the lip slider.

1. Fly with **WASD**. Hold **Space** to climb, **Ctrl** to descend or **Shift** for speed. **Right drag** to look around and scroll to fly along the viewing direction. **F** frames your design and **Home** returns the camera to your builder. Moving the camera leaves the outline in place.
2. Click the ground to move the outline there, or drag it with the left mouse button. Set the overall scale from **45% to 800%**. Adjust width, height or depth, length and crest or dip position independently. The berm's radius slider controls the length of the arc at a given angle. A berm's width is limited by the inside of its turn.
3. Hold **Q / E** to rotate freely. Tap for a half-degree adjustment. **G** cycles through 0.25 m, 0.5 m and 1 m position grids and free placement. Dragging and arrow-key nudges keep your chosen angle. For exact turns, the panel buttons step to the next 15° mark on a grid or turn 5° in free placement.
4. **Enter** places the outline and **Esc** cancels. Red means the design extends outside the clearing.
5. Right-click inside the outline to spread scoops if the design needs dirt. Each guided deposit adds extra fill. The preview and guide show the full scoops needed. A default Flow tabletop on clear ground takes about 14 full scoops, a kicker about five and a roller about two. Small brushes can carry partial scoops. Freehand digging and timber costs stay the same. When the outline turns green, hold **E** over it for eight strokes. A bomb hole can usually be excavated immediately. Spare soil applies automatically to your next design on that map.
6. **X** removes the guide and leaves the terrain as it is. **Z** undoes individual strokes, including the final one.

Where a new outline crosses a finished design, the higher surface wins. Turn on **Merge** in the preview or press **M** to round the seam with extra dirt. The outline and dirt estimate update before you place it. You can still dig into the join or smooth it by hand.

## Codex Cloud

Select the Trailforge repository and use `bash setup.sh` as the Linux setup command. Setup needs GitHub release downloads. Run `$HOME/.local/bin/godot --headless -s resort_test.gd` for Park Life and `$HOME/.local/bin/godot --headless -s test.gd` to check terrain editing, menus, riding physics and crash recovery.

For all three desktop exports run `bash setup.sh --desktop`, then `bash package.sh` on Linux. The ZIPs appear in `build/`. The existing `--windows` setup option still installs just the Windows template. The desktop workflow runs the tests once, builds all three archives and launches the Linux export headlessly before publishing them together.

Godot Engine is distributed under the [MIT license](https://godotengine.org/license/).
