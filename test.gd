extends SceneTree

func _initialize():
	run.call_deferred()

func run():
	var game = load("res://forest.tscn").instantiate()
	root.add_child(game)
	# Exercise defaults without changing the player's stored settings.
	game.pause_menu.save_enabled = false
	game.controls.reset()
	var start = game.elevation(Vector3.ZERO)
	game.stroke(Vector3.ZERO,-1)
	var ok = game.elevation(Vector3.ZERO)<start and game.scoops.size()==1 and game.pile.visible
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
	for kind in game.JumpPlan.NAMES.size():
		var required := 0.0
		for tier in [0.45,1.0,1.37,3.0]:
			var result = check_design(game,kind,tier)
			var design = game.JumpPlan.new(game,Vector3.ZERO,0,kind,tier)
			print("Jump ",kind," size ",tier," (",snappedf(design.required,0.01)," m³): ",result)
			ok = ok and result and design.required>required
			required = design.required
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
	key(game,KEY_1+kind)
	game.size_slider.value = tier*100
	key(game,KEY_D)
	key(game,KEY_ENTER)
	var plan = game.plan
	if game.choosing or plan.kind!=kind or not is_equal_approx(plan.scale_factor,tier) or game.wire.get_surface_count()!=1: return false
	if plan.remaining(game.heights)>0.00001 and game.smooth_jump(point): return false
	# Simulate a pre-existing stockpile for large designs, then use normal scoops.
	var stock := maxf(0.0,plan.remaining(game.heights)-0.35)
	for i in plan.cells:
		game.heights[i] += stock/(plan.area*plan.cells.size())
	for j in 6:
		if plan.remaining(game.heights)<=0.00001: break
		game.stroke(supply+Vector3(0,0,j%8),-1)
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
	for i in game.heights.size():
		change += game.heights[i]-game.original[i]
		if not plan.footprint.has(i) and game.heights[i]>outside[i]+0.00001:
			return false
	if absf(change*plan.area+game.spare_soil-stock)>0.001: return false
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
	game.plan = game.JumpPlan.new(game,next,0,1,0.45)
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
	menu.close_puzzle()
	menu.set_god_mode(true)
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
		if not game.stroke(point,1): return false
		if absf(game.plan.remaining(game.heights))>0.00001: return false
		if game.stroke(point,1) or not game.smooth_jump(point): return false
		game.clear_design()
	menu.open()
	secret.mouse_exited.emit()
	if secret.modulate.a!=1: return false
	secret.pressed.emit()
	menu.resume()
	if menu.god_mode or game.pile.visible or game.stroke(point,1): return false
	for i in 3:
		if not game.stroke(point,-1): return false
	return not game.stroke(point,-1)

func check_terrain(game) -> bool:
	for kind in [3,4]:
		var design = game.JumpPlan.new(game,Vector3(24,0,23),0.4,kind)
		if not design.valid: return false
		var edge = game.JumpPlan.new(game,Vector3(31.9,0,0),0,kind)
		if edge.valid: return false
		var bank: Vector3 = design.trail_point(0.58,0.5)
		if not design.contains(bank) or design.profile(0.58,0.5)<1: return false
		if design.profile(-0.9,0.5)>0.01 or design.profile(0.58,0)>0.001: return false
		if (bank-design.center).dot(design.side)*(1 if kind==3 else -1)<=0: return false
		for t in [0.1,0.5,0.9]:
			var uv = design.trail_coords(design.trail_point(0.3,t)-design.center)
			if not uv.is_equal_approx(Vector2(0.3,t)): return false
	var far_mesh = game.chunks[0].mesh
	game.stroke(Vector3(24,0,24),-1)
	if game.chunks[0].mesh!=far_mesh: return false
	# Four separate meshes share the vertex at (24,24).
	var y: float = game.elevation(Vector3(24,0,24))
	for z in [6,7]:
		for x in [6,7]:
			var tile = game.chunks[z*game.TILES+x].mesh.surface_get_arrays(0)
			var idx = (7-z)*game.TILE*(game.TILE+1)+(7-x)*game.TILE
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
			var design = game.JumpPlan.new(game,point,0.35*j,pair[j],1.15)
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
	menu.open()
	menu.open_garage()
	menu.bike_colour.color = Color.BLUE
	menu.spawn_button.pressed.emit()
	var bike = game.bike
	if paused or not bike.visible or bike.paint.albedo_color!=Color.BLUE or not bike.chase.current: return false
	var start: Vector3 = bike.position
	var airborne := false
	for j in 120:
		bike.advance(game,1.0/60,1,0,false)
		airborne = airborne or not bike.on_ground
	if not airborne or bike.position.z>=start.z-4: return false
	for j in 90: bike.advance(game,1.0/60,0,1,true)
	if absf(bike.speed)>0.01 or bike.yaw==0: return false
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
