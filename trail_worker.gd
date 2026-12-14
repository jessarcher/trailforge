extends Node3D

const Model = preload("res://bike_model.gd")
const Racer = preload("res://racing/rider.gd")
const REST_HIP := Vector3(0,0.69,0.22)
var body: Model
var neck: MeshInstance3D
var phase := 0.0
var stride := 0.0
var external := false
var parts: Array[MeshInstance3D] = []
var spade: Node3D
var chopping: Node3D
var moving_parts := {}

# Share meshes and finishes with the camera tools. Copy the moving pieces
# into the hands so the first-person camera never casts a second shadow.
func copy_tool(source: Node3D) -> Node3D:
	var tool := source.duplicate(0) as Node3D
	body.add_child(tool)
	var copies := tool.find_children("*","Node3D",true,false)
	var originals := source.find_children("*","Node3D",true,false)
	for i in originals.size():
		var node: Node3D = originals[i]
		moving_parts[node] = copies[i]
		if node is MeshInstance3D: node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return tool

func fit_rider(world):
	var menu = world.pause_menu
	var person: int = menu.rider_choice.selected
	var fit: int = menu.size_choice.selected
	var colour: Color = menu.pickers[4].color
	var accent: Color = menu.pickers[1].color
	if body and body.rider_id==person:
		if body.jersey.albedo_color!=colour or body.trim.albedo_color!=accent:
			body.jersey.albedo_color = colour
			body.trim.albedo_color = accent
			for ink in body.prints:
				ink.set_shader_parameter("dye",colour)
				ink.set_shader_parameter("accent",accent)
	else:
		if body: body.free()
		body = Model.new()
		add_child(body)
		body.rider_id = person
		body.shoulder_width = 0.168 if person else 0.19
		body.jersey.albedo_color = colour
		body.trim.albedo_color = accent
		body.rubber.albedo_color = Color("171c20")
		body.rider = Node3D.new()
		body.add_child(body.rider)
		Racer.new().build(body,true)
		for rigid in [body.boots[0],body.boots[1],body.arms[3],body.arms[7]]:
			Model.Shape.batch(rigid)
		for j in 2: body.legs[j*3+2].hide()
		neck = body.tube(body,Vector3.ZERO,Vector3.UP,0.061,body.webbing)
		moving_parts.clear()
		spade = copy_tool(world.shovel)
		chopping = copy_tool(world.timber.axe)
		parts.assign(body.find_children("*","MeshInstance3D",true,false))
		update_shadows()
	body.fit = fit
	var heights: Array = Model.MINI_HEIGHTS if menu.presets.selected==4 else Model.HEIGHTS
	body.stature = heights[fit]/174.0
	body.scale = Vector3.ONE*body.stature

func set_external(enabled: bool):
	if enabled==external: return
	external = enabled
	update_shadows()

func update_shadows():
	# Use the live pose as the shadow caster in both views.
	for part in parts:
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if external else GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY

func pose(world,dt: float):
	fit_rider(world)
	var foot := Vector3(world.eye.position.x,world.feet,world.eye.position.z)
	var travel := Vector2(foot.x-position.x,foot.z-position.z).length()
	position = foot
	rotation.y = world.eye.rotation.y
	var crouch := clampf((1.65-world.view_height)/0.65,0,1)
	stride = move_toward(stride,1.0 if travel>0.0001 and world.grounded else 0.0,dt*9)
	phase += travel*PI/1.85
	var axe: bool = world.timber.equipped
	var swing := sin(PI*clampf(world.cooldown/world.stroke_time,0,1))
	if axe: swing = sin(PI*world.timber.swing/world.timber.swing_time)
	var hip := Vector3(0,0.86-0.39*crouch-0.035*swing,0.16*crouch)
	var lean := -0.14-0.79*crouch-0.14*swing
	var back := Basis(Vector3.RIGHT,lean-atan2(Racer.SHOULDER.z-REST_HIP.z,Racer.SHOULDER.y-REST_HIP.y))
	body.rider.transform = Transform3D(back,hip-back*REST_HIP)
	var inv := body.rider.transform.affine_inverse()
	var chest := body.rider.transform*Racer.SHOULDER
	body.head.position = chest+Vector3(0,0.209-0.041*crouch,-0.058-0.105*crouch)
	body.head.rotation.x = clampf(world.eye.rotation.x*0.44,-0.46,0.2)
	if body.braid: body.braid.rotation.z = sin(phase)*0.17*stride
	body.connect_points(neck,chest,body.head.position+Vector3(0,-0.03,0.034))
	var grip := chest+Vector3(0.19,-0.329,-0.105)
	var tip := grip+Vector3(-0.32,-0.35-swing*0.38,-1.03+swing*0.14)
	if world.timber.cutter.visible: tip = grip+Vector3(-0.31+0.38*swing,-0.91,-0.84)
	elif axe: tip = grip+Vector3(-0.31,0.48-swing*0.77,-0.58-swing*0.16)
	tip.y = maxf(0.08,tip.y)
	for j in 2:
		var s := j*2-1
		var step := s*sin(phase)*stride
		var shoe := Vector3(s*0.133,0.06+maxf(0,s*cos(phase))*0.16*stride,0.081*s+0.35*step-0.07)
		var ankle := shoe+Vector3(0,0.047,0.068)
		var thigh := hip+Vector3(0.091*s,-0.02,0)
		var knee := body.joint(thigh,ankle,Vector3(0.26*s,0,-1),0.393)
		body.connect_points(body.legs[j*3],inv*thigh,inv*knee)
		body.connect_points(body.legs[j*3+1],inv*knee,inv*ankle)
		body.pads[j].transform = inv*Transform3D(Basis.IDENTITY,knee)
		body.boots[j].transform = inv*Transform3D(Basis.IDENTITY,shoe)
		var shoulder := chest+Vector3.RIGHT*s*body.shoulder_width
		var hand := grip.lerp(tip,0.02 if j else 0.345)
		var elbow := body.joint(shoulder,hand,Vector3(0.82*s,-0.45,0.61),0.306)
		body.pose_arm(j,inv*shoulder,inv*elbow,inv*hand,inv.basis*Basis(Vector3.UP,1.29))
	spade.visible = not axe
	chopping.visible = axe
	for node in moving_parts:
		var copy: Node3D = moving_parts[node]
		copy.visible = node.visible
		if node==world.pile or node==world.tools.jaw or node==world.timber.rotor:
			copy.transform = node.transform
	var tool := chopping if axe else spade
	var up := (tip-grip).normalized()*(1 if axe else -1)
	var right := Vector3.RIGHT.slide(up).normalized()
	var handle := 0.31 if axe else 0.35
	var length := (0.99 if world.timber.cutter.visible else 0.59) if axe else 0.92
	var stretch := grip.distance_to(tip)/length
	var basis_tool := Basis(right,up*stretch,right.cross(up))
	tool.transform = Transform3D(basis_tool,grip+basis_tool.y*handle*(1 if axe else -1))
