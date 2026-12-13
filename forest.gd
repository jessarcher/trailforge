extends Node3D

const HALF = 128
const N = 2*HALF+1
const STEP = 0.125
var heights := PackedFloat32Array()
var original := PackedFloat32Array()
var faces := PackedInt32Array()
var ground := MeshInstance3D.new()
var eye := Camera3D.new()
var shovel := Node3D.new()
var marker := ImmediateMesh.new()
var hud := Label.new()
var radius := 1.0
var pause_menu := preload("res://pause_menu.gd").new()
var feet := 0.0
var vertical_speed := 0.0
var grounded := true
var view_height := 1.65
var bob_phase := 0.0
var bob_amplitude := 0.0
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
	for z in N:
		for x in N:
			heights.append((z-HALF)*STEP*0.072 + 0.18*sin(x*0.055)*cos(z*0.045))
			if x<N-1 and z<N-1:
				var i := z*N+x
				faces.append_array([i,i+1,i+N,i+1,i+N+1,i+N])
	original = heights.duplicate()
	add_child(ground)
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	ground.material_override = mat
	rebuild()
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	env.sky.sky_material = ProceduralSkyMaterial.new()
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	eye.environment = env
	add_child(eye)
	eye.position = Vector3(0,2,9)
	eye.rotation.x = -0.48
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48,-35,0)
	sun.shadow_enabled = true
	add_child(sun)
	for j in 165:
		var p := Vector3(sin(j*2.4),0,cos(j*2.4))*randf_range(15,27)
		p.y = p.z*0.072-2
		var h := randf_range(5,10)
		cylinder(self,p+Vector3.UP*2,0.22,0.14,4,"563a2e")
		cylinder(self,p+Vector3.UP*h*0.7,h*0.25,0,h,"285641")
		cylinder(self,p+Vector3.UP*h,h*0.18,0,h*0.8,"387556")
	eye.add_child(shovel)
	shovel.position = Vector3(0.36,-0.32,-0.62)
	shovel.rotation.x = 1.16
	cylinder(shovel,Vector3.ZERO,0.027,0.027,0.85,"cc8949")
	cylinder(shovel,Vector3(0,-0.52,0),0.13,0.095,0.28,"829197").scale.z = 0.2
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
	update_pile()
	var ring := MeshInstance3D.new()
	ring.mesh = marker
	var ink := StandardMaterial3D.new()
	ink.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ink.albedo_color = Color("ffe89a")
	ring.material_override = ink
	add_child(ring)
	add_child(hud)
	hud.position = Vector2(24,20)
	hud.add_theme_constant_override("outline_size",6)
	hud.add_theme_font_size_override("font_size",18)
	add_child(sound)
	setup_guide()
	add_child(pause_menu)
	pause_menu.setup(eye,shovel)
	pause_menu.god_mode_changed.connect(update_pile.unbind(1))
	feet = elevation(eye.position)
	eye.position.y = feet+view_height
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

func rebuild(changes = null):
	if changes==null:
		vertices.resize(N*N)
		normals.resize(N*N)
		colors.resize(N*N)
		for i in N*N:
			update_vertex(i)
	else:
		for i in changes:
			update_vertex(i)
			for offset in [-1,1,-N,N]:
				update_vertex(i+offset)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = faces
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	ground.mesh = mesh

func update_vertex(i: int):
	var x := i%N
	@warning_ignore("integer_division")
	var z := i/N
	vertices[i] = Vector3((x-HALF)*STEP,heights[i],(z-HALF)*STEP)
	var dx := heights[maxi(i-1,z*N)]-heights[mini(i+1,z*N+N-1)]
	var dz := heights[maxi(i-N,0)]-heights[mini(i+N,N*N-1)]
	normals[i] = Vector3(dx,2*STEP,dz).normalized()
	var exposed := absf(heights[i]-original[i])>0.005
	var tint := Color("ac7045") if exposed else Color("869c54")
	colors[i] = tint.darkened(0.06+0.025*sin(i*35.3))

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
		pile.scale = Vector3(0.11+0.11*fill,0.07+0.05*fill,0.025+0.17*fill)

func stroke(p: Vector3, mode: int) -> bool:
	if not pause_menu.god_mode and ((mode==-1 and scoops.size()>=SCOOP_LIMIT) or (mode==1 and scoops.is_empty())):
		return false
	var guided: bool = mode==1 and plan!=null and plan.contains(p)
	if guided and plan.remaining(heights)<=spare_soil+0.00001:
		return false
	var points := {}
	var total := 0.0
	for z in range(maxi(1,HALF+floori((p.z-radius)/STEP)),mini(N-1,HALF+ceili((p.z+radius)/STEP)+1)):
		for x in range(maxi(1,HALF+floori((p.x-radius)/STEP)),mini(N-1,HALF+ceili((p.x+radius)/STEP)+1)):
			var d := Vector2((x-HALF)*STEP-p.x,(z-HALF)*STEP-p.z).length()/radius
			if d<1:
				var weight := (1-d*d)**2
				points[z*N+x] = weight
				total += weight
	if total==0:
		return false
	var volume := minf(0.14,total*STEP*STEP*0.22)
	remember()
	var before: PackedFloat32Array = history.back()[0]
	# Preserve each scoop's actual volume even if the brush changes.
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
				var weight := maxf(0.01,plan.target[j]-heights[cell])
				points[cell] = weight
				total += weight
	if plan:
		for i in plan.cells:
			if points.has(i):
				passes = 0
				break
	for i in points:
		if mode==0:
			# Exchange soil between neighbours symmetrically.
			for offset in [-1,1,-N,N]:
				heights[i] += (before[i+offset]-before[i])*minf(points[i],points.get(i+offset,0.0))*0.22
		else:
			heights[i] += mode*volume*points[i]/(total*STEP*STEP)
		if mode==1 and not guided:
			# Copy on write so undo snapshots still reference the old layers.
			var layers: Dictionary = loose.get(i,{}).duplicate()
			var origin := Vector3(p.x,0,p.z)
			layers[origin] = layers.get(origin,0.0)+heights[i]-before[i]
			loose[i] = layers
		else:
			loose.erase(i)
	update_pile()
	rebuild(points)
	if mode!=0: sound.play_stroke(mode)
	return true

func _input(event):
	if choosing:
		if event is InputEventKey or event is InputEventMouseButton:
			menu_input(event)
		return
	if controls.pressed(event,"Cancel plan") and plan:
		clear_design()
		wait_release = true
		return
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		hold = 0
		wait_release = true
		pause_menu.open()
		return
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
		if plan:
			plan.draw(self,wire)
			show_guide()
		update_pile()
		rebuild()

func _process(dt):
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
	cooldown = maxf(0,cooldown-dt)
	shovel.rotation.x = 1.16+0.45*sin(PI*cooldown/0.25)
	marker.clear_surfaces()
	var stance := "CROUCH" if controls.active("Crouch") else ("SPRINT" if controls.active("Sprint") else "WALK")
	var load_text := "%d/%d%s" % [scoops.size(),SCOOP_LIMIT,"  FULL" if scoops.size()==SCOOP_LIMIT else ""]
	if pause_menu.god_mode:
		load_text = "∞   GOD MODE"
	hud.text = "TRAILFORGE    /    Shovel %s    /    Radius %.2f m    /    %s" % [load_text,radius,stance]
	hud.text += "\n%s  Jump     %s  Crouch     %s  Sprint     Esc  Pause" % [controls.label("Jump"),controls.label("Crouch"),controls.label("Sprint")]
	hud.text += "\n%s  Dig     %s  Deposit     Hold %s  Designs     %s  Smooth     %s  Undo" % [controls.label("Dig"),controls.label("Deposit"),controls.label("Design"),controls.label("Smooth"),controls.label("Undo")]
	var hit := false
	for step in range(1,121):
		var p := eye.position-eye.basis.z*step*0.05
		if maxf(absf(p.x),absf(p.z))>15.75:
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
	add_child(size_slider)
	size_slider.position = Vector2(370,652)
	size_slider.size = Vector2(540,32)
	size_slider.min_value = 45
	size_slider.max_value = 300
	size_slider.step = 1
	size_slider.value = 100
	size_slider.scrollable = false
	size_slider.focus_mode = Control.FOCUS_NONE
	size_slider.value_changed.connect(resize_preview)
	size_slider.hide()

func resize_preview(_value):
	if choosing and plan:
		preview(plan.kind,heading)

func preview(choice: int, angle: float):
	plan = JumpPlan.new(self,anchor,angle,choice,size_slider.value/100.0)
	plan.draw(self,wire)
	ink_guide.albedo_color = Color("72edff" if plan.valid else "ff745e")
	show_guide()

func show_guide():
	guide.show()
	size_slider.visible = choosing
	if choosing:
		var title := ""
		for i in JumpPlan.NAMES.size():
			var item := "%d  %s" % [i+1,JumpPlan.NAMES[i]]
			title += ("[ "+item+" ]" if i==plan.kind else item)+"      "
		guide.text = str(int(size_slider.value))+"%"+"     /     "+title+"\n"
		guide.text += ("%.2f m high   •   %.2f m long   •   %.2f m³ more dirt" % [plan.size.y,plan.size.z,maxf(0,plan.remaining(heights)-spare_soil)]) if plan.valid else "Too near the edge. Rotate or choose a smaller design."
		guide.text += "\nWheel  Browse     W / S  Size     A / D  Rotate     Enter  Select     Esc  Cancel\n\n"
	elif plan:
		var missing := plan.remaining(heights)-spare_soil
		var ready := missing<=0.00001
		var percent := 100 if ready else clampi(floori(100*(1-missing/plan.required)),0,99)
		ink_guide.albedo_color = Color("8df5ac" if ready else "ffce72")
		guide.text = "%s      Dirt  %d%%      Smoothed  %d%%\n" % [str(roundi(plan.scale_factor*100))+"%"+" "+JumpPlan.NAMES[plan.kind],percent,floori(100.0*passes/JumpPlan.PASSES)]
		guide.text += "Aim inside the outline and hold %s to smooth" % controls.label("Design") if ready else "Add %.2f m³ inside the outline with %s" % [ceilf(missing*100)/100,controls.label("Deposit")]
		guide.text += "\n%s  Cancel design     •     %.2f m³ spare soil" % [controls.label("Cancel plan"),spare_soil]
	else:
		guide.visible = notice_time>0
		guide.text = notice

func clear_design():
	if choosing: Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	size_slider.hide()
	plan = null
	choosing = false
	passes = 0
	hold = 0
	notice_time = 0
	wire.clear_surfaces()
	guide.hide()

func menu_input(event):
	var delta := 0
	if event is InputEventMouseButton and event.pressed:
		if event.button_index==MOUSE_BUTTON_WHEEL_UP: delta = -1
		if event.button_index==MOUSE_BUTTON_WHEEL_DOWN: delta = 1
	if event is InputEventKey and event.pressed and (not event.echo or event.keycode in [KEY_W,KEY_S]):
		match event.keycode:
			KEY_ESCAPE, KEY_X:
				clear_design()
				return
			KEY_W, KEY_S:
				size_slider.value += 5 if event.keycode==KEY_W else -5
				return
			KEY_A, KEY_D:
				heading += deg_to_rad(15 if event.keycode==KEY_A else -15)
			KEY_1, KEY_2, KEY_3:
				delta = event.keycode-KEY_1-plan.kind
			KEY_ENTER, KEY_KP_ENTER:
				if plan.valid:
					Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
					choosing = false
					hold = 0
					cooldown = 0.25
					show_guide()
				return
	if delta==0 and not (event is InputEventKey and event.pressed and event.keycode in [KEY_A,KEY_D]): return
	preview(posmod(plan.kind+delta,JumpPlan.NAMES.size()),heading)

func remember():
	history.append([heights.duplicate(),scoops.duplicate(),plan,passes,spare_soil,loose.duplicate()])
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
	rebuild(plan.cells+spill)
	if passes==JumpPlan.PASSES:
		notice = JumpPlan.NAMES[plan.kind]+" complete     •     Dirt 100%     •     Smoothed 100%"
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
	notice = "Choosing a jump    %d%%" % mini(100,int(hold*200))
	if hold>=0.5:
		anchor = p
		heading = eye.rotation.y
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
	eye.position.x = clampf(eye.position.x,-15,15)
	eye.position.z = clampf(eye.position.z,-15,15)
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
