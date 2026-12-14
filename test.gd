extends SceneTree

func _initialize():
	run.call_deferred()

func run():
	var game = load("res://forest.tscn").instantiate()
	game.career.path = ""
	game.pause_menu.animate = false
	# Exercise defaults without changing the player's stored settings.
	game.pause_menu.settings_path = "user://test-view-%d.cfg" % OS.get_process_id()
	game.pause_menu.save_enabled = false
	game.jumps.path = "user://jump-test-%d.cfg" % OS.get_process_id()
	root.add_child(game)
	game.controls.reset()
	var events := check_park(game)
	print("Park guests, ghost laps, unlocks, slots, manual save and autosave: ",events)
	game.career = load("res://career.gd").new()
	game.career.path = ""
	game.pause_menu.career = game.career
	game.reset_map()
	var start = game.elevation(Vector3.ZERO)
	game.stroke(Vector3.ZERO,-1)
	var ok = events and game.elevation(Vector3.ZERO)<start and game.scoops.size()==1 and game.pile.visible
	var target = Vector3(3,0,2)
	var base = game.elevation(target)
	game.stroke(target,1)
	var peak = game.elevation(target)
	ok = ok and peak>base and game.scoops.is_empty() and not game.pile.visible
	game.stroke(target,0)
	var change := 0.0
	for i in game.heights.size():
		change += game.heights[i]-game.original[i]
	ok = ok and game.elevation(target)<peak and absf(change)<0.001
	print("Soil transfer and smoothing: ",ok)
	var old_height := 0.0
	for radius in [0.5,1.0,1.5]:
		game.radius = radius
		game.stroke(Vector3.ZERO,-1)
		ok = ok and game.pile.scale.z>old_height
		old_height = game.pile.scale.z
	var full = game.heights.duplicate()
	var count = game.history.size()
	ok = ok and game.scoops.size()==3 and not game.stroke(Vector3.ZERO,-1)
	ok = ok and game.heights==full and game.history.size()==count
	game.stroke(target,1)
	ok = ok and game.scoops.size()==2 and game.pile.scale.z<old_height
	var undo := InputEventKey.new()
	undo.keycode = KEY_Z
	undo.pressed = true
	game._input(undo)
	ok = ok and game.scoops.size()==3 and game.heights==full
	for i in 3:
		game.stroke(target,1)
	ok = ok and not game.pile.visible and not game.stroke(target,1)
	change = 0.0
	for i in game.heights.size():
		change += game.heights[i]-game.original[i]
	ok = ok and absf(change)<0.001
	print("Three scoops, overflow, undo and deposit: ",ok)
	var dirt := check_starter_dirt(game)
	print("Reduced dirt, fill estimate and deposit undo: ",dirt)
	var flight := check_flight(game)
	print("God Mode flight and noclip: ",flight)
	var summit := check_summit(game)
	print("Summit Send, six bikes coasting and pedalling: ",summit)
	ok = ok and dirt and flight and summit
	game.career = load("res://career.gd").new()
	game.career.path = ""
	game.pause_menu.career = game.career
	game.reset_map()
	var milestones := check_career(game)
	print("Career, saved terrain, God Mode, mounting and Sandbox: ",milestones)
	ok = ok and milestones
	# The rest of the suite starts with fresh maps, including the tree
	# felled in Gravity Run during the God Mode check.
	game.parked.clear()
	game.career = load("res://career.gd").new()
	game.career.path = ""
	game.pause_menu.career = game.career
	game.career.stage = 3
	game.career.park.axe = 0
	game.reset_map()
	game.change_access(false)
	for kind in game.JumpPlan.NAMES.size():
		var required := 0.0
		for tier in [0.45,1.0,1.37,3.0]:
			var result = check_design(game,kind,tier)
			var design = game.JumpPlan.new(game,Vector3.ZERO,0,kind,tier)
			print("Jump ",kind," size ",tier," (",snappedf(design.required,0.01)," m³): ",result)
			ok = ok and result and absf(design.required)>required
			required = absf(design.required)
	var terrain := check_terrain(game)
	print("Berm direction, bounds and terrain seams: ",terrain)
	ok = ok and terrain
	var clean := check_overfill(game)
	print("Overfill, neighbouring pile, undo and reuse: ",clean)
	ok = ok and clean
	var controls := check_controls(game)
	print("Movement, radius, pause, FPS and FOV: ",controls)
	ok = ok and controls
	var extras := check_extras(game)
	print("Bobbing, hidden menu and unlimited shovel: ",extras)
	ok = ok and extras
	var features := check_new_features(game)
	print("Overlaps, bike, five-step reset: ",features)
	ok = ok and features
	var upgrades := check_upgrades(game)
	print("Merge, giant builds, garage, suspension, wheelies and crashes: ",upgrades)
	ok = ok and upgrades
	var layout := check_drone(game)
	print("Drone, snapping, shape controls and excavation: ",layout)
	var dynamics := check_dynamics(game)
	print("Suspension, pumping, flight, braking and balance: ",dynamics)
	ok = ok and layout and dynamics
	var air := check_tricks(game)
	print("Front and back flips, whips and missed landings: ",air)
	var handling := check_handling(game)
	print("Drifting, cornering, pedal lockout and wipeouts: ",handling)
	var movement := check_body(game)
	print("Release to hop, flat-ground limits, body lean and landing: ",movement)
	ok = ok and air and handling and movement
	var physics19 := check_physics19(game)
	print("Uncapped descent, grip and late rotation: ",physics19)
	var forestry := check_forestry(game)
	print("Maps, tools, inventory, deck, HUD and tree impact: ",forestry)
	var fit := check_fit(game)
	print("Rider fit, cockpit and pedal contact: ",fit)
	var tracking := check_straight_and_landing(game)
	print("Straight tracking and chase camera on landing: ",tracking)
	ok = ok and physics19 and forestry and fit and tracking
	var lap := check_switchback(game)
	print("Hidden Switchback map, full T7 lap, restart and save isolation: ",lap)
	var jumps := check_fast_jumps(game)
	print("70 km/h takeoffs, landing zones and ride-outs: ",jumps)
	ok = ok and lap and jumps
	game.sound.stop()
	await create_timer(0.3).timeout
	quit(0 if ok else 1)

func key(game, code):
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = true
	game._input(event)

func check_design(game, kind: int, tier: float) -> bool:
	game.clear_design()
	game.wait_release = false
	game.heights = game.original.duplicate()
	game.packed.fill(0)
	game.loose.clear()
	game.spare_soil = 0.0
	game.radius = 1.0
	var supply := Vector3(-16,0,0)
	var point := Vector3(2,0,1)
	game.design_action(point,0.6)
	if game.choosing: return false
	game.stroke(supply,-1)
	var outside: PackedFloat32Array = game.heights.duplicate()
	game.stroke(point,1)
	game.design_action(point,0.3)
	if game.choosing: return false
	game.design_action(point,0.3)
	if not game.choosing: return false
	key(game,KEY_RIGHT)
	if not is_equal_approx(game.anchor.x,point.x+game.STEP): return false
	key(game,KEY_LEFT)
	if kind<game.JumpPlan.BASIC_COUNT:
		key(game,KEY_1+kind)
	else:
		key(game,KEY_9)
		if not game.drone.more.visible: return false
		game.drone.choices[kind].pressed.emit()
		if game.drone.more.visible: return false
	game.size_slider.value = tier*100
	key(game,KEY_E)
	key(game,KEY_ENTER)
	var plan = game.plan
	if game.choosing or plan.kind!=kind or not is_equal_approx(plan.scale_factor,tier) or game.wire.get_surface_count()!=1: return false
	if plan.remaining(game.heights)>0.00001 and game.smooth_jump(point): return false
	# Simulate a pre-existing stockpile for large designs, then use normal scoops.
	var stock := maxf(0.0,plan.remaining(game.heights)-0.35)
	for i in plan.cells:
		game.heights[i] += stock/(plan.area*plan.cells.size())
	var assisted := 0.0
	for j in 6:
		if plan.remaining(game.heights)<=0.00001: break
		game.stroke(supply+Vector3(0,0,j%8),-1)
		var scoop: float = game.scoops.back()
		assisted += plan.deposit(scoop,plan.remaining(game.heights))-scoop
		game.stroke(point,1)
	# The starting scoop may cross the outline. It must leave no
	# extra height on either shoulder, even on rotated mini jumps.
	if plan.remaining(game.heights)>0.00001 or game.smooth_jump(supply): return false
	for i in 7:
		if not game.smooth_jump(point) or not game.plan: return false
	if not game.smooth_jump(point) or game.plan or game.wire.get_surface_count()!=0: return false
	for i in plan.cells.size():
		if not is_equal_approx(game.heights[plan.cells[i]],plan.target[i]): return false
	var change := 0.0
	# Skip unmodified rows using packed-array comparisons.
	for row in game.N:
		var start: int = row*game.N
		var end: int = start+game.N
		if game.heights.slice(start,end)==game.original.slice(start,end): continue
		for i in range(start,end):
			change += game.heights[i]-game.original[i]
			if not plan.footprint.has(i) and game.heights[i]>outside[i]+0.00001:
				return false
	if absf(change*plan.area+game.spare_soil-stock-assisted)>0.001: return false
	key(game,KEY_Z)
	if game.passes!=7 or game.plan!=plan: return false
	key(game,KEY_X)
	return game.plan==null and not game.guide.visible

func check_overfill(game) -> bool:
	game.clear_design()
	game.heights = game.original.duplicate()
	game.packed.fill(0)
	game.loose.clear()
	game.spare_soil = 0.0
	game.scoops.clear()
	var point := Vector3(4,0,3)
	game.radius = 0.5
	game.scoops.append(0.14)
	game.stroke(point+Vector3(1.25,0,0),1)
	var neighbour: PackedFloat32Array = game.heights.duplicate()
	game.radius = 2.0
	for i in 3:
		game.scoops.append(0.14)
		game.stroke(point,1)
	var before: PackedFloat32Array = game.heights.duplicate()
	var plan = game.JumpPlan.new(game,point,0,0,0.45)
	game.plan = plan
	if not game.smooth_jump(point): return false
	key(game,KEY_Z)
	if game.heights!=before or game.spare_soil!=0: return false
	for i in 8:
		if not game.smooth_jump(point): return false
	for i in game.heights.size():
		if not plan.footprint.has(i) and absf(game.heights[i]-neighbour[i])>0.00001: return false
	if absf(game.spare_soil+plan.required-0.42)>0.0001: return false
	var reserve: float = game.spare_soil
	var next := Vector3(-4,0,3)
	game.plan = game.JumpPlan.new(game,next,0,1,0.45,false,Vector3.ONE,0,1,game.JumpPlan.Pace.COMPACT)
	for i in 8:
		if not game.smooth_jump(next): return false
	return game.spare_soil<reserve

func check_controls(game) -> bool:
	var wheel := InputEventMouseButton.new()
	wheel.pressed = true
	wheel.button_index = MOUSE_BUTTON_WHEEL_DOWN
	for i in 20:
		game._input(wheel)
	var ok: bool = game.radius==0.25
	var start: float = game.eye.position.y
	key(game,KEY_SPACE)
	game.move_player(0.1,false)
	var v: float = game.vertical_speed
	key(game,KEY_SPACE)
	ok = ok and game.eye.position.y>start and not game.grounded and game.vertical_speed==v
	for i in 90: game.move_player(1.0/60,false)
	ok = ok and game.grounded and is_equal_approx(start,game.eye.position.y)
	game.move_player(0.2,true)
	ok = ok and game.eye.position.y<start-0.5
	game.move_player(0.2,false)
	ok = ok and is_equal_approx(start,game.eye.position.y)
	key(game,KEY_ESCAPE)
	var menu = game.pause_menu
	ok = ok and paused and menu.visible and not game.can_process() and menu.can_process()
	ok = ok and menu.logo.is_visible_in_tree() and menu.logo.texture != null
	menu.settings_button.pressed.emit()
	var previous: float = menu.slider.value
	menu.slider.value = 92
	ok = ok and menu.settings.visible and game.eye.fov==92
	menu.slider.value = previous
	var previous_volume: float = menu.volume.value
	menu.volume.value = 0
	ok = ok and AudioServer.is_bus_mute(0)
	menu.volume.value = 50
	ok = ok and not AudioServer.is_bus_mute(0) and is_equal_approx(db_to_linear(AudioServer.get_bus_volume_db(0)),0.5)
	menu.volume.value = previous_volume
	var old_fps: bool = menu.show_fps.button_pressed
	menu.show_fps.button_pressed = true
	ok = ok and game.fps.visible and game.fps.text.ends_with(" FPS")
	menu.show_fps.button_pressed = false
	ok = ok and not game.fps.visible
	menu.show_fps.button_pressed = old_fps
	menu.open_controls()
	var c = menu.controls
	ok = ok and c.visible
	c.toggles["Crouch"].button_pressed = true
	c.toggles["Sprint"].button_pressed = true
	c.begin("Sprint")
	var event := InputEventKey.new()
	event.keycode = KEY_R
	event.pressed = true
	menu._input(event)
	ok = ok and c.keys["Sprint"]==KEY_R and c.listening==""
	c.handle_toggle(event)
	ok = ok and c.active("Sprint")
	c.handle_toggle(event)
	ok = ok and not c.active("Sprint")
	event.keycode = KEY_C
	c.handle_toggle(event)
	ok = ok and c.active("Crouch")
	c.begin("Dig")
	event.keycode = KEY_SPACE
	menu._input(event)
	ok = ok and c.keys["Jump"]==-MOUSE_BUTTON_LEFT and c.keys["Dig"]==KEY_SPACE
	var stored := ConfigFile.new()
	c.store(stored)
	var restored = load("res://controls.gd").new()
	restored.setup(stored,menu.close_controls)
	ok = ok and restored.keys==c.keys and restored.toggles["Sprint"].button_pressed and restored.toggles["Crouch"].button_pressed
	restored.free()
	c.reset()
	menu.close_controls()
	ok = ok and menu.settings.visible and c.keys==c.DEFAULTS
	ok = ok and game.sound.samples[-1].data!=game.sound.samples[1].data
	menu.back()
	menu.resume_button.pressed.emit()
	return ok and not paused and not menu.visible and game.can_process()

func check_extras(game) -> bool:
	var menu = game.pause_menu
	var old: float = menu.bob.value
	menu.bob.value = 100
	game.bob_phase = 0
	var peak: float = game.step_bob(0.25,0.45,4.0)
	if not is_equal_approx(peak,0.055): return false
	menu.bob.value = 50
	game.bob_phase = 0
	if not is_equal_approx(game.step_bob(0.25,0.45,4.0),peak/2): return false
	if game.step_bob(0.25,0,4.0)!=0: return false
	menu.bob.value = 0
	if game.step_bob(0.25,0.45,4.0)!=0: return false
	menu.bob.value = old
	menu.open()
	var secret = menu.secret_button
	if secret.modulate.a!=0 or menu.god_mode: return false
	secret.mouse_entered.emit()
	if secret.modulate.a!=1: return false
	secret.mouse_exited.emit()
	if secret.modulate.a!=0: return false
	secret.mouse_entered.emit()
	secret.pressed.emit()
	menu.answer.text_submitted.emit("wrong")
	if menu.god_mode or not menu.puzzle.visible: return false
	if menu.god_toggle.visible: return false
	var solution := ""
	for marker in [7,18,1,16,5,19,18,20,1,19,20,25]:
		solution += String.chr(96+marker)
	menu.save_enabled = true
	menu.answer.text_submitted.emit(solution)
	menu.save_enabled = false
	if secret.visible or not menu.god_toggle.visible or not menu.god_toggle.button_pressed: return false
	# A fresh menu loads the unlock, but never enables it automatically.
	var restored = load("res://pause_menu.gd").new()
	restored.settings_path = menu.settings_path
	restored.save_enabled = false
	game.add_child(restored)
	restored.setup(game.eye,game.shovel)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(menu.settings_path))
	if restored.secret_button.visible or not restored.god_toggle.visible or restored.god_mode: return false
	restored.god_toggle.button_pressed = true
	if not restored.god_mode or restored.puzzle.visible: return false
	restored.free()
	menu.resume()
	game.heights = game.original.duplicate()
	game.packed.fill(0)
	game.spare_soil = 0
	game.loose.clear()
	game.scoops.clear()
	game.radius = 1.0
	var point := Vector3.ZERO
	for i in 5:
		if not game.stroke(Vector3(-12,0,0),-1): return false
		if not game.stroke(Vector3(12,0,0),1): return false
	if not game.scoops.is_empty() or not game.pile.visible: return false
	for kind in game.JumpPlan.NAMES.size():
		game.heights = game.original.duplicate()
		game.packed.fill(0)
		game.plan = game.JumpPlan.new(game,point,0.3,kind,3.0)
		if kind==game.JumpPlan.HOLE:
			if game.stroke(point,1) or not game.smooth_jump(point): return false
			game.spare_soil = 0
			game.clear_design()
			continue
		if not game.stroke(point,1): return false
		if absf(game.plan.remaining(game.heights))>0.00001: return false
		if game.stroke(point,1) or not game.smooth_jump(point): return false
		game.clear_design()
	menu.open()
	menu.god_toggle.button_pressed = false
	if not menu.god_toggle.visible or menu.god_mode: return false
	menu.god_toggle.button_pressed = true
	if not menu.god_mode or menu.puzzle.visible: return false
	menu.god_toggle.button_pressed = false
	menu.resume()
	if menu.god_mode or game.pile.visible or game.stroke(point,1): return false
	for i in game.scoop_limit:
		if not game.stroke(point,-1): return false
	return not game.stroke(point,-1)

func check_terrain(game) -> bool:
	for kind in [3,4]:
		var design = game.JumpPlan.new(game,Vector3(24,0,23),0.4,kind)
		if not design.valid: return false
		var edge = game.JumpPlan.new(game,Vector3(game.EXTENT-0.1,0,0),0,kind)
		if edge.valid: return false
		var bank: Vector3 = design.trail_point(0.58,0.5)
		if not design.contains(bank) or design.profile(0.58,0.5)<1: return false
		if design.profile(-0.9,0.5)>0.01 or design.profile(0.58,0)>0.001: return false
		if (bank-design.center).dot(design.side)*(1 if kind==3 else -1)<=0: return false
		for t in [0.1,0.5,0.9]:
			var uv = design.trail_coords(design.trail_point(0.3,t)-design.center)
			if not uv.is_equal_approx(Vector2(0.3,t)): return false
	if game.EXTENT!=128 or game.STEP!=0.125: return false
	var far_mesh = game.chunks[0].mesh
	game.stroke(Vector3(88,0,88),-1)
	if game.chunks[0].mesh!=far_mesh or game.history.back().cells.size()>300: return false
	# Four separate meshes share the vertex at (88,88).
	var y: float = game.elevation(Vector3(88,0,88))
	for z in [26,27]:
		for x in [26,27]:
			var tile = game.chunks[z*game.TILES+x].mesh.surface_get_arrays(0)
			var idx = (27-z)*game.TILE*(game.TILE+1)+(27-x)*game.TILE
			if not is_equal_approx(tile[Mesh.ARRAY_VERTEX][idx].y,y): return false
	return true

func check_new_features(game) -> bool:
	var menu = game.pause_menu
	game.reset_map()
	menu.set_god_mode(true)
	for pair in [[1,3],[4,2],[3,4],[2,0]]:
		game.heights = game.original.duplicate()
		game.packed.fill(0)
		game.spare_soil = 0
		for j in 2:
			var point := Vector3(0.2*j,0,3)
			var before: PackedFloat32Array = game.heights.duplicate()
			var mask: PackedByteArray = game.packed.duplicate()
			var design = game.JumpPlan.new(game,point,0.35*j,pair[j],1.15,false,Vector3.ONE,0,1,game.JumpPlan.Pace.COMPACT)
			game.plan = design
			game.stroke(point,1)
			for pass_index in 8:
				if not game.smooth_jump(point): return false
			if j==1:
				var overlap := 0
				for i in design.cells:
					if mask[i]!=0:
						overlap += 1
						if game.heights[i]+0.00001<before[i]: return false
				if overlap==0: return false
	menu.set_god_mode(false)
	# Start at the approach to the test tabletop, not the distant trailhead.
	game.eye.position = Vector3(0,game.elevation(Vector3(0,0,9))+1.65,9)
	menu.open()
	menu.open_garage()
	menu.pickers[0].color = Color.BLUE
	menu.spawn_button.pressed.emit()
	var bike = game.bike
	if paused or not bike.visible or bike.model.paint.albedo_color!=Color.BLUE or not bike.chase.current: return false
	var start: Vector3 = bike.position
	var airborne := false
	for j in 120:
		bike.advance(game,1.0/60,1,0,false)
		airborne = airborne or not bike.on_ground
	if not airborne or bike.position.z>=start.z-4: return false
	# Steer after touching down. Steering in the air deliberately whips.
	for j in 90:
		if bike.on_ground: break
		bike.advance(game,1.0/60,0,0,false)
	if not bike.on_ground or bike.crashed: return false
	for j in 90: bike.advance(game,1.0/60,0,1,true)
	if bike.crashed or absf(bike.speed)>0.01 or bike.yaw==0: return false
	menu.open()
	menu.open_garage()
	menu.dismount_button.pressed.emit()
	if bike.visible or not game.eye.current or not game.shovel.visible: return false
	var built: PackedFloat32Array = game.heights.duplicate()
	menu.open()
	for cancel_at in 5:
		menu.open_reset()
		for i in cancel_at: menu.confirm_button.pressed.emit()
		menu.cancel_button.pressed.emit()
		if game.heights!=built or not menu.main.visible: return false
	menu.open_reset()
	for i in 5:
		if game.heights!=built or menu.reset_stage!=i: return false
		menu.confirm_button.pressed.emit()
	return not paused and game.heights==game.original and game.history.is_empty() and game.packed.count(1)==0 and game.loose.is_empty()

func check_upgrades(game) -> bool:
	var menu = game.pause_menu
	var bike = game.bike
	if menu.presets.item_count!=6: return false
	for i in menu.presets.item_count:
		menu.open()
		menu.open_garage()
		if i==0 and not check_preview(menu.preview): return false
		menu.presets.select(i)
		menu.presets.item_selected.emit(i)
		menu.pickers[2].color = Color.YELLOW
		menu.pickers[3].color = Color.RED
		menu.start_ride()
		if bike.model.rim.albedo_color!=Color.YELLOW or bike.model.helmet.albedo_color!=Color.RED: return false
		if bike.model.spec!=bike.Model.BIKES[i]: return false
		if i==4 and bike.radius>0.16: return false
		for n in 15: bike.advance(game,1.0/60,0,0,false)
		if (bike.compression.x>0)!=(i!=4) or (bike.compression.y>0)!=(i in [0,2,3,5]): return false
		for n in 64: bike.advance(game,1.0/60,1,0,false,true)
		if bike.wheelie<0.4: return false
		if i==5 and bike.speed<6.5: return false
		for n in 32: bike.advance(game,1.0/60,0,0,true)
		if bike.wheelie>0: return false
		key(game,KEY_E)
		if bike.visible or menu.bike_active: return false
	menu.open()
	menu.start_ride()
	bike.on_ground = false
	bike.lift = -15
	bike.advance(game,0.04,0,0,false)
	if not bike.crashed: return false
	for n in 22: game._process(0.1)
	if bike.crashed or not bike.visible or game.shovel.visible or not bike.chase.current: return false
	if bike.model.helmet.albedo_color!=Color.RED or not menu.bike_active: return false
	bike.position.z = 1.01-game.EXTENT
	bike.speed = 9
	bike.advance(game,0.04,0,0,false)
	if not bike.crashed: return false
	game.reset_map()
	menu.set_god_mode(true)
	game.choosing = true
	game.anchor = Vector3.ZERO
	game.heading = 0
	game.preview(2,0)
	if game.merge_button.visible: return false
	game.size_slider.value = 800
	if not game.plan.valid or game.plan.scale_factor!=8: return false
	key(game,KEY_ENTER)
	game.stroke(Vector3.ZERO,1)
	for n in 8:
		if not game.smooth_jump(Vector3.ZERO): return false
	game.choosing = true
	game.preview(3,0)
	if not game.merge_button.visible: return false
	var unmerged = game.plan
	key(game,KEY_M)
	if not game.plan.merge or game.plan.required<=unmerged.required: return false
	for j in game.plan.cells.size():
		if game.plan.target[j]<unmerged.target[j]: return false
	key(game,KEY_ENTER)
	if game.merge_button.visible: return false
	game.stroke(Vector3.ZERO,1)
	for n in 8:
		if not game.smooth_jump(Vector3.ZERO): return false
	return game.plan==null

func check_drone(game) -> bool:
	game.reset_map()
	game.pause_menu.set_god_mode(false)
	key(game,KEY_B)
	if not game.choosing or not game.drone.camera.current or game.shovel.visible: return false
	if not game.worker.external or game.drone.camera.projection!=Camera3D.PROJECTION_PERSPECTIVE: return false
	var camera_start: Vector3 = game.drone.camera.position
	var anchor_start: Vector3 = game.anchor
	var scroll := InputEventMouseButton.new()
	scroll.button_index = MOUSE_BUTTON_WHEEL_UP
	scroll.position = Vector2(730,360)
	scroll.pressed = true
	game._input(scroll)
	if game.anchor!=anchor_start or game.drone.camera.position==camera_start: return false
	key(game,KEY_HOME)
	game.anchor = Vector3(1.32,0,2.63)
	key(game,KEY_G)
	if not game.anchor.is_equal_approx(Vector3(1.25,0,2.75)): return false
	key(game,KEY_RIGHT)
	if not is_equal_approx(game.anchor.x,1.5): return false
	# Q/E always rotate freely, even with a position grid selected.
	var before_turn: float = game.heading
	key(game,KEY_Q)
	if not is_equal_approx(game.heading,before_turn+deg_to_rad(0.5)): return false
	game.drone.rotate_by(2.375)
	var release := InputEventKey.new()
	release.keycode = KEY_Q
	game._input(release)
	var turned: float = game.heading
	if not is_equal_approx(turned,before_turn+deg_to_rad(2.875)) or game.plan.cells.is_empty(): return false
	if game.drone.turn_key!=KEY_NONE: return false
	key(game,KEY_E)
	release.keycode = KEY_E
	game._input(release)
	turned -= deg_to_rad(0.5)
	if not is_equal_approx(game.heading,turned): return false
	key(game,KEY_9)
	key(game,KEY_ESCAPE)
	if game.drone.more.visible or not game.choosing: return false
	key(game,KEY_2)
	game.drone.knobs[5].value = 60
	var mellow = game.plan
	game.drone.knobs[5].value = 220
	var steep = game.plan
	if steep.profile(0,0.76)-steep.profile(0,0.73)<0.08: return false
	if not is_equal_approx(steep.profile(0,0.76),steep.profile(0.7,0.76)): return false
	if steep.profile(0.96,0.76)>0.16*steep.size.y: return false
	if not is_equal_approx(steep.profile(0,0.76),mellow.profile(0,0.76)): return false
	if steep.profile(0,0.63)>=mellow.profile(0,0.63) or steep.required>=mellow.required: return false
	key(game,KEY_4)
	if game.drone.knobs[5].visible: return false
	key(game,KEY_7)
	game.drone.adjust("Reset shape")
	if not game.drone.knobs[5].visible or game.plan.lip!=1: return false
	game.drone.knobs[1].value = 150
	game.drone.knobs[2].value = 75
	game.drone.knobs[3].value = 130
	game.drone.knobs[4].value = 25
	if not game.plan.size.is_equal_approx(game.JumpPlan.SIZES[6]*Vector3(1.5,0.75,1.3)): return false
	var click := InputEventMouseButton.new()
	click.position = Vector2(720,360)
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	game._input(click)
	var start: Vector3 = game.anchor
	var motion := InputEventMouseMotion.new()
	motion.position = click.position+Vector2(120,0)
	game._input(motion)
	if game.anchor==start or not game.anchor.is_equal_approx(game.anchor.snapped(Vector3.ONE*0.25)): return false
	click.pressed = false
	game._input(click)
	if not is_equal_approx(game.heading,turned) or not game.plan.forward.is_equal_approx(Vector3.FORWARD.rotated(Vector3.UP,turned)): return false
	game.drone.adjust("↶ Left")
	if not is_equal_approx(game.heading,PI/12): return false
	key(game,KEY_ESCAPE)
	if not game.eye.current or not game.shovel.visible or game.drone.visible or game.worker.external: return false
	key(game,KEY_B)
	key(game,KEY_8)
	var centre: Vector3 = game.anchor
	var original: float = game.elevation(centre)
	key(game,KEY_ENTER)
	if not game.eye.current or game.drone.ghost.get_surface_count()!=0: return false
	for n in 8:
		if not game.smooth_jump(centre): return false
	if game.elevation(centre)>=original or game.spare_soil<=0: return false
	var spare: float = game.spare_soil
	key(game,KEY_Z)
	if game.spare_soil>=spare or game.passes!=7: return false
	game.clear_design()
	return true

class Track:
	const EXTENT := 100
	var roller := false
	func elevation(p: Vector3) -> float:
		if not roller: return 0
		return 0.5*pow(sin(PI*clampf(-p.z/5,0,1)),2)

func check_dynamics(game) -> bool:
	var track := Track.new()
	var bike = game.bike
	var coast := 0.0
	for trial in 6:
		bike.hide()
		bike.mount(game,0,game.pause_menu.bike_colours())
		bike.position = Vector3(0,bike.radius,1.5)
		bike.pitch = 0
		bike.yaw = 0
		track.roller = trial<2
		for n in 60: bike.advance(track,1.0/60,0,0,false)
		if bike.compression.x<0.025 or bike.compression.y<0.025: return false
		bike.speed = 5
		match trial:
			0,1:
				for n in 360:
					var z: float = bike.position.z
					bike.advance(track,1.0/120,0,0,false,false,trial==1 and z<0.35 and z> -2.8)
					if bike.position.z< -6: break
				if bike.position.z>= -6 or bike.crashed: return false
				if trial==0: coast = bike.speed
				elif bike.speed<coast+0.1: return false
			2:
				bike.hop()
				bike.advance(track,0.15,0,0,false)
				if bike.on_ground or bike.compression!=Vector2.ZERO or bike.lift<=0: return false
				bike.advance(track,0.9,0,0,false)
				if not bike.on_ground or bike.crashed: return false
			3:
				bike.advance(track,0.2,0,0,false,false,false,true)
				if bike.speed>=4 or bike.compression.x<=bike.compression.y: return false
			4:
				bike.advance(track,0.9,0,0,false,true)
				if bike.contact[0] or not bike.contact[1] or bike.wheelie<0.4: return false
				bike.advance(track,0.65,0,0,false,false,false,false,true)
				if not bike.contact[0] or bike.crashed: return false
			5:
				for n in 120:
					bike.weight_target = 1
					bike.advance(track,1.0/60,0,0,false,true)
				if not bike.crashed or bike.reason!="Looped out": return false
	return true

func check_preview(preview) -> bool:
	if preview.view.size.x<1200 or preview.view.msaa_3d==Viewport.MSAA_DISABLED: return false
	var original: Transform3D = preview.lens.transform
	var motion := InputEventMouseMotion.new()
	motion.relative = Vector2(80,20)
	preview._gui_input(motion)
	if preview.lens.transform!=original: return false
	motion.button_mask = MOUSE_BUTTON_MASK_LEFT
	preview._gui_input(motion)
	if preview.lens.transform==original: return false
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.double_click = true
	click.pressed = true
	preview._gui_input(click)
	return preview.lens.transform.is_equal_approx(original)

func check_tricks(game) -> bool:
	var track := Track.new()
	var bike = game.bike
	for expected in ["Backflip","Front flip","Whip","180°","360°","Missed the rotation","Landed sideways"]:
		bike.hide()
		bike.mount(game,0,game.pause_menu.bike_colours())
		bike.position = Vector3.UP*bike.radius
		bike.pitch = 0
		bike.yaw = 0
		bike.speed = 6
		bike.hop()
		# Repeat the same launch with about 1.6 seconds of airtime.
		bike.lift = 7.85
		for frame in 116:
			var flip := 0.0
			if expected=="Backflip" and frame<86: flip = 1
			if expected=="Front flip" and frame<86: flip = -1
			if expected=="Missed the rotation" and frame<22: flip = 1
			var steer := 0.0
			if expected=="Landed sideways" and frame<20: steer = 1
			if expected=="Whip" and frame<12: steer = 1
			if expected=="180°" and frame<38: steer = -1
			if expected=="360°" and frame<75: steer = 1
			bike.advance(track,1.0/60,-flip,steer,false)
		if bike.crashed:
			if bike.reason!=expected: return false
		elif not bike.on_ground or bike.trick!=expected: return false
		elif bike.fakie!=(expected=="180°"): return false
		elif bike.speed<=0 or absf(bike.yaw)>0.05: return false
		if expected=="180°":
			bike.advance(track,1.5,0,0,true)
			if bike.fakie or bike.crashed: return false
	# A long drop permits multiple turns in either direction.
	for side in [-1,1]:
		bike.reset_motion(track)
		bike.position.y += 40
		bike.on_ground = false
		bike.advance(track,2.7,0,side,false)
		if bike.whip*side<TAU*2 or bike.crashed: return false
	return true

func check_handling(game) -> bool:
	var track := Track.new()
	var bike = game.bike
	var coast := 0.0
	bike.hide()
	bike.mount(game,0,game.pause_menu.bike_colours())
	for trial in 5:
		bike.position = Vector3.UP*bike.radius
		bike.yaw = 0
		bike.reset_motion(track)
		bike.advance(track,0.4,0,0,false)
		bike.speed = 10
		bike.advance(track,0.4,0,1,trial==1,false,false,trial==2,trial==3)
		if bike.crashed: return false
		if trial==0:
			coast = bike.yaw
		elif trial in [1,2,3]:
			if bike.yaw<=coast*1.2: return false
			if trial==2:
				if bike.skid!=0 or bike.rolling.y<=0: return false
			else:
				if bike.skid<0.9 or bike.drift_view<0.05 or bike.slip<1 or absf(bike.rolling.y)>0.1: return false
				bike.advance(track,0.55,0,0,false)
				if bike.skid>0 or absf(bike.slip)>0.1: return false
		else:
			bike.advance(track,0.1,1,0,false)
			bike.hop()
			var motion := InputEventMouseMotion.new()
			motion.relative = Vector2(0,350)
			game._input(motion)
			bike.advance(track,0.22,1,0,false)
			if bike.spin!=0 or bike.weight_target!=0: return false
			bike.advance(track,0.04,0,0,false)
			bike.advance(track,0.12,1,0,false)
			if bike.spin>=-0.1: return false
	for cause in ["Nose first","Looped out","Landed sideways","Hard landing","Missed the rotation"]:
		bike.position = Vector3.UP*bike.radius
		bike.yaw = 0
		bike.reset_motion(track)
		bike.speed = 8
		bike.crash(cause)
		bike.advance(track,0.45,0,0,false)
		var separation: Vector3 = bike.wipeout.rider-bike.wipeout.frame
		if cause=="Nose first" and separation.z>=-1: return false
		if cause=="Looped out" and separation.z<=1: return false
		if cause=="Landed sideways" and absf(separation.x)<1: return false
		bike.advance(track,1.5,0,0,false)
		if not bike.chase.transform.is_finite() or bike.wipeout.impact<0: return false
		bike.recover(track)
		if bike.crashed or bike.speed!=0 or not bike.visible: return false
	return true

func check_body(game) -> bool:
	var track := Track.new()
	var bike = game.bike
	bike.hide()
	bike.mount(game,0,game.pause_menu.bike_colours())
	var release := InputEventKey.new()
	release.keycode = KEY_SPACE
	release.pressed = false
	for trial in 4:
		bike.position = Vector3.UP*bike.radius
		bike.yaw = 0
		bike.reset_motion(track)
		bike.advance(track,0.55,0,0,false)
		var hips: Vector3 = bike.model.rider.global_transform*Vector3(0,0.69,0.22)
		var sag: float = bike.compression.x
		if trial==3:
			bike.speed = 9
			bike.advance(track,0.5,0,1,false)
			if bike.lean<0.5 or bike.counterlean<0.25 or bike.model.rider.rotation.z>=0: return false
			if bike.model.head.rotation.y<0.1: return false
			if bike.bar_angle<0.05 or not is_equal_approx(bike.model.wheels[0].rotation.y,bike.bar_angle): return false
			var grip: Vector3 = bike.model.bars_pivot.global_transform*(bike.model.grips+Vector3.LEFT*0.32)
			if not grip.is_equal_approx(bike.model.arms[3].global_position): return false
			continue
		key(game,KEY_SPACE)
		bike.advance(track,1.2,0,0,false)
		if not bike.on_ground or not bike.charging or bike.preload_amount<1: return false
		if bike.compression.x<sag+0.005: return false
		var loaded: Vector3 = bike.model.rider.global_transform*Vector3(0,0.69,0.22)
		if loaded.y>hips.y-0.1: return false
		game._input(release)
		if bike.on_ground or bike.charging or bike.lift<2.9: return false
		var peak_spin := 0.0
		var peak_impact := 0.0
		for i in 90:
			bike.advance(track,1.0/60,trial-1,0,false,false,trial!=1)
			peak_spin = maxf(peak_spin,absf(bike.spin))
			peak_impact = maxf(peak_impact,bike.landing)
		if peak_spin>PI or bike.trick!="": return false
		if trial==1 and (bike.crashed or peak_impact<0.25 or bike.landing>0.04): return false
	return true

class Descent:
	const EXTENT := 1000
	var grade := 0.39
	var grip := 1.0
	func elevation(p: Vector3) -> float:
		return p.z*grade
	func tyre_surface(_p: Vector3) -> Vector2:
		return Vector2(grip,0.25)

func check_physics19(game) -> bool:
	var hill := Descent.new()
	var bike = game.bike
	for index in 6:
		bike.hide()
		bike.mount(game,index,game.pause_menu.bike_colours())
		bike.position = Vector3.ZERO
		bike.yaw = 0
		bike.reset_motion(hill)
		bike.advance(hill,7,0,0,false)
		print("Coasting on 39% grade, bike ",index,"   ",snappedf(3.6*bike.speed,0.1)," km/h")
		if bike.crashed or not (bike.speed*3.6>50 and bike.speed*3.6<63) or bike.gyro<0.1: return false
	# Full effort should settle around 40 km/h on the starter hill. 70
	# is reserved for a very steep drop, with no artificial speed limit.
	for grade in [0.072,0.39,0.55]:
		hill.grade = grade
		bike.position = Vector3.ZERO
		bike.reset_motion(hill)
		bike.advance(hill,12,1,0,false)
		var kmh: float = bike.speed*3.6
		print("Pedalling on ",grade*100,"% grade: ",snappedf(kmh,0.1)," km/h")
		if grade==0.072 and (kmh<37 or kmh>43): return false
		if grade==0.39 and (kmh<58 or kmh>=70): return false
		if grade==0.55 and kmh<70: return false
	hill.grade = 0
	var stopping := 0.0
	for grip in [0.65,1.14]:
		hill.grip = grip
		bike.position = Vector3.ZERO
		bike.reset_motion(hill)
		bike.advance(hill,0.4,0,0,false)
		bike.speed = 11
		bike.advance(hill,0.42,0,0,true)
		if bike.grip_remaining>=grip or bike.rider.offset.z>=0: return false
		if stopping>0 and bike.speed>=stopping-0.4: return false
		stopping = bike.speed
	bike.reset_motion(hill)
	bike.hop()
	bike.lift = 7.9
	bike.advance(hill,0.6,0,0,false)
	bike.advance(hill,0.4,-1,0,false)
	if absf(bike.spin)<0.9: return false
	game.stop_ride()
	return true

func check_forestry(game) -> bool:
	var menu = game.pause_menu
	var timber = game.timber
	game.reset_map()
	menu.open()
	menu.open_maps()
	menu.map_buttons[1].pressed.emit()
	if paused or game.map_id!=1 or timber.logs!=0 or not game.woodland.bush: return false
	key(game,KEY_2)
	if not timber.equipped or game.shovel.visible or not timber.axe.visible: return false
	# The persisted first tree and the timber test jump are in the old clearing.
	game.eye.position = Vector3(0,game.elevation(Vector3(0,0,9))+1.65,9)
	var tree = timber.trunks[0]
	game.eye.look_at(tree.position+Vector3.UP*1.3)
	if timber.aim()!=0 or not game.tree_contact(tree.position,0.2): return false
	for n in 3:
		game.buffered = -1
		timber.use_axe(0.41)
		if game.sound.stream!=game.sound.samples["fell" if n==2 else "chop"]: return false
	if timber.logs!=4 or game.tree_contact(tree.position,0.2): return false
	timber.chop(0)
	key(game,KEY_I)
	if not menu.bag.visible or not paused or timber.logs!=4: return false
	menu.close_inventory()
	key(game,KEY_1)
	if timber.equipped or not game.shovel.visible: return false
	var p := Vector3(0,0,3)
	game.eye.rotation = Vector3(-0.36,0,0)
	game.begin_design(p)
	key(game,KEY_2)
	# A compact wooden kicker fits the four logs from one tree.
	game.drone.pace.select(game.JumpPlan.Pace.COMPACT)
	game.drone.pace.item_selected.emit(game.drone.pace.selected)
	game.drone.wood.button_pressed = true
	if game.plan.log_cost()!=4 or game.drone.place.disabled: return false
	game.size_slider.value = 240
	key(game,KEY_ENTER)
	if not game.choosing or timber.logs!=4 or not game.drone.place.disabled: return false
	game.size_slider.value = 100
	key(game,KEY_ENTER)
	if game.choosing or timber.logs!=0 or game.planks.is_empty() or game.tyre_surface(p).y>0.1: return false
	var deck: float = game.elevation(p)
	game.start_ride(0,menu.bike_colours())
	game.bike.speed = 9
	var air := 0.0
	for n in 140:
		game.bike.advance(game,1.0/120,0,0,false)
		air = maxf(air,game.bike.air_time)
		if game.bike.crashed: return false
	if air<0.12 or game.bike.position.z>=p.z: return false
	menu.hud_mode.select(1)
	game._process(0.016)
	if game.hints.visible or not game.hud.text.ends_with("km/h") or not game.hud.visible: return false
	menu.hud_mode.select(2)
	game._process(0.016)
	if game.hud.visible or game.hints.visible or game.fps.visible: return false
	menu.hud_mode.select(0)
	game.stop_ride()
	var neighbour: Vector3 = timber.trunks[100].position
	game.switch_map(2)
	if not game.decks.structures.is_empty() or timber.logs or not game.planks.is_empty() or game.eye.position.z<80 or game.grade<0.33: return false
	var trunk: Vector3 = timber.trunks[0].position
	game.begin_design(trunk)
	if not game.blocked or not game.drone.place.disabled: return false
	game.clear_design()
	game.start_ride(1,menu.bike_colours())
	var bike = game.bike
	bike.position = trunk+Vector3.BACK*1.8
	bike.yaw = 0
	bike.reset_motion(game)
	bike.speed = 10
	bike.advance(game,0.18,0,0,false)
	if not bike.crashed or bike.reason!="Tree strike": return false
	game.switch_map(1)
	if not timber.trunks[100].position.is_equal_approx(neighbour): return false
	if game.decks.structures.is_empty() or game.elevation(p)!=deck or timber.trunks[0].visible or not game.planks.size(): return false
	key(game,KEY_Z)
	if not game.decks.structures.is_empty() or timber.logs!=4 or not game.planks.is_empty() or game.elevation(p)>=deck: return false
	game.reset_map()
	if timber.logs or not timber.trunks[0].visible: return false
	return true

func check_fit(game) -> bool:
	var menu = game.pause_menu
	menu.open()
	menu.open_garage()
	for index in menu.presets.item_count:
		menu.presets.select(index)
		menu.presets.item_selected.emit(index)
		for person in 2:
			menu.rider_choice.select(person)
			menu.rider_choice.item_selected.emit(person)
			var previous := 0.0
			for fit in 3:
				menu.size_choice.select(fit)
				menu.size_choice.item_selected.emit(fit)
				var model = menu.preview.bike
				game.worker.pose(game,0)
				var walking = game.worker.body
				if walking.rider_id!=person or walking.fit!=fit or is_instance_valid(walking.braid)!=(person==1): return false
				if not is_equal_approx(walking.scale.y,model.stature*model.factor): return false
				if walking.head.get_parent()!=walking or model.head.get_parent()!=model.rider: return false
				if walking.prints[0].get_shader_parameter("pattern_offset")!=person*0.5: return false
				if walking.jersey.albedo_color!=model.jersey.albedo_color or walking.trim.albedo_color!=model.trim.albedo_color: return false
				if model.rider_id!=person or model.fit!=fit or model.spec!=model.BIKES[index]: return false
				if not is_equal_approx(2*model.radius*model.factor,model.spec.wheel*0.0254): return false
				if model.half_base<=previous: return false
				if model.prints.size()!=2 or is_instance_valid(model.braid)!=(person==1): return false
				if model.prints[0].get_shader_parameter("pattern_offset")!=person*0.5: return false
				var colours: Array = menu.bike_colours()
				colours[4] = Color.CORAL
				var original_frame = model.frame
				model.configure(index,colours,person,fit)
				if original_frame!=model.frame: return false
				for ink in model.prints:
					if ink.get_shader_parameter("dye")!=Color.CORAL: return false
				menu.refresh_bike()
				previous = model.half_base
				model.steer(0.19)
				model.pose(0.04,0.02,0.8,0,0.25,0.4,0,0.16)
				for j in 2:
					var grip: Vector3 = model.bars_pivot.global_transform*(model.grips+Vector3.RIGHT*(j*2-1)*model.grip_offset)
					var pedal: Vector3 = model.frame.global_transform*(model.platforms[j].position+Vector3.UP*0.058)
					if grip.distance_to(model.arms[j*4+3].global_position)>0.001: return false
					if pedal.distance_to(model.boots[j].global_position)>0.001: return false
	menu.start_ride()
	var active = game.bike.model
	if active.fit!=2 or active.rider_id!=1 or not is_equal_approx(game.bike.axle,active.half_base*active.factor): return false
	if game.worker.visible: return false
	game.stop_ride()
	if not game.worker.visible or game.worker.body.rider_id!=active.rider_id: return false
	for external in [true,false]:
		game.worker.set_external(external)
		for part in game.worker.parts:
			var mode := GeometryInstance3D.SHADOW_CASTING_SETTING_ON if external else GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
			if part.cast_shadow!=mode: return false
	return true

func check_straight_and_landing(game) -> bool:
	var track := Track.new()
	var bike = game.bike
	game.start_ride(0,game.pause_menu.bike_colours())
	for speed in [6,11,17,23]:
		bike.yaw = 0
		bike.position = Vector3.ZERO
		bike.reset_motion(track)
		bike.advance(track,0.5,0,0,false)
		bike.speed = speed
		bike.advance(track,0.38,0,1,false)
		var heading: float = bike.yaw
		bike.advance(track,2,0,0,false)
		if bike.crashed or absf(heading)<0.01 or absf(bike.yaw-heading)>0.001: return false
	for fps in [30,60,120]:
		for angle in [5,-12,30]:
			bike.yaw = 0
			bike.position = Vector3.ZERO
			bike.reset_motion(track)
			bike.speed = 10
			bike.on_ground = false
			bike.contact = [false,false]
			bike.lift = -2
			bike.whip = deg_to_rad(angle)
			bike.update_pose(track)
			var offset: Vector3 = bike.chase.position-bike.position
			bike.advance(track,1.0/fps,0,0,false)
			if not bike.on_ground or bike.crashed: return false
			if offset.distance_to(bike.chase.position-bike.position)>2.0/fps: return false
			if angle==5 and absf(bike.yaw)>0.001: return false
			bike.advance(track,2,0,0,false)
			if absf(bike.drift_view)>0.02 or absf(bike.whip)>0.01: return false
	game.stop_ride()
	return true

func check_career(game) -> bool:
	var c = game.career
	var menu = game.pause_menu
	var tool = game.timber
	if game.EXTENT!=80 or game.scoop_limit!=3 or c.stage!=0: return false
	game.begin_design(Vector3.ZERO)
	key(game,KEY_8)
	key(game,KEY_9)
	if game.drone.more.visible or game.plan.kind!=0 or game.drone.wood.visible or game.drone.examples.visible: return false
	for i in 8:
		if game.drone.choices[i].disabled!=(i>=6): return false
	key(game,KEY_6)
	key(game,KEY_7)
	if game.plan.kind!=5 or game.drone.place.disabled: return false
	key(game,KEY_ENTER)
	if game.choosing or game.plan.kind!=5 or game.plan.cells.is_empty(): return false
	game.clear_design()
	game.switch_map(1)
	key(game,KEY_2)
	if tool.equipped or game.map_id!=0: return false
	menu.set_god_mode(true)
	if game.EXTENT!=128 or game.level()!=4 or not tool.trunks[0].visible: return false
	game.begin_design(Vector3.ZERO)
	game.preview(9,0)
	game.drone.wood.button_pressed = true
	game.place_design()
	if game.planks.is_empty() or c.built!=0 or tool.logs: return false
	game.switch_map(2)
	if game.map_id!=2: return false
	key(game,KEY_2)
	if not tool.equipped: return false
	tool.chop(0)
	if not tool.felled.has(0): return false
	menu.set_god_mode(false)
	if game.map_id!=0 or game.level()!=0 or game.scoop_limit!=3 or tool.equipped: return false
	if game.planks.is_empty() or c.ridden or c.built: return false
	game.reset_map()
	for j in 5:
		var p := Vector3(-6,0,6-j*3)
		game.begin_design(p)
		game.place_design()
		game.spare_soil = 2
		for k in 8:
			if not game.smooth_jump(p): return false
		if c.built!=j+1: return false
	key(game,KEY_Z)
	if c.built!=4 or not game.smooth_jump(Vector3(-6,0,-6)): return false
	if c.stage!=0 or c.built!=5: return false
	menu.third_person.button_pressed = true
	menu.animate = true
	game.start_ride(0,menu.bike_colours())
	if not game.view.boarding: return false
	for n in 12: game._process(0.09)
	if game.view.boarding or c.stage!=0: return false
	game.bike.speed = 6
	for n in 6: game._process(0.08)
	# The former distance and build counters alone cannot open land.
	if c.stage!=0 or game.scoop_limit!=3 or game.EXTENT!=80: return false
	game.stop_ride()
	for n in 12: game._process(0.09)
	if game.bike.visible or not game.view.follow.current: return false
	menu.animate = false
	menu.third_person.button_pressed = false
	c.ride(0,Vector3(-6,0,8),Vector3(-6,0,-8))
	c.ride(0,Vector3(-6,0,8),Vector3(-6,0,-8))
	if c.ridden!=5 or c.local_rides[0]!=5 or c.park.credits!=150: return false
	c.path = "user://test-%d.save" % Time.get_ticks_usec()
	c.save(game)
	var saved = load("res://career.gd").new()
	saved.path = c.path
	if c.dirty or saved.load_game()!=0 or saved.stage!=0 or saved.local_rides[0]!=5 or saved.features.size()!=5: return false
	# Older saves have a total ride count and no season fields.
	var file := FileAccess.open_compressed(c.path,FileAccess.READ,FileAccess.COMPRESSION_ZSTD)
	var old: Dictionary = file.get_var(false)
	file.close()
	old.erase("local_rides")
	old.erase("features")
	old.stage = 2
	old.park.erase("medals")
	old.park.erase("sizes")
	old.park.erase("shovel")
	old.park.erase("axe")
	old.park.credits = 500
	old.finished = [false,false,false]
	file = FileAccess.open_compressed(c.path,FileAccess.WRITE,FileAccess.COMPRESSION_ZSTD)
	file.store_var(old)
	file.close()
	var legacy = load("res://career.gd").new()
	legacy.path = c.path
	if legacy.load_game()!=0 or not legacy.available(1) or legacy.available(2): return false
	if legacy.park.shovel!=2 or legacy.park.axe!=0: return false
	if legacy.park.credits!=500 or legacy.park.medals.size()!=4 or legacy.local_rides[1]!=0: return false
	DirAccess.remove_absolute(c.path)
	c.path = ""
	var before: float = game.elevation(Vector3(-6,0,0))
	game.reset_map()
	saved.restore(game)
	if not is_equal_approx(before,game.elevation(Vector3(-6,0,0))): return false
	for j in range(6,101):
		var p := Vector3(j%10*3-12,0,floori(j/10.0)*3-12)
		c.complete(0,game.JumpPlan.new(game,p,0,0))
		c.ride(0,p+Vector3.BACK,p+Vector3.FORWARD)
		if c.ridden!=j or c.stage!=0: return false
	# Start the season with the income from just the first five rides.
	c.park.credits = 150
	if not check_season(game): return false
	if c.available(4) or game.level()!=4 or game.scoop_limit!=5 or game.stroke_time!=0.20: return false
	var shop = game.park
	c.park.credits = 6000
	for tier in range(1,5):
		shop.buy(1)
		if tier>1: shop.buy(0)
		if game.axe_tier!=tier or game.shovel_tier!=tier: return false
		var logs: int = tool.logs
		for hit in game.Equipment.HITS[tier]:
			if tool.logs!=logs: return false
			tool.chop(tier)
		if tool.logs!=logs+game.Equipment.LOGS[tier]: return false
	var left: int = c.park.credits
	shop.buy(0)
	shop.buy(1)
	return c.park.credits==left and game.scoop_limit==12 and game.stroke_time==0.09

func check_season(game) -> bool:
	var park = game.park
	var menu = game.pause_menu
	var c = game.career
	var b = game.bike
	for hud in 3:
		menu.hud_mode.select(hud)
		game._process(0)
		if not game.progress.visible or game.progress.title.text!="OPENING DAY": return false
	menu.set_god_mode(true)
	game._process(0)
	if game.progress.visible or park.begin(park.Mode.RACE,0,0) or park.eligible(0): return false
	menu.set_god_mode(false)
	menu.hud_mode.select(0)
	for stage in 4:
		var map: int = park.Season.MAP[stage]
		game.switch_map(map)
		if game.map_id!=map or c.stage!=stage: return false
		if b.visible: game.stop_ride(false)
		if stage==1:
			if game.scoop_limit!=3 or game.axe_tier!=-1 or game.EXTENT!=128: return false
			var wallet: int = park.data.credits
			park.buy(1)
			park.buy(0)
			if game.scoop_limit!=5 or game.axe_tier!=0 or park.data.credits!=wallet-300: return false
			game.begin_design(Vector3.ZERO)
			key(game,KEY_8)
			key(game,KEY_9)
			if game.drone.more.visible or game.plan.kind!=7: return false
			game.clear_design()
		# Clear a corridor for reproducible guest runs. Course length, gates,
		# rider approval and the event result all come from live physics.
		if map>0:
			for i in game.timber.trunks.size():
				if absf(game.timber.trunks[i].position.x)<2:
					for n in 3: game.timber.chop(i)
		if c.stage!=stage or park.begin(park.Mode.RACE,0,stage): return false
		var start: float = c.Check.START[stage]
		if map==0: game.reset_map()
		for idx in park.Season.FEATURES[stage]:
			var kind: int = 1 if idx==1 else (2 if idx==4 and stage>0 else 0)
			var offset: float = 7+idx*7
			# Stretch the rollers on the steep fall line to avoid bucking
			# the rider over the bars as they pick up speed.
			var dims := Vector3(1,0.4,1.65) if stage==3 and idx>=5 else Vector3(1,0.65,1)
			var plan = game.JumpPlan.new(game,Vector3(0,0,start-offset),0,kind,0.75,false,dims,0,1,game.JumpPlan.Pace.COMPACT)
			plan.finish(game)
			c.complete(map,plan)
		if park.ready_for(stage) or park.route.builds.size()!=park.Season.FEATURES[stage]: return false
		if not park.begin(park.Mode.GUEST,park.Season.RIDER[stage]): return false
		for frame in 3000:
			game.tick(1.0/60)
			if not park.active: break
		if not park.route.has("air"+str(park.Season.RIDER[stage])): return false
		if map>0:
			if park.ready_for(stage): return false
			# Give the new venue a beginner run and a practice lap to
			# finish the local contracts without hosting an event.
			for visitor in ([0,1] if stage==3 else [0]):
				if not park.begin(park.Mode.GUEST,visitor): return false
				for frame in 3000:
					game.tick(1.0/60)
					if not park.active: break
			if not park.begin(park.Mode.RACE): return false
			park.countdown = 0
			for frame in 2100:
				b.advance(game,1.0/60,1,0,stage==3 and b.speed>15)
				park.step(1.0/60)
				if not park.active: break
		if not park.ready_for(stage) or c.stage!=stage: return false
		if not park.begin(park.Mode.RACE,0,stage): return false
		park.countdown = 0
		for frame in 2100:
			b.advance(game,1.0/60,1,0,stage==3 and b.speed>15)
			park.step(1.0/60)
			if not park.active: break
		if park.active or not menu.park_menu.visible: return false
		menu.park_menu.close()
		menu.resume()
		print(park.message)
		if c.stage!=stage+1 or not c.park.medals[stage]: return false
		if stage==1 and (game.scoop_limit!=5 or not c.available(1)): return false
		if stage==0 and park.ready_for(0): return false # Larger area needs its own guest run.
	game.switch_map(0)
	return c.stage==4

func check_switchback(game) -> bool:
	var menu = game.pause_menu
	var bike = game.bike
	var stage: int = game.career.stage
	var ridden: int = game.career.ridden
	var previous: int = game.map_id
	menu.open()
	menu.open_maps()
	if menu.map_buttons[3].visible or menu.descriptions[3].visible: return false
	game.switch_map(3)
	if game.map_id!=previous: return false
	menu.close_trail_menu()
	menu.set_god_mode(true)
	menu.presets.select(0)
	menu.rider_choice.select(0)
	menu.select_bike(0)
	menu.size_choice.select(1)
	menu.open_maps()
	if not menu.map_buttons[3].visible or menu.map_buttons[3].disabled: return false
	menu.map_buttons[3].pressed.emit()
	if game.map_id!=3 or not bike.visible or game.planks.is_empty(): return false
	menu.hud_mode.select(0)
	game._process(0.0)
	if game.progress.title.text!="ROLL IN": return false
	if not ride_switchback(game): return false
	key(game,KEY_R)
	if bike.speed!=0 or absf(game.course.locate(bike.position).x)>0.1: return false
	game.stop_ride()
	if game.course.jump_marks.size()!=8: return false
	game.begin_design(game.course.line(46))
	if not game.drone.examples.visible: return false
	for i in game.course.RECIPES.size():
		var recipe: Array = game.course.RECIPES[i]
		game.drone.examples.item_selected.emit(i+1)
		if game.plan.kind!=recipe[1] or game.drone.wood.button_pressed!=recipe[7]: return false
		if game.drone.pace.selected!=game.JumpPlan.Pace.TRAIL: return false
		if not is_equal_approx(game.plan.scale_factor,recipe[2]/100.0): return false
		if not game.drone.dimensions().is_equal_approx(Vector3(recipe[3],recipe[4],recipe[5])/100): return false
		if i==0 and not is_equal_approx(game.plan.size.z,16.5): return false
	game.clear_design()
	var spot: Vector3 = game.course.line(25)
	var ground: float = game.elevation(spot)
	if not game.stroke(spot,-1): return false
	key(game,KEY_Z)
	if not is_equal_approx(game.elevation(spot),ground): return false
	game.reset_map()
	if game.planks.is_empty() or not is_equal_approx(game.elevation(spot),ground): return false
	menu.set_god_mode(false)
	return game.map_id==0 and not game.course and not game.career.archived.has(3) and game.career.stage==stage and game.career.ridden==ridden

# A reproducible ride using only the same digital inputs as a player.
# The line is a steering reference. The physics engine owns both position
# and speed throughout, including launch, flight and landing.
func ride_switchback(game) -> bool:
	var bike = game.bike
	var course = game.course
	var pedaling := false
	var brake := false
	var airtime := 0.0
	var landings := 0
	var jump := 0
	for frame in 60*90:
		var local: Vector2 = course.locate(bike.position)
		var s := local.x
		if absf(local.y)>2.85 or bike.crashed: return false
		if s>=course.FINISH: return landings>=8 and bike.on_ground
		var ahead: Vector3 = course.line(s+clampf(bike.speed*0.5,3.8,6.8))-bike.position
		var error := wrapf(atan2(-ahead.x,-ahead.z)-bike.yaw,-PI,PI)
		var steer := signf(error) if bike.on_ground and absf(error)>0.013 else 0.0
		var target := 0.0
		if s<16: target = 10
		if s>191 and s<258: target = 11.4
		if s>269 and s<295 or s>379 and s<431: target = 11.6
		if s>561 and s<625: target = 12.0
		if bike.on_ground:
			pedaling = target>0 and bike.speed<target+(0.4 if pedaling else -0.4)
			brake = bike.speed>14 and (s>124 and s<140 or s>308 and s<325 or s>493 and s<511)
		if jump<course.jump_marks.size():
			var to_lip: float = course.jump_marks[jump][0]-s
			if to_lip<3.2 and not bike.charging: bike.begin_hop()
			if to_lip<0.6:
				bike.release_hop()
				jump += 1
		bike.advance(game,1.0/60,float(pedaling),steer,brake)
		if bike.on_ground and airtime>0.5: landings+=1
		airtime = bike.air_time
	return false


# Use the real bike, terrain, suspension and contact detection. Test the
# first sustained flight instead of counting a bounce on the run-out.
func check_fast_jumps(game) -> bool:
	var bike = game.bike
	for map in [0,1,2]:
		if map!=game.map_id: game.switch_map(map)
		game.reset_map()
		game.timber.bins.clear() # Test a cleared run-in.
		game.start_ride(0,game.pause_menu.bike_colours())
		if map==0 and not check_flow_hop(game): return false
		for kind in [2,6,8,9,10,15,16,17]:
			for factor in ([0.45,1.0,2.0] if kind==2 and map==0 else [1.0]):
				game.heights = game.original.duplicate()
				game.packed.fill(0)
				var design = game.JumpPlan.new(game,Vector3.ZERO,0,kind,factor)
				design.finish(game)
				bike.position = design.trail_point(0,0)+Vector3.BACK*3
				bike.yaw = 0
				bike.reset_motion(game)
				bike.speed = 70.0/3.6
				bike.lift = bike.speed*tan(bike.pitch)
				var touchdown := -1.0
				for frame in 240:
					var air: float = bike.air_time
					bike.advance(game,1.0/60,0.2,0,false)
					if bike.crashed: return false
					if touchdown<0 and bike.on_ground and air>0.18:
						touchdown = design.trail_coords(bike.position-design.center).y
					if -bike.position.z>design.size.z*0.5+6: break
				# The step-up catch begins earlier than the double.
				var catch_start := 0.53 if kind==6 else 0.59
				if touchdown<catch_start or touchdown>1 or bike.speed<12 or -bike.position.z<design.size.z*0.5+6:
					print("Failed landing on map ",map," / ",game.JumpPlan.NAMES[kind]," at ",touchdown)
					return false
	return true

func check_starter_dirt(game) -> bool:
	game.reset_map()
	var point := Vector3.ZERO
	game.begin_design(point)
	game.preview(2,0)
	var design = game.plan
	var loads: int = design.fill_scoops(design.remaining(game.heights))
	if loads<10 or loads>16 or not ("%d full scoops" % loads in game.drone.info.text): return false
	game.place_design()
	for j in loads:
		if not game.stroke(Vector3(8,0,j%5),-1): return false
		if not game.stroke(point,1): return false
		var left: int = design.fill_scoops(design.remaining(game.heights))
		if left!=loads-j-1: return false
		if left>0 and game.smooth_jump(point): return false
	key(game,KEY_Z)
	if game.scoops.size()!=1 or design.fill_scoops(design.remaining(game.heights))!=1: return false
	if not game.stroke(point,1): return false
	for j in 8:
		if not game.smooth_jump(point): return false
	if game.spare_soil>0.1401 or game.career.built!=1: return false
	for j in design.cells.size():
		if not is_equal_approx(game.heights[design.cells[j]],design.target[j]): return false
	print("Starter tabletop: ",loads," scoops")
	return true

func check_flight(game) -> bool:
	var menu = game.pause_menu
	key(game,KEY_SPACE)
	key(game,KEY_SPACE)
	key(game,KEY_L)
	if game.flying or game.noclip: return false
	menu.set_god_mode(true)
	key(game,KEY_SPACE)
	game.jump_tap = 0
	key(game,KEY_SPACE)
	if game.flying: return false
	key(game,KEY_SPACE)
	if not game.flying or game.noclip or game.grounded: return false
	game.eye.rotation.x = 0
	game.fly_player(Vector3.UP,0.1)
	var y: float = game.feet
	game.move_player(0.1,false)
	if not is_equal_approx(game.feet,y): return false
	for i in 4: game.fly_player(Vector3.DOWN,0.1)
	var floor_y: float = game.elevation(game.eye.position)
	if not is_equal_approx(game.feet,floor_y): return false
	key(game,KEY_L)
	for i in 3: game.fly_player(Vector3.DOWN,0.1)
	if not game.noclip or game.eye.position.y>=floor_y: return false
	key(game,KEY_L)
	if game.noclip or game.feet<floor_y: return false
	key(game,KEY_L)
	key(game,KEY_SPACE)
	key(game,KEY_SPACE)
	if game.flying or game.noclip: return false
	key(game,KEY_SPACE)
	key(game,KEY_SPACE)
	game.start_ride(0,menu.bike_colours())
	if game.flying: return false
	game.stop_ride(false)
	key(game,KEY_SPACE)
	key(game,KEY_SPACE)
	key(game,KEY_L)
	menu.set_god_mode(false)
	return not game.flying and not game.noclip

func check_summit(game) -> bool:
	var menu = game.pause_menu
	var bike = game.bike
	var previous: PackedFloat32Array = game.heights.duplicate()
	menu.open()
	menu.open_maps()
	if menu.map_buttons[4].visible or menu.descriptions[4].visible: return false
	menu.visit(4)
	game.switch_map(4)
	if game.map_id!=0: return false
	menu.close_trail_menu()
	menu.set_god_mode(true)
	menu.open_maps()
	if not menu.map_buttons[4].visible or menu.map_buttons[4].disabled: return false
	menu.map_buttons[4].pressed.emit()
	if game.map_id!=4 or not bike.visible or game.EXTENT!=96 or not menu.god_mode: return false
	if not game.timber.trunks[0].visible: return false
	var course = game.course
	if game.elevation(course.line(0))-game.elevation(course.line(114))<80: return false
	if not is_equal_approx(game.elevation(course.line(115)),game.elevation(course.line(125))): return false
	for model in 6:
		game.start_ride(model,menu.bike_colours())
		for pedal in [0.0,1.0]:
			key(game,KEY_R)
			var start := 0.0
			var landed := false
			var stopped := false
			for frame in 60*18:
				var s: float = course.locate(bike.position).x
				var air: float = bike.air_time
				bike.advance(game,1.0/60,pedal if s<180 else 0.0,0,s>course.FINISH+6)
				if bike.crashed: return false
				if air==0 and bike.air_time>0: start = s
				if bike.on_ground and air>1.0:
					if s<course.CATCH or s>course.RUNOUT or s-start<18 or s-start>39 or air<1.65: return false
					landed = true
				if landed and bike.speed<0.1:
					stopped = true
					break
			if not landed or not stopped: return false
			if game.jumps.last.y<12 or game.jumps.last.z<1.65: return false
			if game.jumps.best.x<game.jumps.last.x: return false
	var best: Vector3 = game.jumps.best
	key(game,KEY_R)
	if game.jumps.last!=Vector3.ZERO or game.jumps.best!=best: return false
	bike.jump_landed.emit(Vector3(best.x+1,1,0.5))
	if game.jumps.best!=best+Vector3.RIGHT: return false
	game.reset_map()
	if game.heights!=course.built_heights: return false
	menu.set_god_mode(false)
	bike.jump_landed.emit(Vector3(500,500,500))
	if game.jumps.best!=best+Vector3.RIGHT: return false
	var other = load("res://jump_hud.gd").new()
	other.path = game.jumps.path
	game.add_child(other)
	var persisted: bool = other.best==game.jumps.best
	other.free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(game.jumps.path))
	return persisted and game.map_id==0 and game.EXTENT==80 and game.heights==previous and not game.career.archived.has(4) and game.career.built==1 and game.career.ridden==0

func check_park(game) -> bool:
	var park = game.park
	var menu = game.pause_menu
	var bike = game.bike
	menu.open()
	menu.park_menu.open()
	for tab in menu.park_menu.TABS.size(): menu.park_menu.page(tab)
	menu.park_menu.close()
	menu.resume()
	if park.route.area.size!=Vector2(28,116): return false
	park.resize_area(125)
	if park.route.area.size.x!=35: return false
	var side: int = game.career.complete(0,game.JumpPlan.new(game,Vector3(16,0,4),0,0))
	if park.route.builds!=[side] or not park.route.points.has(Vector3(16,0,4)): return false
	park.resize_area(100)
	if not park.route.builds.is_empty(): return false
	game.career.undo(0,side)
	# Flat terrain must fail even if the guest finishes. An off-line
	# build, a stack at one point and 15 identical rollers cannot qualify.
	if park.begin(park.Mode.GUEST,0) or "15 builds" not in park.message: return false
	# Test a flat, recorded route with no actual airtime.
	for idx in 15:
		game.career.complete(0,game.JumpPlan.new(game,Vector3(0,0,65-idx*7),0,idx%2,0.6))
		if idx==13 and park.begin(park.Mode.GUEST,0): return false
	if not park.begin(park.Mode.GUEST,0) or not park.guest.model.river: return false
	for frame in 1800:
		game.tick(1.0/60)
		if not park.active: break
	if park.has(2) or not "Bad trail" in park.message: return false
	game.reset_map()
	for pace in [0.6,1.0]:
		if not park.begin(park.Mode.RACE): return false
		park.countdown = 0
		for frame in 1500:
			bike.advance(game,1.0/60,pace,0,false)
			park.step(1.0/60)
			if not park.active: break
	if not park.has(6) or not park.route.has("best"): return false
	var origin: Vector3 = park.route.points[0]
	for x in [16,0,0]:
		game.career.complete(0,game.JumpPlan.new(game,origin+Vector3(x,0,-6),0,0))
	if park.route.builds.size()!=1: return false
	park.resize_area(125)
	if park.route.builds.size()!=1 or park.route.builds[0]!=game.career.serial: return false
	park.resize_area(100)
	for index in range(1,15):
		var offset := 6+index*7
		game.career.complete(0,game.JumpPlan.new(game,origin+Vector3(0,0,-offset),0,0))
	if park.begin(park.Mode.GUEST,0) or park.route.styles!=1 or park.Season.task(park,0)[0]!=park.Season.Task.VARIETY: return false
	var kicker_id := 0
	for j in 3:
		var plan = game.JumpPlan.new(game,origin+Vector3(0,0,-6-j*7),0,1 if j==1 else 0,0.75,false,Vector3(1,0.65,1),0,1,game.JumpPlan.Pace.COMPACT)
		plan.finish(game)
		var id: int = game.career.complete(0,plan)
		if j==1: kicker_id = id
	if park.route.builds.size()!=15 or park.route.styles!=2 or park.ready_for(0): return false
	for guest in 3:
		if not park.begin(park.Mode.GUEST,guest): return false
		for frame in 1800:
			game.tick(1.0/60)
			if not park.active: break
		if park.active or not bike.visible or not bike.chase.current: return false
	if not park.has(2) or not park.has(4) or not park.route.has("pro"): return false
	for race in 2:
		if not park.begin(park.Mode.RACE): return false
		park.countdown = 0
		for frame in 1500:
			bike.advance(game,1.0/60,1,0,false)
			park.step(1.0/60)
			if not park.active: break
		if park.active: return false
	if not park.ready_for(0) or park.has(11) or park.data.credits<640: return false
	park.data.credits = 800
	park.buy(1)
	park.buy(3)
	if park.data.credits!=800 or park.bucket or game.axe_tier!=-1: return false
	park.buy(2)
	park.buy(2)
	park.buy(0)
	if park.data.credits!=150 or game.scoop_limit!=5 or not park.data.lift: return false
	park.data.credits = 1200
	park.buy(3)
	if park.data.credits!=0 or not park.bucket: return false
	park.lift()
	if park.horizontal(bike.position,park.route.points[0])>0.01: return false
	game.stop_ride(false)
	if not game.stroke(Vector3.ZERO,-1) or game.scoops[-1]<0.55: return false
	var slots = menu.saves
	var previous: String = slots.prefix
	slots.prefix = "user://unit-%d-" % OS.get_process_id()
	game.career.path = slots.file(0)
	slots.tick(game,119.9)
	if FileAccess.file_exists(game.career.path): return false
	var before_save: String = game.career.toast
	slots.tick(game,0.11)
	if not FileAccess.file_exists(game.career.path) or not slots.indicator.visible: return false
	if game.career.toast!=before_save: return false
	slots.tick(game,0.6)
	if not is_equal_approx(slots.indicator.modulate.a,0.75): return false
	slots.tick(game,2.3)
	if not slots.indicator.visible: return false
	slots.tick(game,0.11)
	if slots.indicator.visible: return false
	game.career.park.credits = 72
	menu.save_enabled = true
	slots.manual()
	menu.save_enabled = false
	var loaded = load("res://career.gd").new()
	loaded.path = game.career.path
	if loaded.load_game()!=0 or loaded.park.credits!=72 or not loaded.park.lift or loaded.park.shovel!=1 or not loaded.park.bucket: return false
	if loaded.park.routes[0].best.result!=park.route.best.result: return false
	game.career.undo(0,kicker_id)
	if park.ready_for(0) or park.route.styles!=1 or park.route.has("air0"): return false
	var config := ConfigFile.new()
	slots.unlocked[0] = true
	slots.active = 3
	slots.store(config)
	var copy = load("res://save_slots.gd").new()
	copy.read(config)
	var separate: bool = copy.active==3 and not copy.unlocked[3] and copy.unlocked[0]
	copy.free()
	for i in 5:
		if i>0 and FileAccess.file_exists(slots.file(i)): return false
		if slots.file(i)==slots.file(i,true): return false
	DirAccess.remove_absolute(game.career.path)
	DirAccess.remove_absolute(menu.settings_path)
	slots.prefix = previous
	slots.active = 0
	slots.unlocked[0] = false
	game.career.path = ""
	game.reset_map()
	if not park.route.builds.is_empty() or not park.has(6): return false
	return separate

# At trail speed a passive roll lands on the table. Pump and release
# before the crest to reach the downslope. Keep the same approach speed.
func check_flow_hop(game) -> bool:
	var b = game.bike
	var plan = game.JumpPlan.new(game,Vector3.ZERO,0,2)
	plan.finish(game)
	for hop in [false,true]:
		b.yaw = 0
		b.position = plan.trail_point(0,0)+Vector3.BACK*6
		b.reset_motion(game)
		b.speed = 40./3.6
		b.lift = b.speed*tan(b.pitch)
		var touchdown := -1.0
		for frame in 360:
			var t: float = plan.trail_coords(b.position-plan.center).y
			var lip: float = (0.36-t)*plan.size.z
			if hop and lip<4.55 and lip>0.45 and not b.charging: b.begin_hop()
			if hop and lip<=0.45 and b.charging: b.release_hop()
			var previous: float = b.air_time
			b.advance(game,1./120.,0.3,0,false)
			if b.crashed: return false
			if b.on_ground and previous>0.085:
				touchdown = t
				break
		print("40 km/h tabletop, hop ",hop," landed at ",snappedf(touchdown,0.01))
		if hop and (touchdown<0.64 or touchdown>1.): return false
		if not hop and (touchdown<0.36 or touchdown>=0.64): return false
	return true
