extends Node3D

var debris := CPUParticles3D.new()

func _ready():
	var clay := StandardMaterial3D.new()
	clay.albedo_color = Color("935434")
	var clod := BoxMesh.new()
	clod.size = Vector3(0.048,0.032,0.042)
	clod.material = clay
	debris.mesh = clod
	debris.emitting = false
	debris.one_shot = true
	debris.amount = 18
	debris.explosiveness = 0.95
	debris.lifetime = 0.32
	debris.direction = Vector3.UP
	debris.spread = 58
	debris.gravity = Vector3(0,-12,0)
	debris.scale_amount_min = 0.35
	debris.scale_amount_max = 1.35
	debris.angular_velocity_min = -400
	debris.angular_velocity_max = 400
	add_child(debris)

func scatter(position_on_ground: Vector3, mode: int):
	debris.position = position_on_ground+Vector3.UP*0.035
	debris.initial_velocity_min = 0.55
	debris.initial_velocity_max = 2.1 if mode<0 else 1.25
	debris.restart()

func blade(shovel: Node3D):
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var metal := StandardMaterial3D.new()
	metal.vertex_color_use_as_albedo = true
	metal.cull_mode = BaseMaterial3D.CULL_DISABLED
	metal.metallic = 0.35
	metal.roughness = 0.52
	st.set_material(metal)
	# Curved pressed steel pan with turned-up edges and a polished bevel.
	for j in 6:
		for i in 12:
			var tint := Color("d0dadd") if j==5 or i==0 or i==11 else Color("65787c")
			st.set_color(tint)
			var a := blade_point(i,j)
			var b := blade_point(i+1,j)
			var c := blade_point(i,j+1)
			var d := blade_point(i+1,j+1)
			for v in [a,c,b,b,c,d]:
				st.add_vertex(v)
	st.generate_normals()
	var part := MeshInstance3D.new()
	part.mesh = st.commit()
	shovel.add_child(part)

func blade_point(i: int, j: int) -> Vector3:
	var x := (i-6)/6.0
	var t := j/6.0
	var width := 0.134-0.025*pow(1-t,3)
	return Vector3(x*width,-0.38-t*0.32+0.09*x*x*t*t,0.008-0.026*x*x-0.018*t*t)

# A hydraulic attachment replaces the first-person shovel. In shovel space
# -Y points down the boom and -Z points out of the bucket.
var bucket := Node3D.new()
var jaw := Node3D.new()

func plates(parent: Node3D, pos: Vector3, size: Vector3, paint: Color):
	var part := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	var mat := StandardMaterial3D.new()
	mat.albedo_color = paint
	mat.metallic = 0.34
	mat.roughness = 0.48
	box.material = mat
	part.mesh = box
	part.position = pos
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(part)

func make_bucket(shovel: Node3D):
	shovel.add_child(bucket)
	bucket.hide()
	var steel := Color("404a4c")
	var yellow := Color("f8a820")
	var edge := Color("a9b4b8")
	plates(bucket,Vector3(0,-0.04,0.025),Vector3(0.085,0.8,0.082),yellow)
	plates(bucket,Vector3(0,-0.02,-0.04),Vector3(0.055,0.43,0.065),steel)
	plates(bucket,Vector3(0,-0.29,-0.04),Vector3(0.032,0.2,0.032),edge)
	bucket.add_child(jaw)
	jaw.position = Vector3(0,-0.39,0)
	plates(jaw,Vector3(0,-0.16,0.03),Vector3(0.49,0.36,0.04),steel)
	plates(jaw,Vector3(0,-0.018,-0.045),Vector3(0.49,0.045,0.16),yellow)
	for sign_x in [-1,1]:
		plates(jaw,Vector3(0.235*sign_x,-0.15,-0.028),Vector3(0.027,0.31,0.15),yellow)
	for tooth in range(-3,4):
		plates(jaw,Vector3(tooth*0.073,-0.36,0.015),Vector3(0.048,0.09,0.037),edge)

func set_bucket(shovel: Node3D, pile: MeshInstance3D, enabled: bool, swing: float):
	if bucket.visible!=enabled:
		for part in shovel.get_children():
			if part!=pile: part.visible = (part==bucket)==enabled
	if enabled: jaw.rotation.x = swing*0.62
