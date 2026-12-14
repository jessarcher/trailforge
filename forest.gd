extends Node3D

const Join = preload("res://trail_join.gd")
const Valley = preload("res://resort/valley.gd")
const HALF = 1024
const N = 2*HALF+1
const STEP = 0.125
const FULL_EXTENT = HALF*STEP
const START_EXTENT := 80.0
var career := preload("res://career.gd").new()
var removal := preload("res://removal.gd").new()
var resort := preload("res://resort/club.gd").new()
var park := preload("res://park.gd").new()
var progress := preload("res://trail_progress.gd").new()
var EXTENT: float:
	get: return 96.0 if course else (START_EXTENT if level()==0 else FULL_EXTENT)
var displayed_extent := 0.0
var switching := false
var view := preload("res://player_view.gd").new()
var ready_to_save := false
const Equipment = preload("res://equipment.gd")
var shovel_tier: int:
	get: return 4 if pause_menu.god_mode else career.park.shovel
var axe_tier: int:
	get: return 4 if pause_menu.god_mode else career.park.axe
var scoop_limit: int:
	get: return Equipment.CAPACITY[shovel_tier]
var stroke_time: float:
	get: return 0.09 if park.world and park.bucket else Equipment.STROKE[shovel_tier]

func refresh_tools():
	Equipment.finish(tools.metal,shovel_tier)
	Equipment.finish(timber.edge,axe_tier)
	timber.refresh_equipment()
	timber.swing = 0
	update_pile()

func level() -> int:
	return 4 if pause_menu.god_mode else career.stage

var bike := preload("res://ride.gd").new()
var worker := preload("res://trail_worker.gd").new()
const FlowLine = preload("res://flow_line.gd")
const BigAir = preload("res://big_air.gd")
const RideCourse = preload("res://ride_course.gd")
var course: RideCourse
var map_id := 0
var grade := 0.072
var sun := DirectionalLight3D.new()
var grounds := preload("res://scenery/grounds.gd").new()
var timber := preload("res://timber.gd").new()
var parked := {}
var planks := {}
var decks := preload("res://scenery/timber_deck.gd").new()
var blocked := false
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
var jumps := preload("res://jump_hud.gd").new()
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
var flying := false
var noclip := false
var jump_tap := 0.0
var view_height := 1.65
var bob_phase := 0.0
var bob_amplitude := 0.0
var drone := preload("res://drone.gd").new()
var merge_button := CheckButton.new()
var size_slider := HSlider.new()
var controls := pause_menu.controls
var sound := preload("res://soil_audio.gd").new()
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
	removal.game = self
	if career.path!="": pause_menu.saves.select_paths(self)
	map_id = career.load_game()
	pause_menu.current_map = map_id
	pause_menu.career = career
	seed(91)
	lawn.frequency = 0.23
	make_terrain()
	build_meadow_indices()
	for z in TILE:
		for x in TILE:
			var i := z*(TILE+1)+x
			faces.append_array([i,i+1,i+TILE+1,i+1,i+TILE+2,i+TILE+1])
	packed.resize(N*N)
	original = heights.duplicate()
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://trail_surface.gdshader")
	var grain := NoiseTexture2D.new()
	var noise := FastNoiseLite.new()
	noise.frequency = 0.041
	noise.fractal_octaves = 5
	grain.noise = noise
	grain.seamless = true
	grain.generate_mipmaps = true
	mat.set_shader_parameter("grain",grain)
	for i in TILES*TILES:
		var ground := MeshInstance3D.new()
		ground.material_override = mat
		add_child(ground)
		chunks.append(ground)
	rebuild()
	displayed_extent = EXTENT
	show_area()
	add_child(decks)
	decks.setup(self)
	add_child(eye)
	eye.position = spawn_point()
	eye.rotation.x = -0.36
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
	tools.make_bucket(shovel)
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
	add_child(grounds)
	grounds.setup(self)
	add_child(timber)
	timber.setup(self)
	eye.make_current()
	pause_menu.setup(eye,shovel)
	add_child(park)
	park.setup(self)
	pause_menu.park_menu.setup(park,pause_menu)
	pause_menu.ride_requested.connect(start_ride)
	pause_menu.dismount_requested.connect(stop_ride)
	pause_menu.reset_requested.connect(reset_map)
	pause_menu.map_requested.connect(switch_map)
	fps.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	fps.offset_left = -140
	fps.offset_right = -20
	fps.offset_top = 20
	fps.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pause_menu.show_fps.toggled.connect(show_frame_rate)
	show_frame_rate(pause_menu.show_fps.button_pressed)
	pause_menu.god_mode_changed.connect(change_access)
	add_child(progress)
	add_child(jumps)
	pause_menu.saves.setup_indicator(self)
	bike.motion_reset.connect(jumps.reset_attempt)
	bike.jump_landed.connect(func(result: Vector3): jumps.record(result,map_id==BigAir.MAP))
	career.restore(self)
	refresh_tools()
	ready_to_save = true
	add_child(view)
	feet = elevation(eye.position)
	eye.position.y = feet+view_height
	worker.pose(self,0)
	view.setup(self)
	add_child(resort)
	resort.setup(self)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if not career.park.intro and career.path!="" and pause_menu.animate:
		show_season.call_deferred()

func show_season():
	career.park.intro = true
	career.dirty = true
	pause_menu.open()
	pause_menu.park_menu.open()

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

# Virgin tiles only need a few interior samples. Keep every boundary point
# so the next tile can switch to full shovel resolution without a crack.
var meadow_samples := PackedInt32Array()
var meadow_faces := PackedInt32Array()
var meadows: Array[ArrayMesh] = []
var detailed := {}
var dense_samples := PackedInt32Array()

func build_meadow_indices():
	for z in TILE+1:
		for x in TILE+1: dense_samples.append(z*N+x)
	var lookup := {}
	const STRIDE := 4
	for z in range(0,TILE,STRIDE):
		for x in range(0,TILE,STRIDE):
			var base := z*N+x
			var corners := [base,base+STRIDE,base+STRIDE*(N+1),base+STRIDE*N]
			var edges := [z==0,x+STRIDE==TILE,z+STRIDE==TILE,x==0]
			var centre := meadow_samples.size()
			meadow_samples.append(base+2*(N+1))
			for edge in 4:
				var inc: int = [1,N,-1,-N][edge]
				var step := 1 if edges[edge] else STRIDE
				for j in range(0,STRIDE,step):
					meadow_faces.append(centre)
					for offset in [j,j+step]:
						var sample: int = corners[edge]+offset*inc
						if not lookup.has(sample):
							lookup[sample] = meadow_samples.size()
							meadow_samples.append(sample)
						meadow_faces.append(lookup[sample])

func rebuild(changes = null, temporary := false):
	if changes==null:
		if woodland.meadow: woodland.meadow.invalidate()
		if grounds.world: grounds.refresh()
		if meadows.is_empty():
			for id in chunks.size():
				var mesh := tile_mesh(id,course!=null and course.on_route(id,TILES))
				meadows.append(mesh)
				chunks[id].mesh = mesh
		for id in detailed: chunks[id].mesh = meadows[id]
		detailed.clear()
		return
	var dirty := {}
	for i in changes:
		var x := int(i)%N
		var z := floori(float(i)/N)
		# Normals on both sides of an edge depend on the edited heights.
		for tz in range(maxi(0,(z-2)>>TILE_BITS),mini(TILES-1,(z+1)>>TILE_BITS)+1):
			for tx in range(maxi(0,(x-2)>>TILE_BITS),mini(TILES-1,(x+1)>>TILE_BITS)+1):
				dirty[tz*TILES+tx] = true
	if woodland.meadow: woodland.meadow.invalidate(dirty)
	grounds.refresh(dirty)
	if park.world and not course:
		if temporary: park.outline.dirty = true
		else: park.terrain_edited(dirty)
		resort.village.ground_signs()
	for id in dirty:
		detailed[id] = true
		chunks[id].mesh = tile_mesh(id,true)
	for i in timber.trunks.size():
		if timber.felled.has(i): continue
		var tree := timber.trunks[i]
		var col := floori((tree.position.x+FULL_EXTENT)/(TILE*STEP))
		var row := floori((tree.position.z+FULL_EXTENT)/(TILE*STEP))
		if dirty.has(row*TILES+col): tree.position.y = elevation(tree.position)-0.12

func floor_height(i: int) -> float:
	if packed[i]==2 and planks.get(i) is Vector3: return planks[i].z
	return heights[i]

func tile_mesh(id: int, fine: bool) -> ArrayMesh:
	var positions := PackedVector3Array()
	var lighting := PackedVector3Array()
	var paint := PackedColorArray()
	var board_coords := PackedVector2Array()
	var board_mask := PackedVector2Array()
	var start := (id%TILES)*TILE+floori(float(id)/TILES)*TILE*N
	var samples := dense_samples if fine else meadow_samples
	for offset in samples:
		var i := start+offset
		var x := i%N
		@warning_ignore("integer_division")
		var z := i/N
		var v := Vector3((x-HALF)*STEP,heights[i],(z-HALF)*STEP)
		var framed := fine and packed[i]==2 and planks.get(i) is Vector3
		if framed: v.y = planks[i].z
		positions.append(v)
		var dx := heights[maxi(i-1,z*N)]-heights[mini(i+1,z*N+N-1)]
		var dz := heights[maxi(i-N,0)]-heights[mini(i+N,N*N-1)]
		if fine and not planks.is_empty():
			dx = floor_height(maxi(i-1,z*N))-floor_height(mini(i+1,z*N+N-1))
			dz = floor_height(maxi(i-N,0))-floor_height(mini(i+N,N*N-1))
		lighting.append(Vector3(dx,2*STEP,dz).normalized())
		var field := lawn.get_noise_2d(v.x,v.z)*0.58+0.5
		if fine:
			board_coords.append(Vector2.ZERO if framed else planks.get(i,Vector2.ZERO))
			board_mask.append(Vector2(1 if packed[i]==2 and not framed else 0,0))
		if (packed[i]!=0 and not framed) or absf(v.y-original[i])>0.005:
			paint.append(Color("89563e").lerp(Color("c78a60"),field))
		elif map_id>=5:
			var palette: Array = Valley.BIOMES[map_id-5]
			paint.append(Color(palette[3]+"00").lerp(Color(palette[4]+"00"),field))
		elif map_id==1:
			paint.append(Color("91733900").lerp(Color("d8b96b00"),field))
		else:
			paint.append(Color("244b2e00").lerp(Color("95aa4800"),field))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = positions
	arrays[Mesh.ARRAY_NORMAL] = lighting
	arrays[Mesh.ARRAY_COLOR] = paint
	if fine:
		arrays[Mesh.ARRAY_TEX_UV] = board_coords
		arrays[Mesh.ARRAY_TEX_UV2] = board_mask
	arrays[Mesh.ARRAY_INDEX] = faces if fine else meadow_faces
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	return mesh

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
		var fill := 1.0 if pause_menu.god_mode else float(scoops.size())/scoop_limit
		pile.scale = Vector3(0.12+0.10*fill,0.14+0.10*fill,0.05+0.14*fill)

func stroke(p: Vector3, mode: int) -> bool:
	if not pause_menu.god_mode and ((mode==-1 and scoops.size()>=scoop_limit) or (mode==1 and scoops.is_empty())):
		return false
	var guided: bool = mode==1 and plan!=null and plan.contains(p)
	var missing := plan.remaining(heights)-spare_soil if guided else 0.0
	if guided and missing<=0.00001:
		return false
	# A full scoop needs enough space to avoid creating a needle of dirt.
	var brush := maxf(radius,1.6) if park.bucket and mode==-1 else radius
	if mode==1 and not guided and not pause_menu.god_mode:
		brush = maxf(radius,sqrt(3*scoops.back()/(PI*0.28)))
	var points := {}
	var total := 0.0
	for z in range(maxi(1,HALF+floori((p.z-brush)/STEP)),mini(N-1,HALF+ceili((p.z+brush)/STEP)+1)):
		for x in range(maxi(1,HALF+floori((p.x-brush)/STEP)),mini(N-1,HALF+ceili((p.x+brush)/STEP)+1)):
			var d := Vector2((x-HALF)*STEP-p.x,(z-HALF)*STEP-p.z).length()/brush
			if d<1 and packed[z*N+x]!=2 and max(abs(x-HALF),abs(z-HALF))*STEP<EXTENT:
				var weight := (1-d*d)**2
				points[z*N+x] = weight
				total += weight
	if total==0:
		return false
	var volume := minf(JumpPlan.SCOOP*maxi(resort.yard.load_size,4 if park.bucket else 1),total*STEP*STEP*0.22)
	remember(plan.cells if guided else PackedInt32Array(points.keys()))
	# The unlimited shovel leaves the normal inventory intact, including on undo.
	if mode==-1 and not pause_menu.god_mode:
		scoops.append(volume)
	elif mode==1:
		if not pause_menu.god_mode:
			volume = scoops.pop_back()
			if guided: volume = plan.deposit(volume,missing)
		elif guided:
			volume = missing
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
	# Carry float32 rounding forward instead of losing part of a scoop
	# across thousands of vertices on a long jump or an overlapping bank.
	var carry := 0.0
	for i in points:
		var before := heights[i]
		if mode!=0:
			var wanted: float = before+mode*volume*points[i]/(total*STEP*STEP)+carry
			heights[i] = wanted
			carry = wanted-heights[i]
		if mode==1 and not guided:
			# Copy on write so undo snapshots still reference the old layers.
			var layers: Dictionary = loose.get(i,{}).duplicate()
			var origin := Vector3(p.x,0,p.z)
			layers[origin] = layers.get(origin,0.0)+heights[i]-before
			loose[i] = layers
		else:
			loose.erase(i)
	if mode==0:
		# Multiple conservative passes even out sharp shovel marks.
		for pass_index in 4:
			var snapshot := {}
			for i in points: snapshot[i] = heights[i]
			for i in points:
				for offset in [-1,1,-N,N]:
					if not points.has(i+offset): continue
					heights[i] += (snapshot[i+offset]-snapshot[i])*minf(points[i],points.get(i+offset,0.0))*0.22
	update_pile()
	rebuild(points)
	swing_mode = mode
	sound.play_stroke(mode)
	if mode!=0:
		tools.scatter(Vector3(p.x,elevation(p),p.z),mode)
	return true

func shovel_target() -> Vector3:
	for step in range(1,121):
		var p := eye.position-eye.basis.z*step*0.05
		if maxf(absf(p.x),absf(p.z))>EXTENT-STEP*2: break
		if p.y<=elevation(p): return p
	return Vector3.INF

func _input(event):
	if resort.media.replaying:
		if event.is_action_pressed("ui_cancel"): resort.media.stop_clip()
		return
	if resort.village.travelling>=0: return
	if resort.yard.machine:
		if event is InputEventKey and event.pressed and event.keycode in [KEY_E,KEY_ESCAPE]:
			resort.yard.leave()
			get_viewport().set_input_as_handled()
		return
	if removal.active:
		if controls.pressed(event,"Cancel plan") or controls.pressed(event,"Undo"):
			removal.cancel()
			return
		if controls.pressed(event,"Deposit"):
			if removal.progress==0 and removal.choices.size()>1:
				removal.selected = (removal.selected+1)%removal.choices.size()
				removal.prepare()
			return
		if controls.pressed(event,"Drone") or controls.pressed(event,"Design"): return
		if controls.pressed(event,"Park") or controls.pressed(event,"Bike lift") or event.is_action_pressed("ui_cancel") or (event is InputEventKey and event.pressed and event.keycode in [KEY_1,KEY_2,KEY_3,KEY_4,KEY_I,KEY_TAB]):
			removal.cancel()
	if event is InputEventKey and event.pressed and not event.echo and not choosing and not view.boarding and not park.active:
		if event.keycode==KEY_TAB:
			get_viewport().set_input_as_handled()
			bike.cancel_hop()
			resort.phone.open()
			return
		if bike.visible and event.keycode>=KEY_1 and event.keycode<=KEY_5:
			resort.media.stunt(event.keycode-KEY_0)
			return
	if view.boarding: return
	if choosing:
		if event is InputEventKey:
			menu_input(event)
		else:
			drone.pointer(event)
		return
	if controls.pressed(event,"Park") and park.allowed:
		bike.cancel_hop()
		pause_menu.open()
		pause_menu.park_menu.open()
		return
	if park.active and (park.mode==park.Mode.GUEST or park.countdown>0) and not event.is_action_pressed("ui_cancel"): return
	if park.allowed and not park.active and park.data.lift and controls.pressed(event,"Bike lift"):
		park.lift()
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if course and bike.visible and event.keycode==KEY_R:
			switch_map(map_id)
			return
		if event.keycode==KEY_I:
			bike.cancel_hop()
			pause_menu.inventory(timber.logs,scoops.size())
			return
		if not bike.visible and event.keycode in [KEY_3,KEY_4]:
			timber.select_extra(Equipment.Item.CUTTER if event.keycode==KEY_3 else Equipment.Item.PICK)
			return
		if not bike.visible and event.keycode in [KEY_1,KEY_2]:
			if event.keycode==KEY_2 and axe_tier<0:
				career.announce("Win Opening Day to stock the tool shop." if level()==0 else controls.label("Park")+"   Bike park    /    Shop    •    Wooden axe   $100")
			timber.equip(event.keycode==KEY_2)
			return
	if not bike.visible and controls.pressed(event,"Cancel plan"):
		if plan:
			clear_design()
			wait_release = true
		elif not timber.equipped and not park.active:
			removal.begin(shovel_target())
		return
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		hold = 0
		wait_release = true
		buffered = 0
		bike.cancel_hop()
		jump_tap = 0
		pause_menu.open()
		return
	if bike.visible:
		if bike.crashed: return
		if controls.pressed(event,"Design") and bike.on_ground:
			stop_ride()
			return
		if event is InputEventMouseMotion and bike.on_ground:
			bike.weight_target = clampf(bike.weight_target+event.relative.y*0.008,-1,1)
		if controls.pressed(event,"Jump"):
			bike.begin_hop()
			# Wheel bindings only send a momentary pulse.
			if -controls.keys["Jump"] in [4,5,6,7]: bike.release_hop()
		elif controls.released(event,"Jump"):
			bike.release_hop()
		return
	if flying and controls.pressed(event,"Noclip"):
		set_noclip(not noclip)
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
	if controls.pressed(event,"Jump"):
		if pause_menu.god_mode and jump_tap>0:
			set_flight(not flying)
			return
		if pause_menu.god_mode: jump_tap = 0.32
		if grounded:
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
		cooldown = stroke_time
	if controls.pressed(event,"Undo") and history:
		var last = history.pop_back()
		if last.has("joint"):
			career.joins.erase(last.joint)
			career.dirty = true
		elif last.has("removed"): removal.restore(last)
		else: career.undo(map_id,last.get("feature",-1))
		for j in last.cells.size():
			var i: int = last.cells[j]
			heights[i] = last.y[j]
			packed[i] = last.mask[j]
		if last.has("cost"):
			timber.logs += last.cost
			for cell in last.cells: planks.erase(cell)
		scoops = last.scoops
		clear_design()
		plan = last.plan
		if plan and (plan.kind>=career.DESIGN_COUNT[level()] or last.get("god",false)!=pause_menu.god_mode): plan = null
		passes = last.passes
		spare_soil = last.spare
		loose = last.loose
		if plan:
			plan.draw(self,wire)
			show_guide()
		update_pile()
		rebuild(last.cells)
		if last.has("cost") or last.has("removed"): decks.sync(self)

func show_frame_rate(enabled: bool):
	fps.visible = enabled
	if enabled:
		fps.text = "%d FPS" % Engine.get_frames_per_second()

func _process(dt):
	career.toast_time = maxf(0,career.toast_time-dt)
	jump_tap = maxf(0,jump_tap-dt)
	resort.tick(dt)
	var touring := resort.media.replaying or resort.village.travelling>=0
	if resort.yard.machine:
		resort.yard.drive(minf(dt,0.1))
	elif not touring:
		tick(dt)
		if bike.visible and not park.active and resort.media.combo_time>0:
			hud.text += "    •    %d pts   ×%d" % [resort.media.points,resort.media.combo]
	park.outline.refresh(park)
	if flying and not choosing:
		hud.text = "GOD MODE    /    "+("NOCLIP" if noclip else "FLIGHT")
		hints.text = "%s   Rise (double tap to land)      %s   Descend      %s   Boost      %s   Toggle noclip" % [controls.label("Jump"),controls.label("Crouch"),controls.label("Sprint"),controls.label("Noclip")]
	var size := get_viewport().get_visible_rect().size
	var full := pause_menu.hud_mode.selected==0
	progress.visible = not pause_menu.god_mode or (full and not choosing)
	if progress.visible:
		if course: course.update_station(bike.position if bike.visible else eye.position)
		progress.refresh(self,size)
	hud.position.y = progress.position.y+progress.size.y+8 if progress.visible else 20
	jumps.refresh(bike,map_id==BigAir.MAP,full and not choosing and not view.boarding,size.x,hud.position.y,dt)
	alerts.position.y = hud.position.y+55
	hud.visible = not choosing and (full or (bike.visible and pause_menu.hud_mode.selected==1))
	if bike.visible and not full: hud.text = "%d km/h" % roundi(Vector2(bike.speed,bike.slip).length()*3.6)
	hints.visible = full and not choosing and not view.boarding and (bike.visible or timber.equipped or not guide.visible)
	hints.position.y = size.y-(92 if bike.visible else 70)
	guide.position = Vector2((size.x-guide.size.x)/2,size.y-180)
	guide.visible = guide.visible and (full or removal.active) and not timber.equipped
	alerts.visible = alerts.visible and full and not choosing and not bike.visible
	fps.visible = full and pause_menu.show_fps.button_pressed
	fps.offset_top = hud.position.y if choosing and progress.visible else 20
	timber.update_bar(full and not resort.yard.machine and not guide.visible and not park.active,size)
	pause_menu.saves.tick(self,dt)
	if touring:
		hud.visible = false
		hints.visible = false
		timber.bar.visible = false
		progress.visible = false
	if not touring and not resort.yard.machine and view.external and not choosing and not bike.visible and not park.active: view.position_camera()

func tick(dt):
	if park.active:
		var dt_ride := minf(dt,0.1)
		if park.countdown>0:
			park.countdown = maxf(0,park.countdown-dt_ride)
			hud.text = "BIKE PARK    /    "+("GO!" if park.countdown==0 else str(ceili(park.countdown)))
			hints.text = "Follow the mint gates and finish under the gold arch."
			return
		if park.mode==park.Mode.GUEST:
			hud.text = "GUEST RUN    /    %s     •     %d km/h" % [park.GUESTS[park.profile],roundi(park.guest.speed*3.6)]
			hints.text = controls.label("Park")+"   Bike park    •    Watch for a jump, a safe landing and a clean finish"
			park.drive_guest(dt_ride)
			park.step(dt_ride)
			return
	if view.boarding:
		view.step(minf(dt,0.1))
		hud.text = "MOUNTING" if view.mounting else "DISMOUNTING"
		hints.text = ""
		return
	if fps.visible:
		fps.text = "%d FPS" % Engine.get_frames_per_second()
	if bike.visible:
		var pedal := int(controls.held("Forward"))-int(controls.held("Back"))
		var steer := int(controls.held("Left"))-int(controls.held("Right"))
		var before := bike.position
		var grounded_before := bike.on_ground
		bike.advance(self,minf(dt,0.1),pedal,steer,controls.held("Alt crouch"),controls.held("Sprint"),
			controls.held("Crouch"),controls.held("Dig"),controls.held("Deposit"))
		if park.active:
			if controls.held("Alt crouch") or controls.held("Dig") or controls.held("Deposit"): park.braked = true
			park.step(minf(dt,0.1))
		if not course and not pause_menu.god_mode and not bike.crashed and (grounded_before or bike.on_ground):
			career.ride(map_id,before,bike.position)
		var state := "RIDE"
		if not bike.on_ground: state = "AIR"
		elif bike.fakie: state = "FAKIE"
		elif bike.charging: state = "LOAD  %d%%" % roundi(100*bike.preload_amount)
		elif bike.balance: state = "WHEELIE" if pedal>0 else "MANUAL"
		elif bike.skid>0.55: state = "DRIFT" if absf(bike.slip)>0.4 else "SKID"
		elif bike.crouch>0.5: state = "PUMP"
		hud.text = "TRAILFORGE    /    %s     •     %d km/h     •     Fork %d mm    Rear %d mm" % [state,roundi(Vector2(bike.speed,bike.slip).length()*3.6),roundi(1000*bike.compression.x),roundi(1000*bike.compression.y)]
		hints.text = "%s Pedal   %s Reverse   %s / %s Steer   %s Brake   %s Hold / release hop   %s Lift   %s Pump   %s Dismount" % [controls.label("Forward"),controls.label("Back"),controls.label("Left"),controls.label("Right"),controls.label("Alt crouch"),controls.label("Jump"),controls.label("Sprint"),controls.label("Crouch"),controls.label("Design")]
		hints.text += "\nMouse ↑ / ↓   Shift weight      %s   Front brake      %s   Rear brake" % [controls.label("Dig"),controls.label("Deposit")]
		if not bike.on_ground:
			hints.text = "%s  Front flip     %s  Backflip     %s / %s  Spin     1–5   Tricks" % [controls.label("Forward"),controls.label("Back"),controls.label("Left"),controls.label("Right")]
			if bike.held_at_launch!=0: hints.text += "    •    Release pedal first"
			hud.text = "AIR    /    %d km/h     •     %d° flip    •    %d° spin" % [roundi(absf(bike.speed)*3.6),roundi(rad_to_deg(bike.spin)),roundi(rad_to_deg(bike.whip))]
		elif bike.charging:
			hints.text = "Release %s to hop     •     Time it with the lip" % controls.label("Jump")
		elif bike.trick_time>0:
			hud.text += "     •     "+bike.trick
		elif bike.balance:
			hud.text += "     •     %d° lift" % roundi(rad_to_deg(bike.wheelie))
		else:
			hints.text += "     Hold rear brake + steer to drift"
		if park.headliner>=0 and bike.on_ground:
			hints.text = park.Season.RULE[park.headliner].replace("Jump",controls.label("Jump"))
		if bike.crashed:
			hud.text = "WIPEOUT    /    "+bike.reason
			hints.text = "Getting back on the bike…"
			if bike.fall_time>=2.1: bike.recover(self)
		return
	if not controls.held("Design"):
		wait_release = false
		hold = 0
	if choosing:
		drone.fly(minf(dt,0.1))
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
	var swing := sin(PI*clampf(cooldown/stroke_time,0,1))
	shovel.rotation.x = 1.68-swing*(0.5 if swing_mode<0 else 0.32)
	shovel.rotation.z = 0.32+swing*(0.95 if swing_mode>0 else -0.13)
	tools.set_bucket(shovel,pile,park.bucket,swing)
	marker.clear_surfaces()
	if timber.equipped:
		if timber.extra>=0: timber.use_extra(dt)
		else: timber.use_axe(dt)
		return
	var stance := "CROUCH" if controls.active("Crouch") else ("SPRINT" if controls.active("Sprint") else "WALK")
	var dig_radius := maxf(radius,1.6) if park.bucket else radius
	var load_text := "%d/%d scoops" % [scoops.size(),scoop_limit]
	if pause_menu.god_mode:
		load_text = "∞   GOD MODE"
	hud.text = "TRAILFORGE    /    Tab  Park phone     •     %s     •     %s     •     %.2f m" % [stance,load_text,dig_radius]
	hints.text = "%s   Dig      %s   Place      Hold %s   Design      %s   Drone      %s   Smooth      %s   Undo      Esc   Menu" % [controls.label("Dig"),controls.label("Deposit"),controls.label("Design"),controls.label("Drone"),controls.label("Smooth"),controls.label("Undo")]
	hints.visible = not guide.visible
	alerts.visible = notice_time>0 or (not pause_menu.god_mode and scoops.size()==scoop_limit)
	alerts.text = notice if notice_time>0 else "Shovel full    •    %s to place" % controls.label("Deposit")
	if not controls.held("Dig"): removal.wait_release = false
	var p := shovel_target()
	if p.is_finite():
		marker.surface_begin(Mesh.PRIMITIVE_LINE_STRIP)
		for j in 65:
			var v := p+Vector3(cos(j*TAU/64),0,sin(j*TAU/64))*dig_radius
			v.y = elevation(v)+0.035
			marker.surface_add_vertex(v)
		marker.surface_end()
	if removal.active:
		alerts.hide()
		removal.step(p)
		if removal.active: removal.describe()
		return
	if p.is_finite():
		if removal.wait_release:
			buffered = 0
			return
		if not plan and packed[removal.index_at(p)] and notice_time<=0:
			var ids := removal.candidates(p)
			if not ids.is_empty():
				var label: String = JumpPlan.NAMES[removal.feature(ids[0]).kind] if ids[0]>=0 else "connected patch"
				alerts.visible = true
				alerts.text = controls.label("Cancel plan")+"   Remove "+label
		if controls.held("Design"):
			design_action(p,dt)
		elif cooldown<=0:
			var mode := int(controls.held("Deposit"))-int(controls.held("Dig"))
			if buffered!=0:
				mode = buffered
				buffered = 0
			if (mode or controls.held("Smooth")) and stroke(p,mode):
				cooldown = stroke_time
	else:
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

func preview(choice: int, angle: float, rotating := false):
	if choice<0 or choice>=career.DESIGN_COUNT[level()]: return
	heading = angle
	drone.snap_anchor()
	plan = JumpPlan.new(self,anchor,heading,choice,size_slider.value/100.0,merge_button.button_pressed,drone.dimensions(),drone.knobs[4].value/100.0,drone.knobs[5].value/100.0,drone.pace.selected,rotating,int(drone.bend.value))
	if not rotating and not drone.wood.button_pressed:
		plan.extend_from = Join.preceding(self,plan)
	blocked = grounds.obstructs(plan) or timber.obstructs(plan)
	plan.draw(self,wire,true)
	ink_guide.albedo_color = Color("72edff" if plan.valid and not blocked else "ff745e")
	if rotating:
		drone.turn_preview(plan)
		return
	if (not plan.overlaps and plan.extend_from<0) or choice==JumpPlan.HOLE:
		merge_button.set_pressed_no_signal(false)
		plan.merge = false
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
		if ready:
			guide.text += "Aim inside the outline and hold %s to smooth" % controls.label("Design")
		else:
			var loads := 1 if pause_menu.god_mode else plan.fill_scoops(missing)
			if park.bucket: loads = ceili(loads/4.0)
			guide.text += "%s   Dig beside trail    •    %s   Add %d full scoop%s inside" % [controls.label("Dig"),controls.label("Deposit"),loads,"" if loads==1 else "s"]
		guide.text += "\n%s  Cancel design     •     %.2f m³ spare soil" % [controls.label("Cancel plan"),spare_soil]
		var offset := plan.center-eye.position
		offset.y = 0
		if offset.length()>6:
			var across := offset.dot(eye.basis.x)
			var ahead := offset.dot(Vector3.FORWARD.rotated(Vector3.UP,eye.rotation.y))
			var cue := "ahead" if ahead>0.92*offset.length() else ("turn right" if across>0 else "turn left")
			guide.text += "      •      Centre %.0f m   %s" % [offset.length(),cue]
	else:
		guide.visible = false


func clear_design():
	if choosing: Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	drone.close()
	merge_button.hide()
	merge_button.set_pressed_no_signal(false)
	plan = null
	choosing = false
	if view.world: view.refresh()
	passes = 0
	hold = 0
	notice_time = 0
	wire.clear_surfaces()
	guide.hide()

func place_design():
	if not choosing: return
	drone.finish_turn()
	if not plan.valid or blocked or plan.touches_wood: return
	if plan.kind>=career.DESIGN_COUNT[level()]: return
	if level()>0 and drone.wood.button_pressed and plan.kind!=JumpPlan.HOLE:
		build_timber()
		return
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	drone.close()
	merge_button.hide()
	choosing = false
	if view.world: view.refresh()
	plan.draw(self,wire)
	hold = 0
	cooldown = stroke_time
	show_guide()

func menu_input(event):
	if event is InputEventKey and not event.pressed and event.keycode==drone.turn_key:
		drone.finish_turn()
		return
	if event is InputEventKey and event.pressed and (not event.echo or event.keycode in [KEY_LEFT,KEY_RIGHT,KEY_UP,KEY_DOWN]):
		if drone.joiner.active:
			drone.joiner.key(event.keycode)
			return
		if event.keycode==KEY_J:
			drone.joiner.begin()
			return
		if event.keycode==KEY_9:
			drone.toggle_more()
			return
		if drone.more.visible:
			if event.keycode==KEY_ESCAPE: drone.more.hide()
			return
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
				drone.frame_design()
				return
			KEY_HOME:
				drone.frame_design(true)
				return
			KEY_M:
				if merge_button.visible: merge_button.button_pressed = not merge_button.button_pressed
				return
			KEY_Q, KEY_E:
				drone.start_turn(event.keycode)
			KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6, KEY_7, KEY_8:
				if event.keycode-KEY_1!=plan.kind: preview(event.keycode-KEY_1,heading)
			KEY_ENTER, KEY_KP_ENTER:
				place_design()
				return

func remember(cells: PackedInt32Array):
	var y := PackedFloat32Array()
	var mask := PackedByteArray()
	for i in cells:
		y.append(heights[i])
		mask.append(packed[i])
	career.dirty = true
	history.append({"god":pause_menu.god_mode,"cells":cells,"y":y,"mask":mask,"scoops":scoops.duplicate(),
		"plan":plan,"passes":passes,"spare":spare_soil,"loose":loose.duplicate()})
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
				var last: Dictionary = history.back()
				last.cells.append(i)
				last.y.append(heights[i])
				last.mask.append(packed[i])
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
	remember(plan.cells.duplicate())
	var spill := collect_starting_pile() if passes==0 else PackedInt32Array()
	spare_soil = maxf(0,spare_soil+plan.shape(heights,JumpPlan.PASSES-passes))
	passes += 1
	swing_mode = 0
	sound.play_stroke(0)
	if passes==JumpPlan.PASSES:
		plan.finish(self)
	rebuild(plan.cells+spill)
	if passes==JumpPlan.PASSES:
		record_build()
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
			cooldown = stroke_time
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
	timber.equip(false)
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

func set_noclip(enabled: bool):
	noclip = enabled and flying
	if noclip: return
	# Surface safely if collisions are restored inside a hill or tree.
	feet = maxf(feet,elevation(eye.position))
	eye.position.y = feet+view_height
	while tree_contact(eye.position-Vector3.UP*view_height,0.25):
		feet += 0.5
		eye.position.y = feet+view_height

func set_flight(enabled: bool):
	jump_tap = 0
	if flying==enabled: return
	if noclip: set_noclip(false)
	flying = enabled
	grounded = false
	vertical_speed = 0
	bob_amplitude = 0
	controls.clear_latches()

func fly_player(direction: Vector3, dt: float):
	var climb := int(controls.held("Jump"))-int(controls.held("Crouch") or controls.held("Alt crouch"))
	var motion := (eye.basis*direction+Vector3.UP*climb).normalized()
	var delta := motion*minf(dt,0.1)*(24 if controls.active("Sprint") else 9)
	# Short steps prevent boosting through a thin trunk with collisions on.
	var steps := maxi(1,ceili(delta.length()/0.2))
	for i in steps:
		var point := eye.position+delta/steps
		point.x = clampf(point.x,1-EXTENT,EXTENT-1)
		point.z = clampf(point.z,1-EXTENT,EXTENT-1)
		if not noclip:
			point.y = maxf(point.y,elevation(point)+view_height)
			if tree_contact(point,0.25): break
		eye.position = point
	feet = eye.position.y-view_height

func move_player(dt: float, crouch: bool):
	var direction := Vector3(int(controls.held("Right"))-int(controls.held("Left")),0,int(controls.held("Back"))-int(controls.held("Forward")))
	if flying:
		fly_player(direction,dt)
		return
	var speed := 2.0 if crouch else (7.5 if controls.active("Sprint") else 4.0)
	var previous := eye.position
	eye.position += direction.normalized().rotated(Vector3.UP,eye.rotation.y)*dt*speed
	eye.position.x = clampf(eye.position.x,1-EXTENT,EXTENT-1)
	eye.position.z = clampf(eye.position.z,1-EXTENT,EXTENT-1)
	if tree_contact(eye.position-Vector3.UP*view_height,0.25): eye.position = previous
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

func start_ride(index: int, colours: Array, person := 0, fit := 1):
	removal.cancel()
	set_flight(false)
	park.cancel()
	var starting := not bike.visible
	var walking := get_viewport().get_camera_3d().transform
	timber.equip(false)
	controls.clear_latches()
	bike.mount(self,index,colours,person,fit)
	shovel.hide()
	worker.hide()
	wire.clear_surfaces()
	marker.clear_surfaces()
	guide.hide()
	alerts.hide()
	hints.position.y = 628
	hints.show()
	buffered = 0

	if starting and pause_menu.animate: view.begin(true,walking)

func stop_ride(animate := true):
	park.cancel()
	if not bike.visible: return
	if animate and pause_menu.animate and not bike.crashed:
		var walking := Transform3D(Basis.from_euler(Vector3(-0.36,bike.yaw,0)),bike.position)
		walking.origin.y = elevation(bike.position)+1.65
		if pause_menu.third_person.button_pressed:
			walking.origin += walking.basis*Vector3(0.65,0.34,2.85)
		view.begin(false,walking)
		return
	view.cancel()
	pause_menu.bike_active = false
	hints.position.y = 650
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
	view.refresh()
	if plan: plan.draw(self,wire)
	wait_release = true

func reset_map():
	removal.cancel()
	if course:
		career.clear_extras(map_id)
		career.park.grounds.erase(map_id)
	set_flight(false)
	if not switching and not course:
		park.reset_map()
		career.reset_map(map_id)
	if not course: park.prepare_area()
	stop_ride(false)
	timber.equip(false)
	timber.logs = 0
	decks.clear()
	decks.select_species(map_id)
	planks.clear()
	drone.wood.set_pressed_no_signal(false)
	clear_design()
	heights = course.built_heights.duplicate() if course else original.duplicate()
	timber.plant({})
	if course:
		packed = course.surface.duplicate()
		planks = course.deck.duplicate()
	else:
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
	drone.bend.set_value_no_signal(90)
	drone.pace.select(JumpPlan.Pace.FAST)
	for i in drone.knobs.size(): drone.knobs[i].set_value_no_signal(0 if i==4 else 100)
	eye.position = spawn_point()
	feet = elevation(eye.position)
	view_height = 1.65
	eye.position.y = feet+view_height
	eye.rotation = Vector3(-0.36,course.start_yaw if course else 0,0)
	vertical_speed = 0
	grounded = true
	worker.pose(self,0)
	update_pile()
	rebuild()
	notice = "Fresh dirt. The shovel forgives you."
	notice_time = 3

func spawn_point() -> Vector3:
	if course: return course.line(0)
	return Vector3(0,0,career.Check.START[Valley.area_index(map_id,career.stage)]+1.5)

func make_terrain():
	if map_id==BigAir.MAP:
		grade = 0
		course = BigAir.new()
		add_child(course)
		course.shape(self)
		return
	grade = Valley.BIOMES[map_id-5][0] if map_id>=5 else [0.072,0.106,0.39,0.39][map_id]
	var ripple := PackedFloat32Array()
	for x in N: ripple.append(0.18*sin((x-HALF+256)*0.055))
	heights.resize(N*N)
	var ridges := PackedFloat32Array()
	for x in N: ridges.append(sin((x-HALF)*STEP*0.14))
	for z in N:
		var across := cos((z-HALF+256)*0.045)
		var run := (z-HALF)*STEP
		var hillside := run*grade
		var ridge := 0.0
		if map_id==1:
			hillside += sin(run*0.135)*0.89
			ridge = 1.31*cos(run*0.11)
		if map_id==2:
			hillside += 1.4*sin(run*0.096)
			ridge = 0.58*sin(run*0.17)
		if map_id>=5:
			var relief: float = Valley.BIOMES[map_id-5][2]
			ridge = relief*cos(run*(0.046+map_id*0.004))
			hillside += sin(run*0.083+map_id)*relief*0.55
		for x in N:
			heights[z*N+x] = hillside+ripple[x]*across+ridges[x]*ridge

	if map_id==FlowLine.MAP:
		course = FlowLine.new()
		add_child(course)
		course.shape(self)

func switch_map(index: int):
	if not pause_menu.god_mode and not career.available(index): return
	if index<0 or index>=pause_menu.MAPS.size(): return
	removal.cancel()
	resort.media.frames.clear()
	park.cancel()
	park.message = ""
	park.result_card = {}
	set_flight(false)
	if index==map_id:
		if bike.visible:
			bike.yaw = course.start_yaw if course else 0
			bike.position = spawn_point()
			bike.reset_motion(self)
		else:
			eye.position = spawn_point()
			feet = elevation(eye.position)
			eye.position.y = feet+view_height
			eye.rotation = Vector3(-0.36,course.start_yaw if course else 0,0)
			vertical_speed = 0
			grounded = true
		return
	stop_ride(false)
	clear_design()
	if course:
		career.clear_extras(map_id)
		career.park.grounds.erase(map_id)
		course.free()
		course = null
	else:
		career.snapshot(self)
		parked[map_id] = {"heights":heights,"packed":packed,"logs":timber.logs,"felled":timber.felled,
			"boards":planks,"loose":loose,"scoops":scoops,"spare":spare_soil,"tiles":detailed.keys(),"history":history}
	career.dirty = true
	map_id = index
	pause_menu.current_map = index
	var saved: Dictionary = parked.get(index,{})
	parked.erase(index)
	heights = PackedFloat32Array()
	make_terrain()
	original = heights.duplicate()
	packed = PackedByteArray()
	packed.resize(N*N)
	planks = {}
	history = []
	loose = {}
	scoops = []
	if course:
		course.build(self)
		course.decorate(self)
	displayed_extent = EXTENT
	show_area()
	woodland.build(self,sun)
	meadows.clear()
	detailed.clear()
	switching = true
	reset_map()
	switching = false
	notice = "Welcome to "+pause_menu.MAPS[index]
	if course:
		pause_menu.bike_active = true
		start_ride(pause_menu.presets.selected,pause_menu.bike_colours(),pause_menu.rider_choice.selected,pause_menu.size_choice.selected)
		return
	if saved.is_empty():
		career.restore(self)
		return
	heights = saved.heights
	packed = saved.packed
	timber.logs = saved.logs
	timber.plant(saved.felled)
	planks = saved.boards
	loose = saved.loose
	history = saved.history
	scoops = saved.scoops
	spare_soil = saved.spare
	refresh_tiles(saved.tiles)
	notice = "Welcome back to "+pause_menu.MAPS[index]

func refresh_tiles(tiles: Array):
	decks.sync(self)
	grounds.refresh()
	if woodland.meadow: woodland.meadow.invalidate(tiles)
	for id in tiles:
		detailed[id] = true
		chunks[id].mesh = tile_mesh(id,true)
	feet = elevation(eye.position)
	eye.position.y = feet+view_height
	update_pile()

func tree_contact(p: Vector3, body_radius: float) -> bool:
	return timber.nearby(p,body_radius+0.25)>=0 or grounds.collision(p,body_radius)>=0

# Longitudinal / lateral friction multiplier and rolling drag in m/s².
func tyre_surface(p: Vector3) -> Vector2:
	var surface := base_surface(p)
	var wear := 0.0
	if resort.wear_drag>0:
		for area in resort.surfaces:
			if area[0].has_point(Vector2(p.x,p.z)):
				wear = area[1]
				break
	surface.x *= 1-resort.wet-wear*0.09
	surface.y += wear*0.22+resort.wet*0.25
	return surface

func on_berm(p: Vector3) -> bool:
	var x := clampi(roundi(p.x/STEP)+HALF,0,N-1)
	var z := clampi(roundi(p.z/STEP)+HALF,0,N-1)
	return packed[z*N+x]==JumpPlan.BANK_SURFACE

func base_surface(p: Vector3) -> Vector2:
	var x := clampi(roundi(p.x/STEP)+HALF,0,N-1)
	var z := clampi(roundi(p.z/STEP)+HALF,0,N-1)
	var i := z*N+x
	if packed[i]==2: return Vector2(0.96,0.095)
	if loose.has(i): return Vector2(0.63,0.58)
	if packed[i]==JumpPlan.BANK_SURFACE: return Vector2(1.34,0.13)
	if packed[i]==1:
		var drag := 0.13
		if map_id==BigAir.MAP: drag += course.run_in_drag(p,bike.speed)
		return Vector2(1.14,drag)
	if absf(heights[i]-original[i])>0.005: return Vector2(0.81,0.38)
	return Vector2(0.88,0.32)

func build_timber():
	if level()==0: return
	var cost := plan.log_cost()
	if pause_menu.god_mode: cost = 0
	if timber.logs<cost: return
	remember(plan.cells.duplicate())
	history.back().cost = cost
	history.back().plan = null
	timber.logs -= cost
	plan.finish(self,true)
	rebuild(plan.cells)
	record_build()
	clear_design()
	wait_release = true
	notice = decks.species+" build complete    •    "+("Unlimited logs" if pause_menu.god_mode else "%d logs left" % timber.logs)
	notice_time = 3

func record_build():
	plan.recipe[11] = int(history.back().has("cost"))
	var sandbox := course!=null or pause_menu.god_mode
	history.back().feature = career.complete(map_id,plan,sandbox)
	if plan.recipe[11]: decks.build(self,plan,history.back().feature)
	if plan.extend_from>=0 and plan.merge and not plan.recipe[11]:
		var joint := Join.make(self,plan.extend_from,history.back().feature)
		if not joint.is_empty(): Join.apply(self,joint)
	if sandbox: return
	resort.built(plan,history.back().has("cost"))
	career.save(self)

func show_area():
	for id in chunks.size():
		var cx := (id%TILES+0.5)*TILE*STEP-FULL_EXTENT
		var cz := (floori(float(id)/TILES)+0.5)*TILE*STEP-FULL_EXTENT
		chunks[id].visible = maxf(absf(cx),absf(cz))<EXTENT

func change_access(god: bool):
	if not god and career.available(map_id): park.prepare_area()
	if god: park.cancel()
	if not god: set_flight(false)
	if not god and not career.available(map_id): switch_map(0)
	if displayed_extent!=EXTENT:
		displayed_extent = EXTENT
		show_area()
		woodland.build(self,sun)
		timber.plant(timber.felled)
		bike.chase.environment = eye.environment
		var at := bike.position if bike.visible else eye.position
		if maxf(absf(at.x),absf(at.z))>EXTENT-1: switch_map(map_id)
	if plan and not god: clear_design()
	if level()==0:
		timber.equip(false)
		drone.wood.set_pressed_no_signal(false)
	refresh_tools()
	career.save(self)

func _exit_tree():
	if ready_to_save: career.save(self)
