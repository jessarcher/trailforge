extends Node3D

const N = 129
const STEP = 0.25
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
var tier := 0
const SCOOP_LIMIT = 3
var scoops: Array[float] = []
var pile := MeshInstance3D.new()
var cooldown := 0.0
var history := []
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
			heights.append((z-64)*0.018 + 0.18*sin(x*0.11)*cos(z*0.09))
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
	setup_guide()
	add_child(pause_menu)
	pause_menu.setup(eye,shovel)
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

func rebuild():
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	for z in N:
		for x in N:
			var i := z*N+x
			vertices.append(Vector3((x-64)*STEP,heights[i],(z-64)*STEP))
			var dx := heights[maxi(i-1,z*N)]-heights[mini(i+1,z*N+N-1)]
			var dz := heights[maxi(i-N,0)]-heights[mini(i+N,N*N-1)]
			normals.append(Vector3(dx,2*STEP,dz).normalized())
			var exposed := absf(heights[i]-original[i])>0.005
			var tint := Color("ac7045") if exposed else Color("869c54")
			colors.append(tint.darkened(0.06+0.055*sin(i*35.3)))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = faces
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	ground.mesh = mesh

func elevation(p: Vector3, field: PackedFloat32Array = heights) -> float:
	var x := clampf(p.x/STEP+64,0,127.999)
	var z := clampf(p.z/STEP+64,0,127.999)
	var i := int(z)*N+int(x)
	var a := x-int(x)
	var b := z-int(z)
	if a+b<=1:
		return field[i]*(1-a-b)+field[i+1]*a+field[i+N]*b
	return field[i+N+1]*(a+b-1)+field[i+1]*(1-b)+field[i+N]*(1-a)

func update_pile():
	pile.visible = not scoops.is_empty()
	if pile.visible:
		var fill := float(scoops.size())/SCOOP_LIMIT
		pile.scale = Vector3(0.11+0.11*fill,0.07+0.05*fill,0.025+0.17*fill)

func stroke(p: Vector3, mode: int) -> bool:
	if (mode==-1 and scoops.size()>=SCOOP_LIMIT) or (mode==1 and scoops.is_empty()):
		return false
	var points := {}
	var total := 0.0
	for z in range(1,N-1):
		for x in range(1,N-1):
			var d := Vector2((x-64)*STEP-p.x,(z-64)*STEP-p.z).length()/radius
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
	if mode==-1:
		scoops.append(volume)
	elif mode==1:
		volume = scoops.pop_back()
		if plan and plan.contains(p):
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
	update_pile()
	rebuild()
	return true

func _input(event):
	if choosing:
		if event is InputEventKey or event is InputEventMouseButton:
			menu_input(event)
		return
	if event is InputEventKey and event.pressed and event.keycode==KEY_X and plan:
		clear_design()
		wait_release = true
		return
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		hold = 0
		wait_release = true
		pause_menu.open()
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode==KEY_SPACE and grounded:
		vertical_speed = 6.2
		grounded = false
	if event is InputEventMouseMotion and Input.mouse_mode==Input.MOUSE_MODE_CAPTURED:
		eye.rotation.y -= event.relative.x*0.0025
		eye.rotation.x = clampf(eye.rotation.x-event.relative.y*0.0025,-1.52,1.4)
	if event is InputEventMouseButton and event.pressed:
		if event.button_index==MOUSE_BUTTON_WHEEL_UP:
			radius = minf(2,radius+0.125)
		elif event.button_index==MOUSE_BUTTON_WHEEL_DOWN:
			radius = maxf(0.25,radius-0.125)
		elif Input.mouse_mode!=Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
			cooldown = 0.25
	if event is InputEventKey and event.pressed and event.keycode==KEY_Z and history:
		var last = history.pop_back()
		heights = last[0]
		scoops = last[1]
		clear_design()
		plan = last[2]
		passes = last[3]
		if plan:
			plan.draw(self,wire)
			show_guide()
		update_pile()
		rebuild()

func _process(dt):
	if not Input.is_key_pressed(KEY_E):
		wait_release = false
		hold = 0
	if choosing:
		return
	notice_time = maxf(0,notice_time-dt)
	show_guide()
	if Input.mouse_mode!=Input.MOUSE_MODE_CAPTURED:
		hud.text = "Click to resume"
		return
	move_player(dt,Input.is_key_pressed(KEY_CTRL) or Input.is_key_pressed(KEY_C))
	cooldown = maxf(0,cooldown-dt)
	shovel.rotation.x = 1.16+0.45*sin(PI*cooldown/0.25)
	marker.clear_surfaces()
	hud.text = "TRAILFORGE    /    Shovel %d/%d%s    /    Radius %.2f m\nWASD  Walk     Space  Jump     Ctrl / C  Crouch     Esc  Pause\nLeft  Dig     Right  Deposit     Hold E  Designs     F  Smooth     Wheel  Size     Z  Undo" % [scoops.size(),SCOOP_LIMIT,"  FULL" if scoops.size()==SCOOP_LIMIT else "",radius]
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
		if Input.is_key_pressed(KEY_E):
			design_action(p,dt)
		elif cooldown<=0:
			var mode := int(Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT))-int(Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT))
			if (mode or Input.is_key_pressed(KEY_F)) and stroke(p,mode):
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
	guide.position = Vector2(190,570)
	guide.size = Vector2(900,128)
	guide.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	guide.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	guide.add_theme_font_size_override("font_size",20)
	var card := StyleBoxFlat.new()
	card.bg_color = Color("102523ed")
	card.set_corner_radius_all(12)
	guide.add_theme_stylebox_override("normal",card)
	guide.hide()

func preview(choice: int, angle: float):
	plan = JumpPlan.new(self,anchor,angle,choice,tier)
	plan.draw(self,wire)
	ink_guide.albedo_color = Color("72edff" if plan.valid else "ff745e")
	show_guide()

func show_guide():
	guide.show()
	if choosing:
		var title := ""
		for i in JumpPlan.NAMES.size():
			var item := "%d  %s" % [i+1,JumpPlan.NAMES[i]]
			title += ("[ "+item+" ]" if i==plan.kind else item)+"      "
		guide.text = JumpPlan.TIERS[tier]+"     /     "+title+"\n"
		guide.text += ("%.2f m high   •   %.2f m long   •   %.2f m³ more dirt" % [plan.size.y,plan.size.z,maxf(0,plan.remaining(heights))]) if plan.valid else "Too near the edge. Rotate or choose a smaller design."
		guide.text += "\nWheel  Browse     W / S  Size     A / D  Rotate     Enter  Select     Esc  Cancel"
	elif plan:
		var missing := plan.remaining(heights)
		var ready := missing<=0.00001
		var percent := 100 if ready else clampi(floori(100*(1-missing/plan.required)),0,99)
		ink_guide.albedo_color = Color("8df5ac" if ready else "ffce72")
		guide.text = "%s      Dirt  %d%%      Smoothed  %d%%\n" % [JumpPlan.TIERS[plan.tier]+" "+JumpPlan.NAMES[plan.kind],percent,floori(100.0*passes/JumpPlan.PASSES)]
		guide.text += "Aim inside the outline and hold E to smooth" if ready else "Add %.2f m³ inside the outline with right-click" % (ceilf(missing*100)/100)
		guide.text += "\nX  Cancel design"
	else:
		guide.visible = notice_time>0
		guide.text = notice

func clear_design():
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
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_ESCAPE, KEY_X:
				clear_design()
				return
			KEY_W, KEY_S:
				tier = clampi(tier+(1 if event.keycode==KEY_W else -1),0,JumpPlan.TIERS.size()-1)
			KEY_A, KEY_D:
				heading += deg_to_rad(15 if event.keycode==KEY_A else -15)
			KEY_1, KEY_2, KEY_3:
				delta = event.keycode-KEY_1-plan.kind
			KEY_ENTER, KEY_KP_ENTER:
				if plan.valid:
					choosing = false
					hold = 0
					cooldown = 0.25
					show_guide()
				return
	preview(posmod(plan.kind+delta,JumpPlan.NAMES.size()),heading)

func remember():
	history.append([heights.duplicate(),scoops.duplicate(),plan,passes])
	if history.size()>60:
		history.pop_front()

func smooth_jump(p: Vector3) -> bool:
	if not plan or choosing or not plan.contains(p) or plan.remaining(heights)>0.00001:
		return false
	remember()
	plan.shape(heights,JumpPlan.PASSES-passes)
	passes += 1
	rebuild()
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
		notice = "Place some dirt first, then hold E over the pile"
		notice_time = 0.4
		return
	hold += dt
	notice_time = 0.2
	notice = "Choosing a jump    %d%%" % mini(100,int(hold*200))
	if hold>=0.5:
		anchor = p
		heading = eye.rotation.y
		choosing = true
		wait_release = true
		notice_time = 0
		marker.clear_surfaces()
		preview(0,heading)

func move_player(dt: float, crouch: bool):
	var direction := Vector3(int(Input.is_key_pressed(KEY_D))-int(Input.is_key_pressed(KEY_A)),0,int(Input.is_key_pressed(KEY_S))-int(Input.is_key_pressed(KEY_W)))
	var speed := 2.0 if crouch else 4.0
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
	eye.position.y = feet+view_height
