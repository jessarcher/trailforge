extends Node3D

const HALF = 256
const N = 2*HALF+1
const STEP = 0.125
const EXTENT = HALF*STEP
var bike := preload("res://ride.gd").new()
var worker := preload("res://trail_worker.gd").new()
var woodland := preload("res://woodland.gd").new()
var lawn := FastNoiseLite.new()
var heights := PackedFloat32Array()
var original := PackedFloat32Array()
var faces := PackedInt32Array()
const TILE_BITS = 6
const TILE = 1 << TILE_BITS
const TILES = 2*HALF/TILE
var chunks: Array[MeshInstance3D] = []
var eye := Camera3D.new()
var shovel := Node3D.new()
var marker := ImmediateMesh.new()
var hud := Label.new()
var fps := Label.new()
var hints := Label.new()
var alerts := Label.new()
var tools := preload("res://field_tools.gd").new()
var packed := PackedByteArray()
var buffered := 0
var buffer_time := 0.0
var swing_mode := 0
var radius := 1.0
var pause_menu := preload("res://pause_menu.gd").new()
var feet := 0.0
var vertical_speed := 0.0
var grounded := true
var view_height := 1.65
var bob_phase := 0.0
var bob_amplitude := 0.0
var drone := preload("res://drone.gd").new()
var merge_button := CheckButton.new()
var size_slider := HSlider.new()
var controls := pause_menu.controls
var sound := preload("res://soil_audio.gd").new()
const SCOOP_LIMIT = 3
var scoops: Array[float] = []
var pile := MeshInstance3D.new()
var cooldown := 0.0
var history := []
var spare_soil := 0.0
# Each loose cell keeps its deposit origins so a wide starting scoop can
# be collected without flattening adjacent jumps or unrelated piles.
var loose := {}
const JumpPlan = preload("res://jump_plan.gd")
var plan: JumpPlan
var wire := ImmediateMesh.new()
var ink_guide := StandardMaterial3D.new()
var guide := Label.new()
var choosing := false
var heading := 0.0
var anchor := Vector3.ZERO
var passes := 0
var hold := 0.0
var wait_release := false
var notice := ""
var notice_time := 0.0

func _ready():
	seed(91)
	lawn.frequency = 0.23
	for z in N:
		for x in N:
			heights.append((z-HALF)*STEP*0.072 + 0.18*sin(x*0.055)*cos(z*0.045))
	for z in TILE:
		for x in TILE:
			var i := z*(TILE+1)+x
			faces.append_array([i,i+1,i+TILE+1,i+1,i+TILE+2,i+TILE+1])
	packed.resize(N*N)
	original = heights.duplicate()
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var grain := NoiseTexture2D.new()
	var noise := FastNoiseLite.new()
	noise.frequency = 0.041
	noise.fractal_octaves = 5
	grain.noise = noise
	grain.seamless = true
	var ramp := Gradient.new()
	ramp.colors = PackedColorArray([Color("aaaa96"),Color.WHITE])
	grain.color_ramp = ramp
	mat.albedo_texture = grain
	mat.uv1_triplanar = true
	mat.uv1_scale = Vector3.ONE*0.21
	for i in TILES*TILES:
		var ground := MeshInstance3D.new()
		ground.material_override = mat
		add_child(ground)
		chunks.append(ground)
	rebuild()
	add_child(eye)
	eye.position = Vector3(0,2,9)
	eye.rotation.x = -0.36
	var sun := DirectionalLight3D.new()
	add_child(sun)
	add_child(woodland)
	woodland.build(self,sun)
	add_child(worker)
	eye.add_child(shovel)
	shovel.position = Vector3(0.44,-0.43,-0.63)
	shovel.rotation = Vector3(1.68,0.03,0.32)
	cylinder(shovel,Vector3.ZERO,0.027,0.027,0.85,"cc8949")
	add_child(tools)
	tools.blade(shovel)
	cylinder(shovel,Vector3(0,-0.36,-0.006),0.042,0.032,0.16,"394a4e")
	cylinder(shovel,Vector3(0,-0.28,0),0.034,0.034,0.026,"f7b04c")
	cylinder(shovel,Vector3(0,0.23,0),0.032,0.032,0.3,"2a3531")
	# The blade's local -Z face points up towards the player.
	var mound := SphereMesh.new()
	mound.radial_segments = 9
	mound.rings = 5
	pile.mesh = mound
	var soil := StandardMaterial3D.new()
	soil.albedo_color = Color("904f28")
	pile.material_override = soil
	pile.position = Vector3(0,-0.54,-0.019)
	shovel.add_child(pile)
	for part in shovel.get_children():
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	update_pile()
	var ring := MeshInstance3D.new()
	ring.mesh = marker
	var ink := StandardMaterial3D.new()
	ink.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ink.albedo_color = Color("ffe89a")
	ring.material_override = ink
	add_child(ring)
	for label in [hud,hints,alerts,fps]:
		add_child(label)
		var panel := StyleBoxFlat.new()
		panel.bg_color = Color("0e251ee6")
		panel.set_corner_radius_all(8)
		panel.set_content_margin_all(12)
		label.add_theme_stylebox_override("normal",panel)
		label.add_theme_font_size_override("font_size",16)
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.position = Vector2(20,20)
	hud.modulate = Color("ffe1ad")
	hints.position = Vector2(20,650)
	alerts.position = Vector2(20,76)
	alerts.hide()
	add_child(sound)
	setup_guide()
	add_child(pause_menu)
	add_child(bike)
	eye.make_current()
	pause_menu.setup(eye,shovel)
	pause_menu.ride_requested.connect(start_ride)
	pause_menu.dismount_requested.connect(stop_ride)
	pause_menu.reset_requested.connect(reset_map)
	fps.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	fps.offset_left = -140
	fps.offset_right = -20
	fps.offset_top = 20
	fps.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pause_menu.show_fps.toggled.connect(show_frame_rate)
	show_frame_rate(pause_menu.show_fps.button_pressed)
	pause_menu.god_mode_changed.connect(update_pile.unbind(1))
	feet = elevation(eye.position)
	eye.position.y = feet+view_height
	worker.pose(self,0)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func cylinder(parent, pos, bottom, top, height, color):
	var obj := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.radial_segments = 7
	mesh.bottom_radius = bottom
	mesh.top_radius = top
	mesh.height = height
	obj.mesh = mesh
	obj.position = pos
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(color)
	obj.material_override = mat
	parent.add_child(obj)
	return obj

var vertices := PackedVector3Array()
var normals := PackedVector3Array()
var colors := PackedColorArray()

# Each tile owns its boundary vertices. Rebuild both copies at seams and
# include the one-cell neighbourhood used by surface normals.
func rebuild(changes = null):
	var dirty := {}
	if changes==null:
		vertices.resize(N*N)
		normals.resize(N*N)
		colors.resize(N*N)
		for i in N*N:
			update_vertex(i)
		for i in chunks.size():
			dirty[i] = true
	else:
		var touched := {}
		for i in changes:
			for offset in [0,-1,1,-N,N]:
				touched[i+offset] = true
		for i in touched:
			update_vertex(i)
			var x := int(i)%N
			var z := floori(float(i)/N)
			for tz in range(maxi(0,(z-1)>>TILE_BITS),mini(TILES-1,z>>TILE_BITS)+1):
				for tx in range(maxi(0,(x-1)>>TILE_BITS),mini(TILES-1,x>>TILE_BITS)+1):
					dirty[tz*TILES+tx] = true
	for id in dirty:
		refresh_tile(id)

func refresh_tile(id: int):
	var positions := PackedVector3Array()
	var lighting := PackedVector3Array()
	var paint := PackedColorArray()
	var start := (id%TILES)*TILE+floori(float(id)/TILES)*TILE*N
	for row in TILE+1:
		var i := start+row*N
		positions.append_array(vertices.slice(i,i+TILE+1))
		lighting.append_array(normals.slice(i,i+TILE+1))
		paint.append_array(colors.slice(i,i+TILE+1))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = positions
	arrays[Mesh.ARRAY_NORMAL] = lighting
	arrays[Mesh.ARRAY_COLOR] = paint
	arrays[Mesh.ARRAY_INDEX] = faces
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	chunks[id].mesh = mesh

func update_vertex(i: int):
	var x := i%N
	@warning_ignore("integer_division")
	var z := i/N
	vertices[i] = Vector3((x-HALF)*STEP,heights[i],(z-HALF)*STEP)
	var dx := heights[maxi(i-1,z*N)]-heights[mini(i+1,z*N+N-1)]
	var dz := heights[maxi(i-N,0)]-heights[mini(i+N,N*N-1)]
	normals[i] = Vector3(dx,2*STEP,dz).normalized()
	var exposed := packed[i]!=0 or absf(heights[i]-original[i])>0.005
	var v := vertices[i]
	var field := lawn.get_noise_2d(v.x,v.z)*0.58+0.5
	var tint := Color("536f37").lerp(Color("b6b654"),field)
	if exposed:
		tint = Color("8c5336").lerp(Color("cb8755"),field)
	colors[i] = tint

func elevation(p: Vector3, field: PackedFloat32Array = heights) -> float:
	var x := clampf(p.x/STEP+HALF,0,N-1.001)
	var z := clampf(p.z/STEP+HALF,0,N-1.001)
	var i := int(z)*N+int(x)
	var a := x-int(x)
	var b := z-int(z)
	if a+b<=1:
		return field[i]*(1-a-b)+field[i+1]*a+field[i+N]*b
	return field[i+N+1]*(a+b-1)+field[i+1]*(1-b)+field[i+N]*(1-a)

func update_pile():
	pile.visible = pause_menu.god_mode or not scoops.is_empty()
	if pile.visible:
		var fill := 1.0 if pause_menu.god_mode else float(scoops.size())/SCOOP_LIMIT
		pile.scale = Vector3(0.12+0.10*fill,0.14+0.10*fill,0.05+0.14*fill)

func stroke(p: Vector3, mode: int) -> bool:
	if not pause_menu.god_mode and ((mode==-1 and scoops.size()>=SCOOP_LIMIT) or (mode==1 and scoops.is_empty())):
		return false
	var guided: bool = mode==1 and plan!=null and plan.contains(p)
	if guided and plan.remaining(heights)<=spare_soil+0.00001:
		return false
	# A full scoop needs enough space to avoid creating a needle of dirt.
	var brush := radius
	if mode==1 and not guided and not pause_menu.god_mode:
		brush = maxf(radius,sqrt(3*scoops.back()/(PI*0.28)))
	var points := {}
	var total := 0.0
	for z in range(maxi(1,HALF+floori((p.z-brush)/STEP)),mini(N-1,HALF+ceili((p.z+brush)/STEP)+1)):
		for x in range(maxi(1,HALF+floori((p.x-brush)/STEP)),mini(N-1,HALF+ceili((p.x+brush)/STEP)+1)):
			var d := Vector2((x-HALF)*STEP-p.x,(z-HALF)*STEP-p.z).length()/brush
			if d<1:
				var weight := (1-d*d)**2
				points[z*N+x] = weight
				total += weight
	if total==0:
		return false
	var volume := minf(0.14,total*STEP*STEP*0.22)
	remember()
	var before: PackedFloat32Array = history.back()[0]
	# The unlimited shovel leaves the normal inventory intact, including on undo.
	if mode==-1 and not pause_menu.god_mode:
		scoops.append(volume)
	elif mode==1:
		if not pause_menu.god_mode:
			volume = scoops.pop_back()
		elif guided:
			volume = plan.remaining(heights)-spare_soil
		if guided:
			# Spread the load across the footprint so a tall pile cannot
			# block the player's view before the jump can be packed.
			points.clear()
			total = 0
			for j in plan.cells.size():
				var cell := plan.cells[j]
				var weight := maxf(0.0005,plan.target[j]-heights[cell])
				points[cell] = weight
				total += weight
	if plan:
		for i in plan.cells:
			if points.has(i):
				passes = 0
				break
	for i in points:
		if mode!=0:
			heights[i] += mode*volume*points[i]/(total*STEP*STEP)
		if mode==1 and not guided:
			# Copy on write so undo snapshots still reference the old layers.
			var layers: Dictionary = loose.get(i,{}).duplicate()
			var origin := Vector3(p.x,0,p.z)
			layers[origin] = layers.get(origin,0.0)+heights[i]-before[i]
			loose[i] = layers
		else:
			loose.erase(i)
	if mode==0:
		# Multiple conservative passes even out sharp shovel marks.
		for pass_index in 4:
			var snapshot := heights.duplicate()
			for i in points:
				for offset in [-1,1,-N,N]:
					heights[i] += (snapshot[i+offset]-snapshot[i])*minf(points[i],points.get(i+offset,0.0))*0.22
	update_pile()
	rebuild(points)
	swing_mode = mode
	if mode!=0:
		sound.play_stroke(mode)
		tools.scatter(Vector3(p.x,elevation(p),p.z),mode)
	return true

func _input(event):
	if choosing:
		if event is InputEventKey:
			menu_input(event)
		else:
			drone.pointer(event)
		return
	if not bike.visible and controls.pressed(event,"Cancel plan") and plan:
		clear_design()
		wait_release = true
		return
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		hold = 0
		wait_release = true
		buffered = 0
		pause_menu.open()
		return
	if bike.visible:
		if bike.crashed: return
		if controls.pressed(event,"Design") and bike.on_ground:
			stop_ride()
			return
		if event is InputEventMouseMotion:
			bike.weight_target = clampf(bike.weight_target+event.relative.y*0.008,-1,1)
		if controls.pressed(event,"Jump"): bike.hop()
		return
	if controls.pressed(event,"Drone") and not plan:
		var centre := eye.position-Vector3.BACK.rotated(Vector3.UP,eye.rotation.y)*3
		centre.x = clampf(centre.x,-EXTENT+1,EXTENT-1)
		centre.z = clampf(centre.z,-EXTENT+1,EXTENT-1)
		begin_design(centre)
		return
	if controls.pressed(event,"Dig") or controls.pressed(event,"Deposit"):
		buffered = -1 if controls.pressed(event,"Dig") else 1
		buffer_time = 0.24
	controls.handle_toggle(event)
	if controls.pressed(event,"Jump") and grounded:
		vertical_speed = 6.2
		grounded = false
	if event is InputEventMouseMotion and Input.mouse_mode==Input.MOUSE_MODE_CAPTURED:
		eye.rotation.y -= event.relative.x*0.0025
		eye.rotation.x = clampf(eye.rotation.x-event.relative.y*0.0025,-1.52,1.4)
	if controls.pressed(event,"Larger brush"):
		radius = minf(2,radius+0.125)
	elif controls.pressed(event,"Smaller brush"):
		radius = maxf(0.25,radius-0.125)
	elif event is InputEventMouseButton and event.pressed and Input.mouse_mode!=Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		cooldown = 0.25
	if controls.pressed(event,"Undo") and history:
		var last = history.pop_back()
		heights = last[0]
		scoops = last[1]
		clear_design()
		plan = last[2]
		passes = last[3]
		spare_soil = last[4]
		loose = last[5]
		packed = last[6]
		if plan:
			plan.draw(self,wire)
			show_guide()
		update_pile()
		rebuild()

func show_frame_rate(enabled: bool):
	fps.visible = enabled
	if enabled:
		fps.text = "%d FPS" % Engine.get_frames_per_second()

func _process(dt):
	if fps.visible:
		fps.text = "%d FPS" % Engine.get_frames_per_second()
	if bike.visible:
		var pedal := int(controls.held("Forward"))-int(controls.held("Back"))
		var steer := int(controls.held("Left"))-int(controls.held("Right"))
		bike.advance(self,minf(dt,0.1),pedal,steer,controls.held("Alt crouch"),controls.held("Sprint"),
			controls.held("Crouch"),controls.held("Dig"),controls.held("Deposit"))
		var state := "RIDE"
		if not bike.on_ground: state = "AIR"
		elif bike.balance: state = "WHEELIE" if pedal>0 else "MANUAL"
		elif bike.crouch>0.5: state = "PUMP"
		hud.text = "TRAILFORGE    /    %s     •     %d km/h     •     Fork %d mm    Rear %d mm" % [state,roundi(absf(bike.speed)*3.6),roundi(1000*bike.compression.x),roundi(1000*bike.compression.y)]
		hints.text = "%s Pedal   %s Reverse   %s / %s Steer   %s Brake   %s Hop   %s Lift   %s Pump   %s Dismount" % [controls.label("Forward"),controls.label("Back"),controls.label("Left"),controls.label("Right"),controls.label("Alt crouch"),controls.label("Jump"),controls.label("Sprint"),controls.label("Crouch"),controls.label("Design")]
		hints.text += "\nMouse ↑ / ↓   Shift weight      %s   Front brake      %s   Rear brake" % [controls.label("Dig"),controls.label("Deposit")]
		if bike.crashed:
			hints.text = bike.reason+"!   Getting back on your feet…"
			if bike.fall_time>=1.35: stop_ride()
		return
	if not controls.held("Design"):
		wait_release = false
		hold = 0
	if choosing:
		return
	notice_time = maxf(0,notice_time-dt)
	show_guide()
	if Input.mouse_mode!=Input.MOUSE_MODE_CAPTURED:
		hud.text = "Click to resume"
		return
	move_player(dt,controls.active("Crouch"))
	worker.pose(self,dt)
	cooldown = maxf(0,cooldown-dt)
	buffer_time = maxf(0,buffer_time-dt)
	if buffer_time==0: buffered = 0
	var swing := sin(PI*cooldown/0.25)
	shovel.rotation.x = 1.68-swing*(0.5 if swing_mode<0 else 0.32)
	shovel.rotation.z = 0.32+swing*(0.95 if swing_mode>0 else -0.13)
	marker.clear_surfaces()
	var stance := "CROUCH" if controls.active("Crouch") else ("SPRINT" if controls.active("Sprint") else "WALK")
	var load_text := "%d/%d scoops" % [scoops.size(),SCOOP_LIMIT]
	if pause_menu.god_mode:
		load_text = "∞   GOD MODE"
	hud.text = "TRAILFORGE    /    %s     •     %s     •     %.2f m" % [stance,load_text,radius]
	hints.text = "%s   Dig      %s   Place      Hold %s   Design      %s   Drone      %s   Smooth      %s   Undo      Esc   Menu" % [controls.label("Dig"),controls.label("Deposit"),controls.label("Design"),controls.label("Drone"),controls.label("Smooth"),controls.label("Undo")]
	hints.visible = not guide.visible
	alerts.visible = notice_time>0 or (not pause_menu.god_mode and scoops.size()==SCOOP_LIMIT)
	alerts.text = notice if notice_time>0 else "Shovel full    •    %s to place" % controls.label("Deposit")
	var hit := false
	for step in range(1,121):
		var p := eye.position-eye.basis.z*step*0.05
		if maxf(absf(p.x),absf(p.z))>EXTENT-STEP*2:
			break
		if p.y>elevation(p):
			continue
		marker.surface_begin(Mesh.PRIMITIVE_LINE_STRIP)
		for j in 65:
			var v := p+Vector3(cos(j*TAU/64),0,sin(j*TAU/64))*radius
			v.y = elevation(v)+0.035
			marker.surface_add_vertex(v)
		marker.surface_end()
		hit = true
		if controls.held("Design"):
			design_action(p,dt)
		elif cooldown<=0:
			var mode := int(controls.held("Deposit"))-int(controls.held("Dig"))
			if buffered!=0:
				mode = buffered
				buffered = 0
			if (mode or controls.held("Smooth")) and stroke(p,mode):
				cooldown = 0.25
		break
	if not hit:
		hold = 0

func setup_guide():
	var outline := MeshInstance3D.new()
	outline.mesh = wire
	ink_guide.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ink_guide.no_depth_test = true
	ink_guide.render_priority = 1
	ink_guide.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	outline.material_override = ink_guide
	add_child(outline)
	add_child(guide)
	guide.position = Vector2(190,540)
	guide.size = Vector2(900,160)
	guide.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	guide.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	guide.add_theme_font_size_override("font_size",20)
	var card := StyleBoxFlat.new()
	card.bg_color = Color("102523ed")
	card.set_corner_radius_all(12)
	guide.add_theme_stylebox_override("normal",card)
	guide.hide()
	add_child(drone)
	drone.setup(self)

func resize_preview(_value):
	if choosing and plan:
		preview(plan.kind,heading)

func preview(choice: int, angle: float):
	heading = angle
	drone.snap_anchor()
	plan = JumpPlan.new(self,anchor,heading,choice,size_slider.value/100.0,merge_button.button_pressed,drone.dimensions(),drone.knobs[4].value/100.0)
	if not plan.overlaps or choice==JumpPlan.HOLE: merge_button.set_pressed_no_signal(false)
	plan.draw(self,wire)
	ink_guide.albedo_color = Color("72edff" if plan.valid else "ff745e")
	show_guide()

func show_guide():
	guide.visible = plan!=null and not choosing
	if choosing:
		drone.refresh(plan)
	elif plan:
		var missing := plan.remaining(heights)-spare_soil
		var ready := missing<=0.00001
		var percent := 100 if ready else clampi(floori(100*(1-missing/maxf(0.00001,plan.required))),0,99)
		ink_guide.albedo_color = Color("8df5ac" if ready else "ffce72")
		guide.text = "%s      Dirt  %d%%      Smoothed  %d%%\n" % [str(roundi(plan.scale_factor*100))+"%"+" "+JumpPlan.NAMES[plan.kind],percent,floori(100.0*passes/JumpPlan.PASSES)]
		if plan.kind==JumpPlan.HOLE and ready:
			guide.text = "Bomb hole    •    Excavated  %d%%\n" % floori(100.0*passes/JumpPlan.PASSES)
		guide.text += "Aim inside the outline and hold %s to smooth" % controls.label("Design") if ready else "Add %.2f m³ inside the outline with %s" % [ceilf(missing*100)/100,controls.label("Deposit")]
		if not ready and not pause_menu.god_mode:
			guide.text += "   •   ~%d full scoops" % ceili(missing/0.14)
		guide.text += "\n%s  Cancel design     •     %.2f m³ spare soil" % [controls.label("Cancel plan"),spare_soil]
	else:
		guide.visible = false


func clear_design():
	if choosing: Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	drone.close()
	merge_button.hide()
	merge_button.set_pressed_no_signal(false)
	plan = null
	choosing = false
	passes = 0
	hold = 0
	notice_time = 0
	wire.clear_surfaces()
	guide.hide()

func place_design():
	if not choosing or not plan.valid: return
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	drone.close()
	merge_button.hide()
	choosing = false
	hold = 0
	cooldown = 0.25
	show_guide()

func menu_input(event):
	var delta := 0
	if event is InputEventKey and event.pressed and (not event.echo or event.keycode in [KEY_W,KEY_S,KEY_LEFT,KEY_RIGHT,KEY_UP,KEY_DOWN]):
		match event.keycode:
			KEY_ESCAPE, KEY_X:
				clear_design()
				return
			KEY_LEFT, KEY_RIGHT, KEY_UP, KEY_DOWN:
				var shift := Vector3(int(event.keycode==KEY_RIGHT)-int(event.keycode==KEY_LEFT),0,int(event.keycode==KEY_DOWN)-int(event.keycode==KEY_UP))
				if drone.step_size()>0:
					anchor += shift.rotated(Vector3.UP,snappedf(drone.azimuth,PI/2))*drone.step_size()
				else:
					anchor += shift.rotated(Vector3.UP,eye.rotation.y)*STEP
				anchor.x = clampf(anchor.x,-EXTENT,EXTENT)
				anchor.z = clampf(anchor.z,-EXTENT,EXTENT)
				preview(plan.kind,heading)
				return
			KEY_G:
				drone.snap_changed((drone.spacing.selected+1)%drone.spacing.item_count)
				return
			KEY_F:
				drone.focus = anchor
				drone.update_camera()
				return
			KEY_M:
				if merge_button.visible: merge_button.button_pressed = not merge_button.button_pressed
				return
			KEY_W, KEY_S:
				size_slider.value += 5 if event.keycode==KEY_W else -5
				return
			KEY_A, KEY_D:
				heading += deg_to_rad(15 if event.keycode==KEY_A else -15)
			KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6, KEY_7, KEY_8:
				delta = event.keycode-KEY_1-plan.kind
			KEY_ENTER, KEY_KP_ENTER:
				place_design()
				return
	if delta==0 and not (event is InputEventKey and event.pressed and event.keycode in [KEY_A,KEY_D]): return
	preview(posmod(plan.kind+delta,JumpPlan.NAMES.size()),heading)

func remember():
	history.append([heights.duplicate(),scoops.duplicate(),plan,passes,spare_soil,loose.duplicate(),packed.duplicate()])
	if history.size()>60:
		history.pop_front()

func collect_starting_pile() -> PackedInt32Array:
	var changed := PackedInt32Array()
	for i in loose.keys():
		if plan.footprint.has(i):
			loose.erase(i)
			continue
		var layers: Dictionary = loose[i]
		for origin in loose[i]:
			if not plan.contains(origin):
				continue
			if is_same(layers,loose[i]):
				layers = layers.duplicate()
				changed.append(i)
			var before := heights[i]
			heights[i] -= layers[origin]
			spare_soil += (before-heights[i])*plan.area
			layers.erase(origin)
		if layers.is_empty():
			loose.erase(i)
		else:
			loose[i] = layers
	return changed

func smooth_jump(p: Vector3) -> bool:
	if not plan or choosing or not plan.contains(p) or plan.remaining(heights)>spare_soil+0.00001:
		return false
	remember()
	var spill := collect_starting_pile() if passes==0 else PackedInt32Array()
	spare_soil = maxf(0,spare_soil+plan.shape(heights,JumpPlan.PASSES-passes))
	passes += 1
	swing_mode = 0
	if passes==JumpPlan.PASSES:
		for i in plan.cells:
			packed[i] = 1
	rebuild(plan.cells+spill)
	if passes==JumpPlan.PASSES:
		notice = "Bomb hole excavated" if plan.kind==JumpPlan.HOLE else JumpPlan.NAMES[plan.kind]+" complete     •     Dirt 100%     •     Smoothed 100%"
		clear_design()
		notice_time = 3
		wait_release = true
	show_guide()
	return true

func design_action(p: Vector3, dt: float):
	if wait_release:
		return
	if plan:
		if cooldown<=0 and smooth_jump(p):
			cooldown = 0.25
		return
	if elevation(p)-elevation(p,original)<0.005:
		hold = 0
		notice = "Place some dirt first, then hold %s over the pile" % controls.label("Design")
		notice_time = 0.4
		return
	hold += dt
	notice_time = 0.2
	notice = "Choosing a shape    %d%%" % mini(100,int(hold*200))
	if hold>=0.5:
		begin_design(p)

func begin_design(p: Vector3):
	anchor = Vector3(p.x,0,p.z)
	heading = eye.rotation.y
	hints.hide()
	buffered = 0
	choosing = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	wait_release = true
	notice_time = 0
	marker.clear_surfaces()
	preview(0,heading)

func move_player(dt: float, crouch: bool):
	var direction := Vector3(int(controls.held("Right"))-int(controls.held("Left")),0,int(controls.held("Back"))-int(controls.held("Forward")))
	var speed := 2.0 if crouch else (7.5 if controls.active("Sprint") else 4.0)
	var previous := eye.position
	eye.position += direction.normalized().rotated(Vector3.UP,eye.rotation.y)*dt*speed
	eye.position.x = clampf(eye.position.x,1-EXTENT,EXTENT-1)
	eye.position.z = clampf(eye.position.z,1-EXTENT,EXTENT-1)
	var floor_y := elevation(eye.position)
	if grounded and feet-floor_y<0.16:
		feet = floor_y
	else:
		vertical_speed -= 18.0*dt
		feet += vertical_speed*dt
		grounded = feet<=floor_y
		if grounded:
			feet = floor_y
			vertical_speed = 0
	view_height = move_toward(view_height,1.0 if crouch else 1.65,dt*4.5)
	var distance := Vector2(eye.position.x-previous.x,eye.position.z-previous.z).length()
	eye.position.y = feet+view_height+step_bob(dt,distance,speed)

func step_bob(dt: float, distance: float, speed: float) -> float:
	if pause_menu.bob.value==0:
		bob_amplitude = 0
		return 0
	var walking := grounded and distance>0.00001
	if walking:
		var stride := 1.2 if speed<4 else (2.2 if speed>4 else 1.8)
		bob_phase = fmod(bob_phase+TAU*distance/stride,TAU)
	var peak := 0.025 if speed<4 else (0.085 if speed>4 else 0.055)
	bob_amplitude = move_toward(bob_amplitude,peak if walking else 0.0,dt*0.5)
	return sin(bob_phase)*bob_amplitude*pause_menu.bob.value/100.0

func start_ride(index: int, colours: Array):
	controls.clear_latches()
	bike.mount(self,index,colours)
	shovel.hide()
	worker.hide()
	wire.clear_surfaces()
	marker.clear_surfaces()
	guide.hide()
	alerts.hide()
	hints.show()
	buffered = 0

func stop_ride():
	if not bike.visible: return
	pause_menu.bike_active = false
	eye.position = bike.position
	feet = elevation(eye.position)
	eye.position.y = feet+1.65
	eye.rotation = Vector3(-0.36,bike.yaw,0)
	view_height = 1.65
	grounded = true
	vertical_speed = 0
	bike.hide()
	eye.make_current()
	shovel.show()
	worker.show()
	worker.pose(self,0)
	if plan: plan.draw(self,wire)
	wait_release = true

func reset_map():
	stop_ride()
	clear_design()
	heights = original.duplicate()
	packed.fill(0)
	history.clear()
	loose.clear()
	scoops.clear()
	spare_soil = 0
	cooldown = 0
	buffered = 0
	hold = 0
	buffer_time = 0
	bob_phase = 0
	bob_amplitude = 0
	controls.clear_latches()
	tools.debris.emitting = false
	radius = 1
	for i in drone.knobs.size(): drone.knobs[i].set_value_no_signal(0 if i==4 else 100)
	eye.position = Vector3(0,0,9)
	feet = elevation(eye.position)
	view_height = 1.65
	eye.position.y = feet+view_height
	eye.rotation = Vector3(-0.36,0,0)
	vertical_speed = 0
	grounded = true
	worker.pose(self,0)
	update_pile()
	rebuild()
	notice = "Fresh dirt. The shovel forgives you."
	notice_time = 3
