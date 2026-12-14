extends CanvasLayer

const Plan = preload("res://jump_plan.gd")
const Course = preload("res://flow_line.gd")
var joiner := preload("res://join_menu.gd").new()
var bend := HSlider.new()
var pace := OptionButton.new()
var examples := OptionButton.new()
var camera := Camera3D.new()
var more := PanelContainer.new()
var browse := Button.new()
var panel := PanelContainer.new()
var info := Label.new()
var place := Button.new()
var wood := CheckButton.new()
var knobs: Array[HSlider] = []
var captions: Array[Label] = []
var choices: Array[Button] = []
var return_pointer := Vector2.ZERO
var azimuth := 0.0
var tilt := 0.82
var dragging := 0
var turn_key := KEY_NONE
var turn_time := 0.0
var start := Vector3.ZERO
var game
var spacing := OptionButton.new()
var lattice := ImmediateMesh.new()
var ghost := ImmediateMesh.new()
var raw_anchor := Vector3.ZERO
const STEPS = [0.0,0.25,0.5,1.0]

func card(node: Control):
	var box := StyleBoxFlat.new()
	box.bg_color = Color("102923f5")
	box.set_corner_radius_all(12)
	box.set_content_margin_all(16)
	node.add_theme_stylebox_override("normal" if node is Label else "panel",box)

func setup(world):
	game = world
	hide()
	game.add_child(camera)
	camera.fov = 61
	add_child(panel)
	panel.position = Vector2(16,16)
	panel.custom_minimum_size.x = 296
	card(panel)
	var stack := VBoxContainer.new()
	panel.add_child(stack)
	stack.add_theme_constant_override("separation",2)
	var title := Label.new()
	title.text = "TRAIL DESIGN    /    FREE CAM"
	title.modulate = Color("ffda91")
	title.add_theme_font_size_override("font_size",19)
	stack.add_child(title)
	var grid := GridContainer.new()
	grid.columns = 2
	stack.add_child(grid)
	for i in Plan.BASIC_COUNT:
		var b := Button.new()
		b.text = "%d   %s" % [i+1,Plan.NAMES[i]]
		b.custom_minimum_size = Vector2(130,30)
		b.focus_mode = Control.FOCUS_NONE
		b.toggle_mode = true
		grid.add_child(b)
		choices.append(b)
		b.pressed.connect(select_design.bind(i))
	browse.text = "9    More…"
	browse.focus_mode = Control.FOCUS_NONE
	browse.pressed.connect(toggle_more)
	stack.add_child(browse)
	pace.position = Vector2(716,16)
	pace.custom_minimum_size = Vector2(270,38)
	pace.focus_mode = Control.FOCUS_NONE
	for option in ["Flow   •   40 km/h + hop","Trail   •   roll at 45 km/h","Compact   •   low speed"]:
		pace.add_item(option)
	pace.item_selected.connect(game.resize_preview)
	add_child(pace)
	examples.position = Vector2(338,16)
	examples.custom_minimum_size = Vector2(300,38)
	examples.focus_mode = Control.FOCUS_NONE
	examples.add_item("Switchback builds…")
	for recipe in Course.RECIPES:
		examples.add_item("%s   /   %s" % [recipe[0],Plan.NAMES[recipe[1]]])
	examples.item_selected.connect(use_example)
	add_child(examples)
	for picker in [pace,examples]:
		for state in ["normal","hover","pressed"]:
			var style := StyleBoxFlat.new()
			style.bg_color = Color("102923f5") if state=="normal" else Color("20534b")
			style.set_corner_radius_all(8)
			style.content_margin_left = 12
			picker.add_theme_stylebox_override(state,style)
		picker.add_theme_color_override("font_color",Color("ffda91"))
	setup_more()
	for i in 6:
		var label := Label.new()
		captions.append(label)
		stack.add_child(label)
		var slider: HSlider = game.size_slider if i==0 else HSlider.new()
		slider.min_value = [45,60,40,60,-85,60][i]
		slider.max_value = [800,200,220,200,85,220][i]
		slider.value = 0 if i==4 else 100
		slider.scrollable = false
		slider.focus_mode = Control.FOCUS_NONE
		slider.value_changed.connect(game.resize_preview)
		stack.add_child(slider)
		knobs.append(slider)
	bend.min_value = 60
	bend.max_value = 150
	bend.value = 90
	bend.focus_mode = Control.FOCUS_NONE
	bend.scrollable = false
	bend.value_changed.connect(game.resize_preview)
	stack.add_child(bend)
	var row := HBoxContainer.new()
	for item in ["Free placement   [G]", "Position grid   0.25 m", "Position grid   0.5 m", "Position grid   1 m"]:
		spacing.add_item(item)
	spacing.focus_mode = Control.FOCUS_NONE
	spacing.custom_minimum_size.y = 32
	spacing.item_selected.connect(snap_changed)
	stack.add_child(spacing)
	for mesh in [lattice,ghost]:
		var node := MeshInstance3D.new()
		node.mesh = mesh
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.no_depth_test = true
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		mat.render_priority = -2 if mesh==lattice else -1
		mat.vertex_color_use_as_albedo = mesh==ghost
		mat.albedo_color = Color("fff0a2b5") if mesh==lattice else Color.WHITE
		node.material_override = mat
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		game.add_child(node)
	stack.add_child(row)
	for item in ["↶ Left","Right ↷","Reset shape"]:
		var b := Button.new()
		b.text = item
		b.custom_minimum_size.y = 36
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.focus_mode = Control.FOCUS_NONE
		row.add_child(b)
		b.pressed.connect(adjust.bind(item))
	game.merge_button.text = "Merge surfaces   [M]"
	game.merge_button.focus_mode = Control.FOCUS_NONE
	game.merge_button.toggled.connect(game.resize_preview)
	stack.add_child(game.merge_button)
	wood.text = "Wood"
	wood.focus_mode = Control.FOCUS_NONE
	wood.toggled.connect(game.resize_preview)
	stack.add_child(wood)
	place.text = "Place outline   [Enter]"
	place.modulate = Color("ffda91")
	place.focus_mode = Control.FOCUS_NONE
	place.custom_minimum_size.y = 42
	place.pressed.connect(game.place_design)
	var actions := HBoxContainer.new()
	stack.add_child(actions)
	place.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	actions.add_child(place)
	var cancel := Button.new()
	cancel.text = "Cancel   [Esc]"
	cancel.focus_mode = Control.FOCUS_NONE
	cancel.pressed.connect(game.clear_design)
	actions.add_child(cancel)
	add_child(info)
	card(info)
	info.position = Vector2(338,586)
	info.custom_minimum_size = Vector2(905,90)
	info.mouse_filter = Control.MOUSE_FILTER_IGNORE
	info.add_theme_font_size_override("font_size",16)
	joiner.setup(self)

func use_example(index: int):
	examples.select(0)
	if index<=0 or not game.pause_menu.god_mode: return
	var recipe: Array = Course.RECIPES[index-1]
	for i in 4: knobs[i].set_value_no_signal(recipe[i+2])
	knobs[4].set_value_no_signal(0)
	knobs[5].set_value_no_signal(recipe[6])
	bend.set_value_no_signal(90)
	pace.select(Plan.Pace.TRAIL)
	wood.set_pressed_no_signal(recipe[7])
	game.merge_button.set_pressed_no_signal(false)
	select_design(recipe[1])
	frame_design()

func setup_more():
	add_child(more)
	more.position = Vector2(330,16)
	card(more)
	var sections := VBoxContainer.new()
	sections.add_theme_constant_override("separation",4)
	more.add_child(sections)
	for group in Plan.GROUPS.size():
		var heading := Label.new()
		heading.text = Plan.GROUPS[group]
		heading.modulate = Color("ffda91")
		sections.add_child(heading)
		var grid := GridContainer.new()
		grid.columns = 2
		sections.add_child(grid)
		for j in 4:
			var i := Plan.BASIC_COUNT+4*group+j
			if i>=Plan.NAMES.size(): break
			var b := Button.new()
			b.text = Plan.NAMES[i]
			b.focus_mode = Control.FOCUS_NONE
			b.custom_minimum_size = Vector2(172,33)
			b.toggle_mode = true
			b.pressed.connect(select_design.bind(i))
			choices.append(b)
			grid.add_child(b)
	var back := Button.new()
	back.text = "Back    [Esc]"
	back.focus_mode = Control.FOCUS_NONE
	back.pressed.connect(more.hide)
	sections.add_child(back)
	more.hide()

func select_design(index: int):
	more.hide()
	game.preview(index,game.heading)

func toggle_more():
	if game.level()<2: return
	finish_turn()
	release_pointer()
	more.visible = not more.visible

func adjust(item: String):
	if item=="Reset shape":
		bend.set_value_no_signal(90)
		pace.select(Plan.Pace.FAST)
		for i in knobs.size(): knobs[i].set_value_no_signal(0 if i==4 else 100)
	else:
		var direction := 1 if item.begins_with("↶") else -1
		if step_size()>0:
			# Panel buttons still reach exact 15° alignments after free rotation.
			var steps: float = game.heading/(PI/12)
			game.heading = (floorf(steps*direction+0.00001)+1)*direction*(PI/12)
		else:
			game.heading += deg_to_rad(5*direction)
	game.preview(game.plan.kind,game.heading)

func dimensions() -> Vector3:
	return Vector3(knobs[1].value,knobs[2].value,knobs[3].value)/100.0

func refresh(plan: Plan):
	if joiner.active: return
	if not visible:
		show()
		camera.environment = game.eye.environment
		camera.make_current()
		frame_design(true)
		game.shovel.hide()
		game.worker.pose(game,0)
		game.worker.set_external(true)
		game.alerts.hide()
		game.hints.hide()
		game.hud.hide()
	examples.visible = game.pause_menu.god_mode
	browse.disabled = game.level()<2
	for i in choices.size():
		choices[i].disabled = i>=game.career.DESIGN_COUNT[game.level()]
		choices[i].tooltip_text = "Win Opening Day" if choices[i].disabled else ""
		choices[i].set_pressed_no_signal(i==plan.kind)
		choices[i].modulate = Color("ffda91") if i==plan.kind else Color.WHITE
	var labels := ["Scale","Width","Depth" if plan.kind==Plan.HOLE else "Height","Length","Crest position" if plan.kind!=Plan.HOLE else "Dip position","Lip steepness"]
	browse.text = "9    More…   /   "+Plan.NAMES[plan.kind] if plan.kind>=Plan.BASIC_COUNT else "9    More…"
	if browse.disabled: browse.text = "More   •   Win After School Jam"
	pace.position.x = 716 if game.pause_menu.god_mode else 338
	pace.visible = plan.kind in Plan.TRAIL_RUNS and not more.visible
	knobs[3].tooltip_text = "Going long? Add length to soften the takeoff and stretch the landing." if plan.kind in Plan.TRAIL_RUNS else ""
	knobs[5].visible = plan.kind not in [3,4,5,Plan.HOLE,Plan.TRAIL]
	bend.visible = plan.turn!=0
	captions[5].visible = knobs[5].visible or bend.visible
	for i in knobs.size():
		captions[i].text = "%s     %d%%" % [labels[i],knobs[i].value]
	if bend.visible:
		captions[3].text = "Radius    %.1f m" % plan.bend_radius
		captions[5].text = "Turn angle    %d°" % bend.value
	game.merge_button.text = "Join bank   [M]" if plan.extend_from>=0 else "Merge surfaces   [M]"
	game.merge_button.visible = (plan.overlaps or plan.extend_from>=0) and plan.kind!=Plan.HOLE
	wood.visible = game.level()>0 and plan.kind!=Plan.HOLE
	var timber_build := wood.visible and wood.button_pressed
	wood.text = "%s   •   %d / %d logs" % [game.decks.species,game.timber.logs,plan.log_cost()]
	if game.pause_menu.god_mode: wood.text = game.decks.species+"   •   Unlimited"
	place.text = "Build   [Enter]" if timber_build else "Outline   [Enter]"
	place.disabled = not plan.valid or game.blocked or plan.touches_wood or (timber_build and not game.pause_menu.god_mode and game.timber.logs<plan.log_cost())
	var volume: float = plan.remaining(game.heights)
	var loads := plan.fill_scoops(volume-game.spare_soil)
	if game.pause_menu.god_mode: loads = mini(1,loads)
	var soil := "%d full scoop%s" % [loads,"" if loads==1 else "s"]
	if loads==0: soil = "Ready to smooth" if volume>=0 else "%.2f m³ recovered" % -volume
	if timber_build:
		var shortfall: int = plan.log_cost()-game.timber.logs
		soil = "Wood    •    %d logs" % plan.log_cost() if shortfall<=0 else "Need %d more logs" % shortfall
	if timber_build and game.pause_menu.god_mode: soil = "Wood   •   Unlimited"
	info.text = "%s    /    %.2f m wide    •    %.2f m long    •    %.2f m %s    /    %s" % [Plan.NAMES[plan.kind],plan.size.x,plan.size.z,plan.size.y,"deep" if plan.kind==Plan.HOLE else "high",soil]
	if game.park.allowed and game.park.route.has("area"):
		var check := "Inside gold"
		var route: Dictionary = game.park.route
		if not route.area.encloses(game.career.Check.footprint(plan)):
			check = "Outside gold — resize in Trail area"
		elif game.career.Check.crowded(game.career.features,route.builds,plan.center.z):
			check = "Move 1.25 m apart downhill"
		info.text = "%s    /    %s    •    %.1f m long    /    %s" % [check,Plan.NAMES[plan.kind],plan.size.z,soil]
	if plan.extend_from>=0:
		info.text = ("Matching berm    /    Fill and pack to join the bank" if plan.merge else "Matching berm    /    M   Join bank") + "    •    "+soil
	if game.blocked: info.text = "Tree in the way. Move the outline or cut the tree with the axe."
	if game.grounds.obstruction: info.text = "Rock in the way. Move the outline or equip the pickaxe (4) to break it."
	if plan.touches_wood: info.text = "Timber in the way. Move the outline clear of the deck."
	if not plan.valid: info.text = "Outside the clearing. Move, rotate or shrink the outline."
	info.text += "\nWASD   Fly     Space / Ctrl   Up / down     Shift   Fast     Right drag   Look     Wheel   Fly closer / back"
	info.text += "\nLeft drag   Place     Hold Q / E   Free turn     Arrows   Nudge     G   Grid     F   Frame design     Home   Builder"
	info.modulate = Color.WHITE if not place.disabled else Color("ffb3a5")
	draw_surface(plan)
	draw_grid()

func frame_design(builder := false):
	var centre: Vector3 = game.anchor
	var distance := maxf(4.5,game.plan.size.length()*1.04)
	azimuth = game.eye.rotation.y+0.67
	tilt = 0.53
	if builder:
		centre = game.eye.position+Vector3.FORWARD.rotated(Vector3.UP,game.eye.rotation.y)*1.7
		distance = 6.4
	centre.y = game.elevation(centre)+0.7
	camera.rotation = Vector3(-tilt,azimuth,0)
	camera.position = centre+distance*(camera.basis.z-camera.basis.x*0.20-camera.basis.y*0.08)
	constrain_camera()

func constrain_camera():
	var limit: float = game.EXTENT+0.5
	var p := camera.position
	p.x = clampf(p.x,-limit,limit)
	p.z = clampf(p.z,-limit,limit)
	p.y = clampf(p.y,game.elevation(p)+0.5,110)
	camera.position = p

# Only a fresh press in the editor starts a turn. Holding E to open the
# designer must not start spinning the blueprint.
func start_turn(key: Key):
	turn_key = key
	turn_time = 0.0
	rotate_by(0.5)

func rotate_by(degrees: float):
	var delta := deg_to_rad(degrees)*(1 if turn_key==KEY_Q else -1)
	game.preview(game.plan.kind,wrapf(game.heading+delta,-PI,PI),true)

func turn_preview(plan: Plan):
	info.text = "%s    /    %.1f°    •    Release Q / E to check placement" % [Plan.NAMES[plan.kind],rad_to_deg(game.heading)]
	info.modulate = Color.WHITE
	draw_surface(plan)
	draw_grid()

func finish_turn():
	if turn_key==KEY_NONE: return
	turn_key = KEY_NONE
	game.preview(game.plan.kind,game.heading)

func fly(dt: float):
	if turn_key!=KEY_NONE:
		if Input.is_key_pressed(turn_key):
			turn_time += dt
			rotate_by(dt*lerpf(14,92,smoothstep(0.04,0.35,turn_time)))
		else:
			finish_turn()
	info.position.y = get_viewport().get_visible_rect().size.y-134
	var x := int(Input.is_key_pressed(KEY_D))-int(Input.is_key_pressed(KEY_A))
	var y := int(Input.is_key_pressed(KEY_SPACE))-int(Input.is_key_pressed(KEY_CTRL))
	var z := int(Input.is_key_pressed(KEY_S))-int(Input.is_key_pressed(KEY_W))
	var movement := Vector3(x,y,z).rotated(Vector3.UP,azimuth)
	if movement.length_squared()>0:
		camera.position += movement.normalized()*dt*(28 if Input.is_key_pressed(KEY_SHIFT) else 7)
		constrain_camera()

# March the view ray against the current terrain, including shaped features.
func ground_at(pixel: Vector2) -> Vector3:
	var ray := camera.project_ray_normal(pixel)
	var p := camera.position
	for i in 1000:
		var gap: float = p.y-game.elevation(p)
		if gap<0.02:
			return Vector3(p.x,0,p.z)
		p += ray*clampf(gap*0.25,0.04,0.6)
		if maxf(absf(p.x),absf(p.z))>game.EXTENT+1: break
	return Vector3.INF

func release_pointer():
	if dragging==MOUSE_BUTTON_RIGHT:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		get_viewport().warp_mouse(return_pointer)
	dragging = 0

func pointer(event):
	if more.visible: return
	if event is InputEventMouseButton:
		if not event.pressed:
			if event.button_index==dragging: release_pointer()
			return
		if joiner.active:
			if joiner.panel.get_global_rect().has_point(event.position): return
			if event.button_index==MOUSE_BUTTON_LEFT:
				joiner.choose(ground_at(event.position))
				return
		elif joiner.open.get_global_rect().has_point(event.position): return
		if pace.visible and pace.get_global_rect().has_point(event.position): return
		if examples.visible and examples.get_global_rect().has_point(event.position): return
		if dragging!=0 or (panel.visible and panel.get_global_rect().has_point(event.position)): return
		match event.button_index:
			MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN:
				var step := clampf(camera.position.distance_to(game.anchor)*0.12,0.4,6)
				camera.position += camera.basis.z*step*(-1 if event.button_index==MOUSE_BUTTON_WHEEL_UP else 1)
				constrain_camera()
			MOUSE_BUTTON_RIGHT:
				dragging = MOUSE_BUTTON_RIGHT
				return_pointer = event.position
				Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
			MOUSE_BUTTON_LEFT:
				start = ground_at(event.position)
				if not start.is_finite(): return
				dragging = MOUSE_BUTTON_LEFT
				raw_anchor = game.anchor if game.plan.contains(start) else start
				move_outline(start)
	elif event is InputEventMouseMotion:
		if dragging==MOUSE_BUTTON_RIGHT:
			azimuth -= event.relative.x*0.004
			tilt = clampf(tilt+event.relative.y*0.004,-1.25,1.54)
			camera.rotation = Vector3(-tilt,azimuth,0)
		elif dragging==MOUSE_BUTTON_LEFT:
			move_outline(ground_at(event.position))

func move_outline(point: Vector3):
	if not point.is_finite(): return
	var proposed := raw_anchor+point-start
	proposed.x = clampf(proposed.x,-game.EXTENT,game.EXTENT)
	proposed.z = clampf(proposed.z,-game.EXTENT,game.EXTENT)
	var old: Vector3 = game.anchor
	game.anchor = proposed
	snap_anchor()
	if old!=game.anchor: game.preview(game.plan.kind,game.heading,turn_key!=KEY_NONE)

func close():
	if joiner.active: joiner.close()
	turn_key = KEY_NONE
	more.hide()
	if not visible: return
	lattice.clear_surfaces()
	ghost.clear_surfaces()
	release_pointer()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	game.eye.make_current()
	game.shovel.show()
	game.worker.set_external(false)
	game.hud.show()
	hide()
	game.view.refresh()

func step_size() -> float:
	return STEPS[spacing.selected]

func snap_changed(index: int):
	spacing.select(index)
	game.preview(game.plan.kind,game.heading)

func snap_anchor():
	if step_size()==0: return
	game.anchor.x = snappedf(game.anchor.x,step_size())
	game.anchor.z = snappedf(game.anchor.z,step_size())

func draw_grid():
	lattice.clear_surfaces()
	var step := step_size()
	if step==0: return
	# Short alignment ticks show the snap spacing without covering the map.
	lattice.surface_begin(Mesh.PRIMITIVE_LINES)
	for axis in [Vector3.RIGHT,Vector3.BACK]:
		var along: Vector3 = axis.cross(Vector3.UP)
		for j in range(-4,5):
			for side in [-1,1]:
				var p: Vector3 = game.anchor+axis*j*step+along*side*step*(0.42 if j==0 else 0.1)
				p.y = game.elevation(p)+0.04
				lattice.surface_add_vertex(p)
	lattice.surface_end()

func draw_surface(plan: Plan):
	ghost.clear_surfaces()
	ghost.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	var last := PackedVector3Array()
	var segments := 80 if plan.kind>=Plan.BASIC_COUNT else 30
	if turn_key!=KEY_NONE: segments = mini(segments,36)
	for row in range(segments+1):
		var strip := PackedVector3Array()
		for col in 17:
			strip.append(plan.wire_point(game,col/8.0-1,float(row)/segments))
			if row==0 or col==0: continue
			for v in [last[col-1],last[col],strip[col],strip[col],strip[col-1],last[col-1]]:
				var h: float = (v.y-game.elevation(v,game.original))/plan.size.y
				var tint := Color("084e5ea0").lerp(Color("48e5e5c8"),clampf(h,0,1))
				if wood.visible and wood.button_pressed: tint = Color(game.decks.plank,0.77)
				if plan.kind==Plan.HOLE: tint = Color("64d9dbc8").lerp(Color("0d344dc0"),clampf(-h,0,1))
				ghost.surface_set_color(tint if plan.valid and not game.blocked and not plan.touches_wood else Color("dc5941a0"))
				ghost.surface_add_vertex(v)
		last = strip
	ghost.surface_end()
