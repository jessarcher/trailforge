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
