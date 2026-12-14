extends Node3D

const SignText = preload("res://sign_text.gd")
const Season = preload("res://season.gd")
const Bike = preload("res://bike_model.gd")
const MINT := Color("58efc1")
const GOLD := Color("ffc455")
const INK := Color("113b37")
var ghost: Node3D
var model: Bike
var cursor := 0
var gates: Array[Node3D] = []

func clear():
	for part in get_children(): part.free()
	gates.clear()
	ghost = null
	cursor = 0

func post(parent, at: Vector3, size: Vector3, tint: Color):
	var mesh := MeshInstance3D.new()
	var cube := BoxMesh.new()
	cube.size = size
	var mat := StandardMaterial3D.new()
	mat.albedo_color = tint
	cube.material = mat
	mesh.mesh = cube
	parent.add_child(mesh)
	mesh.position = at

func gate(world, at: Vector3, direction: Vector3, caption: String, finish: bool, chapter := -1):
	var arch := Node3D.new()
	add_child(arch)
	gates.append(arch)
	arch.position = Vector3(at.x,world.elevation(at),at.z)
	arch.rotation.y = atan2(-direction.x,-direction.z)
	var colour := GOLD if finish else MINT
	if chapter>=0:
		var accent: Color = [MINT,Color("ff8460"),GOLD,Color("c3a5ff")][chapter]
		if not finish: colour = accent
		for side in [-1,1]:
			if chapter==2:
				var tx: float = side*Season.CENTRE
				var ty: float = world.elevation(arch.to_global(Vector3(tx,0,0)))-arch.position.y
				post(arch,Vector3(tx,ty+0.38,0),Vector3(0.045,0.88,0.045),INK)
				post(arch,Vector3(tx+side*0.16,ty+0.7,0),Vector3(0.36,0.24,0.045),GOLD)
			if finish:
				# Chequered posts and club bunting flank the finish lane.
				for n in 8:
					post(arch,Vector3(side*3.2,1+n*0.4,0),Vector3(0.32,0.4,0.31),Color.WHITE if n%2 else INK)
				post(arch,Vector3(side*5.7,3.45,0),Vector3(5,0.05,0.05),INK)
				post(arch,Vector3(side*8.2,1.25,0),Vector3(0.08,4.6,0.08),INK)
				for j in 8:
					var flag := Vector3(side*(3.66+0.58*j),3.26,0)
					post(arch,flag,Vector3(0.34,0.34,0.04),accent if j%2 else Color.WHITE)
					arch.get_child(-1).rotation.z = PI/4
	for sign_x in [-1,1]:
		var x: float = 3.2*sign_x
		var base_y: float = world.elevation(arch.to_global(Vector3(x,0,0)))-arch.position.y
		post(arch,Vector3(x,base_y+1,0),Vector3(0.09,2.3,0.09),INK)
		post(arch,Vector3(x,base_y+1.9,0),Vector3(0.17,0.71,0.17),colour)
		post(arch,Vector3(x,base_y+1.7,0),Vector3(0.18,0.11,0.18),INK)
		if finish:
			post(arch,Vector3(x,2.9,0),Vector3(0.12,3,0.12),INK)
	if finish:
		post(arch,Vector3(0,4.25,0),Vector3(6.6,0.85,0.2),INK)
		post(arch,Vector3(0,4.69,0),Vector3(6.6,0.09,0.23),GOLD)
		SignText.line_on_board(arch,Vector3.UP*4.25,0.2,6.1,caption,colour,0.56)
	else:
		var label := Label3D.new()
		label.text = caption
		label.font_size = 46
		label.outline_size = 9
		label.modulate = colour
		label.pixel_size = 0.012
		label.position = Vector3(0,3.2,0.13)
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		arch.add_child(label)
	arch.hide()

func mark(index: int):
	for i in gates.size(): gates[i].visible = i==index or i==index+1

func create_ghost(index: int, person: int, fit: int):
	ghost = Node3D.new()
	add_child(ghost)
	model = Bike.new()
	ghost.add_child(model)
	model.configure(index,[MINT,INK,MINT,MINT,MINT],person,fit)
	var glass := StandardMaterial3D.new()
	glass.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.albedo_color = Color(MINT,0.19)
	for mesh in model.find_children("*","GeometryInstance3D",true,false):
		mesh.material_override = glass
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for label in model.model_labels: label.hide()
	ghost.hide()

func replay(trace: Dictionary, time: float, player: Vector3):
	if not ghost: return
	while cursor+1<trace.times.size() and trace.times[cursor+1]<time: cursor += 1
	if cursor+1>=trace.times.size():
		ghost.hide()
		return
	var t := inverse_lerp(trace.times[cursor],trace.times[cursor+1],time)
	var a: Transform3D = trace.poses[cursor]
	ghost.transform = a.interpolate_with(trace.poses[cursor+1],t)
	# Hide the ghost when the two riders overlap.
	ghost.visible = ghost.position.distance_to(player)>0.95
	model.pose(0,0,time*6,0)
	for wheel in model.wheel_spin: wheel.rotation.x = -time*24
