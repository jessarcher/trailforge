extends CanvasLayer

const Plan = preload("res://jump_plan.gd")
var camera := Camera3D.new()
var panel := PanelContainer.new()
var info := Label.new()
var place := Button.new()
var knobs: Array[HSlider] = []
var captions: Array[Label] = []
var choices: Array[Button] = []
var focus := Vector3.ZERO
var azimuth := 0.0
var tilt := 0.82
var zoom := 1.0
var dragging := 0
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
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	add_child(panel)
	panel.position = Vector2(16,16)
	panel.custom_minimum_size.x = 296
	card(panel)
	var stack := VBoxContainer.new()
	panel.add_child(stack)
	stack.add_theme_constant_override("separation",7)
	var title := Label.new()
	title.text = "TRAIL DESIGN    /    DRONE"
	title.modulate = Color("ffda91")
	title.add_theme_font_size_override("font_size",19)
	stack.add_child(title)
	var grid := GridContainer.new()
	grid.columns = 2
	stack.add_child(grid)
	for i in Plan.NAMES.size():
		var b := Button.new()
		b.text = "%d   %s" % [i+1,Plan.NAMES[i]]
		b.custom_minimum_size = Vector2(130,34)
		b.focus_mode = Control.FOCUS_NONE
		b.toggle_mode = true
		grid.add_child(b)
		choices.append(b)
		b.pressed.connect(func(): game.preview(i,game.heading))
	for i in 5:
		var label := Label.new()
		captions.append(label)
		stack.add_child(label)
		var slider: HSlider = game.size_slider if i==0 else HSlider.new()
		slider.min_value = [45,60,40,60,-85][i]
		slider.max_value = [800,200,220,200,85][i]
		slider.value = 0 if i==4 else 100
		slider.scrollable = false
		slider.focus_mode = Control.FOCUS_NONE
		slider.value_changed.connect(game.resize_preview)
		stack.add_child(slider)
		knobs.append(slider)
	var row := HBoxContainer.new()
	for item in ["Free placement   [G]", "Grid   0.25 m   /   15°", "Grid   0.5 m   /   15°", "Grid   1 m   /   15°"]:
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
		mat.albedo_color = Color("14342680") if mesh==lattice else Color("043e51a6")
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
	place.text = "Place outline   [Enter]"
	place.modulate = Color("ffda91")
	place.focus_mode = Control.FOCUS_NONE
	place.custom_minimum_size.y = 42
	place.pressed.connect(game.place_design)
	stack.add_child(place)
	var cancel := Button.new()
	cancel.text = "Cancel   [Esc]"
	cancel.focus_mode = Control.FOCUS_NONE
	cancel.pressed.connect(game.clear_design)
	stack.add_child(cancel)
	add_child(info)
	card(info)
	info.position = Vector2(338,606)
	info.custom_minimum_size = Vector2(905,90)
	info.mouse_filter = Control.MOUSE_FILTER_IGNORE
	info.add_theme_font_size_override("font_size",17)

func adjust(item: String):
	if item=="Reset shape":
		for i in knobs.size(): knobs[i].set_value_no_signal(0 if i==4 else 100)
		zoom = 1
	else:
		game.heading += deg_to_rad((15 if step_size()>0 else 5)*(1 if item.begins_with("↶") else -1))
	game.preview(game.plan.kind,game.heading)

func dimensions() -> Vector3:
	return Vector3(knobs[1].value,knobs[2].value,knobs[3].value)/100.0

func refresh(plan: Plan):
	if not visible:
		show()
		focus = game.anchor
		azimuth = game.eye.rotation.y+0.52
		tilt = 0.82
		zoom = 1
		camera.environment = game.eye.environment
		camera.make_current()
		game.shovel.hide()
		game.worker.hide()
		game.alerts.hide()
		game.hints.hide()
		game.hud.hide()
	for i in choices.size():
		choices[i].set_pressed_no_signal(i==plan.kind)
		choices[i].modulate = Color("ffda91") if i==plan.kind else Color.WHITE
	var labels := ["Scale","Width","Depth" if plan.kind==Plan.HOLE else "Height","Length","Crest position" if plan.kind!=Plan.HOLE else "Dip position"]
	for i in knobs.size():
		captions[i].text = "%s     %d%%" % [labels[i],knobs[i].value]
	game.merge_button.visible = plan.overlaps and plan.kind!=Plan.HOLE
	place.disabled = not plan.valid
	var volume: float = plan.remaining(game.heights)
	var soil := "%.2f m³ to add" % maxf(0,volume-game.spare_soil) if volume>=0 else "%.2f m³ recovered" % -volume
	info.text = "%s    /    %.2f m wide    •    %.2f m long    •    %.2f m %s    /    %s" % [Plan.NAMES[plan.kind],plan.size.x,plan.size.z,plan.size.y,"deep" if plan.kind==Plan.HOLE else "high",soil]
	if not plan.valid: info.text = "Outside the clearing. Move, rotate or shrink the outline."
	info.text += "\nLeft drag  Move     Right drag  Orbit     Wheel  Zoom     F  Centre     Arrows  Nudge     A / D  Rotate"
	info.modulate = Color.WHITE if plan.valid else Color("ffb3a5")
	draw_surface(plan)
	update_camera()

func update_camera():
	var span: float = maxf(game.plan.size.x,game.plan.size.z)
	camera.size = clampf((span*1.32+3.5)*zoom,3,78)
	draw_grid()
	camera.rotation = Vector3(-tilt,azimuth,0)
	var centre := Vector3(focus.x,game.elevation(focus),focus.z)
	centre.y += game.plan.size.y*(-0.35 if game.plan.kind==Plan.HOLE else 0.35)
	camera.position = centre+camera.basis.z*60-camera.basis.x*camera.size*0.22-camera.basis.y*camera.size*0.07

func pointer(event):
	if event is InputEventMouseButton:
		if not event.pressed:
			if event.button_index==dragging: dragging = 0
			return
		if panel.get_global_rect().has_point(event.position): return
		match event.button_index:
			MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN:
				zoom = clampf(zoom*(0.88 if event.button_index==MOUSE_BUTTON_WHEEL_UP else 1.0/0.88),0.25,6)
				update_camera()
			MOUSE_BUTTON_LEFT,MOUSE_BUTTON_RIGHT:
				dragging = event.button_index
				raw_anchor = game.anchor
				start = camera.project_position(event.position,60)
	elif event is InputEventMouseMotion:
		if dragging==MOUSE_BUTTON_RIGHT:
			azimuth -= event.relative.x*0.008
			tilt = clampf(tilt+event.relative.y*0.006,0.32,1.54)
			update_camera()
		elif dragging==MOUSE_BUTTON_LEFT:
			var here := camera.project_position(event.position,60)
			var delta := here-start
			start = here
			delta -= camera.basis.z*delta.y/camera.basis.z.y
			raw_anchor += delta
			game.anchor = raw_anchor
			game.anchor.x = clampf(game.anchor.x,-game.EXTENT,game.EXTENT)
			game.anchor.z = clampf(game.anchor.z,-game.EXTENT,game.EXTENT)
			game.preview(game.plan.kind,game.heading)

func close():
	if not visible: return
	lattice.clear_surfaces()
	ghost.clear_surfaces()
	dragging = 0
	game.eye.make_current()
	game.shovel.show()
	game.worker.show()
	game.hud.show()
	hide()

func step_size() -> float:
	return STEPS[spacing.selected]

func snap_changed(index: int):
	spacing.select(index)
	game.preview(game.plan.kind,game.heading)

func snap_anchor():
	if step_size()==0: return
	game.anchor.x = snappedf(game.anchor.x,step_size())
	game.anchor.z = snappedf(game.anchor.z,step_size())
	game.heading = snappedf(game.heading,PI/12)

func draw_grid():
	lattice.clear_surfaces()
	var step := step_size()
	if step==0: return
	var span := mini(ceili(camera.size*1.15/step),ceili(game.EXTENT*2/step))
	var centre := Vector3(snappedf(focus.x,step),0,snappedf(focus.z,step))
	lattice.surface_begin(Mesh.PRIMITIVE_LINES)
	for axis in [Vector3.RIGHT,Vector3.BACK]:
		var along: Vector3 = axis.cross(Vector3.UP)
		for i in range(-span,span+1):
			var a: Vector3 = centre+axis*i*step
			if absf(a.dot(axis))>game.EXTENT: continue
			for side in [-1,1]:
				var end: Vector3 = a+along*clampf(side*span*step,-game.EXTENT-a.dot(along),game.EXTENT-a.dot(along))
				end.y = end.z*0.072
				lattice.surface_add_vertex(end)
	lattice.surface_end()

func draw_surface(plan: Plan):
	ghost.clear_surfaces()
	ghost.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	var last := PackedVector3Array()
	for row in 31:
		var strip := PackedVector3Array()
		for col in 17:
			strip.append(plan.wire_point(game,col/8.0-1,row/30.0))
			if row==0 or col==0: continue
			for v in [last[col-1],last[col],strip[col],strip[col],strip[col-1],last[col-1]]:
				ghost.surface_add_vertex(v)
		last = strip
	ghost.surface_end()
