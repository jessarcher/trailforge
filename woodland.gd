extends Node3D

# Reuse a handful of hand-shaped procedural conifers throughout the valley.
var rng := RandomNumberGenerator.new()
var surface := SurfaceTool.new()
var material := StandardMaterial3D.new()
var limit: float
const BigAir = preload("res://big_air.gd")
var summit := false
var bush := false
var grade := 0.072
var variants: Array[Mesh] = []

func build(world, sun: DirectionalLight3D):
	for child in get_children(): child.free()
	variants.clear()
	summit = world.map_id==BigAir.MAP
	bush = world.map_id in [1,6,9,11]
	grade = world.grade
	rng.seed = 4367+world.map_id
	limit = world.EXTENT
	material.vertex_color_use_as_albedo = true
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	var sky := ProceduralSkyMaterial.new()
	sky.sky_top_color = Color("3988b8")
	sky.sky_horizon_color = Color("f4dfbb")
	sky.sky_curve = 0.15
	sky.ground_horizon_color = sky.sky_horizon_color
	sky.ground_bottom_color = Color("857957")
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	env.sky.sky_material = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("d0e2ff")
	env.ambient_light_energy = 0.56
	env.fog_enabled = true
	env.fog_light_color = Color("c4d8df")
	env.fog_density = 0.0026
	env.fog_sky_affect = 0.18
	env.fog_sun_scatter = 0.15
	world.eye.environment = env
	sun.rotation_degrees = Vector3(-32,18,0)
	sun.light_color = Color("fff0ce")
	sun.light_energy = 0.91
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 55
	sun.shadow_bias = 0.22
	sun.shadow_normal_bias = 0.72
	if bush:
		sky.sky_top_color = Color("3279b3")
		sky.sky_horizon_color = Color("ffdfa7")
		env.fog_light_color = Color("e7c493")
		sun.light_color = Color("ffe2b2")
	if world.map_id>=5:
		var palette: Array = world.Valley.BIOMES[world.map_id-5]
		sky.sky_top_color = Color(palette[5])
		sky.sky_horizon_color = Color(palette[6])
		env.fog_light_color = sky.sky_horizon_color
		if world.map_id==7: env.fog_density = 0.012
	build_hills(world)
	for variant in 6:
		var pine := gum(variant) if bush else evergreen(variant)
		variants.append(pine)
		for side in 4:
			var poses: Array[Transform3D] = []
			for j in 48:
				var p := Vector3(rng.randf_range(-limit-10,limit+10),0,limit+rng.randf_range(0.9,29))
				p = p.rotated(Vector3.UP,side*PI/2)
				p.y = land(p.x,p.z)-0.38
				var scale_y := rng.randf_range(0.65,1.44)
				var width := scale_y*rng.randf_range(0.72,1.25)
				var basis_x := Basis(Vector3.UP,rng.randf_range(0,TAU)).scaled(Vector3(width,scale_y,width))
				poses.append(Transform3D(basis_x,p))
			scatter(pine,poses)
	undergrowth()

func scatter(mesh: Mesh, poses: Array[Transform3D]):
	var group := MultiMeshInstance3D.new()
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.mesh = mesh
	batch.instance_count = poses.size()
	for i in poses.size():
		batch.set_instance_transform(i,poses[i])
	group.multimesh = batch
	add_child(group)

func begin():
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_material(material)

func facet(a: Vector3,b: Vector3,c: Vector3, tint: Color, out: Vector3):
	var n := (c-a).cross(b-a).normalized()
	if n.length_squared()<0.1: return
	var reverse := n.dot(out)<0
	surface.set_normal(-n if reverse else n)
	surface.set_color(tint)
	surface.add_vertex(a)
	surface.add_vertex(c if reverse else b)
	surface.add_vertex(b if reverse else c)

func radial(angle: float) -> Vector3:
	return Vector3(cos(angle),0,sin(angle))

func evergreen(variant: int) -> ArrayMesh:
	begin()
	var h := rng.randf_range(8.5,13.0)
	var spread := h*rng.randf_range(0.14,0.22)
	var leaf: Color = [Color("356548"),Color("245342"),Color("426748"),Color("2c594c"),Color("466d48"),Color("306043")][variant]
	var lean := radial(variant)*rng.randf_range(0.05,0.48)
	for i in 9:
		var a := radial(i*TAU/9)
		var b := radial((i+1)*TAU/9)
		var bark := Color("644535").darkened(rng.randf_range(0,0.32))
		facet(a*0.23,b*0.23,Vector3.UP*h+lean,bark,a)
		facet(a*0.55,b*0.21,Vector3.UP*1.2+a*0.12,bark,a)
	# Staggered branch whorls with drooping boughs and lifted tips.
	for row in 11:
		var f := row/11.0
		var y := h*(0.18+0.78*f)
		var hub := Vector3.UP*y+lean*(y/h)
		var r := spread*pow(1-f,0.72)
		var count := 10-floori(row*0.5)
		for j in count:
			var angle := TAU*j/count+row*2.4+rng.randf_range(-0.13,0.13)
			var ray := radial(angle)
			var lateral := ray.cross(Vector3.UP)
			var span := r*rng.randf_range(0.68,1.12)
			var shoulder := hub+ray*span*0.54
			var left := shoulder-lateral*span*0.37
			var right := shoulder+lateral*span*0.37
			var crest := hub+Vector3.UP*minf(h-y,h*0.18)
			var spine := shoulder+Vector3.UP*span*0.24
			var tip := hub+ray*span-Vector3.UP*span*rng.randf_range(0.05,0.36)
			var tint := leaf.lightened(0.085*f).darkened(rng.randf_range(0,0.2))
			for flank in [left,right]:
				facet(crest,flank,spine,tint,ray+Vector3.UP)
				facet(spine,flank,tip,tint.lightened(0.035),Vector3.UP)
				facet(hub,flank,tip,tint.darkened(0.3),Vector3.DOWN)
				var tuft: Vector3 = flank.lerp(tip,0.5)+ray*span*0.16-Vector3.UP*span*0.12
				facet(spine,flank,tuft,tint,Vector3.UP)
			facet(hub,crest,left,tint.darkened(0.2),-lateral)
			facet(hub,crest,right,tint.darkened(0.2),lateral)
	return surface.commit()

func land(x: float,z: float) -> float:
	var edge := maxf(absf(x),absf(z))-limit
	var slope := BigAir.ground((176-x-z)*0.70710678118) if summit else z*grade
	var hill := (sin(x*0.27)+cos(z*0.32))*0.85+sin((z+x)*0.13)
	return slope+smoothstep(0,10,edge)*hill+maxf(0,edge)*0.11

func build_hills(world):
	begin()
	# Match the edge of the editable grid to the surrounding forest floor.
	for side in 4:
		var outward := Vector3.FORWARD.rotated(Vector3.UP,side*PI/2)
		var tangent := outward.cross(Vector3.UP)
		var last := PackedVector3Array()
		for row in 16:
			var band := PackedVector3Array()
			for i in world.N:
				var p: Vector3 = (outward+tangent*(2.0*i/(world.N-1)-1))*(limit+row*2.5)
				p.y = world.elevation(p,world.original) if row==0 else land(p.x,p.z)
				band.append(p)
				if row>0 and i>0:
					var green := Color("a48346" if bush else "64773b").darkened(rng.randf_range(0,0.12))
					facet(last[i-1],last[i],p,green,Vector3.UP)
					facet(last[i-1],p,band[i-1],green,Vector3.UP)
			last = band
	# Alpine ridges beyond the trees.
	for layer in 2:
		var previous := PackedVector3Array()
		for row in 9:
			var ring := PackedVector3Array()
			for j in 144:
				var a := TAU*j/144
				var radius := limit*1.43+layer*50+row*7.0
				var p := radial(a)*radius
				var peak := 48+layer*22+19*sin(a*7+layer)+12*sin(a*15)+8*cos(a*32)
				p.y = lerpf(-18,peak*(0.26 if bush else 1.0),row/8.0)+p.z*grade+rng.randf_range(-2.5,2.5)
				ring.append(p)
			if row>0:
				for j in ring.size():
					var color := Color("486555") if row<5 else Color("757e82")
					if not bush and ring[j].y-ring[j].z*grade>44+layer*9: color = Color("a6bac7")
					facet(previous[j-1],previous[j],ring[j],color,Vector3.UP)
					facet(previous[j-1],ring[j],ring[j-1],color,Vector3.UP)
			previous = ring
	var hills := MeshInstance3D.new()
	hills.mesh = surface.commit()
	hills.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(hills)

func undergrowth():
	begin()
	for j in 6200:
		var pos := Vector3(rng.randf_range(-limit,limit),0,limit+rng.randf_range(0.6,12)).rotated(Vector3.UP,(j%4)*PI/2)
		if maxf(absf(pos.x),absf(pos.z))<limit+0.3: continue
		pos.y = land(pos.x,pos.z)-0.12
		var radius := rng.randf_range(0.2,0.85)
		var stone := j%9==0
		var color := Color("807866") if stone else Color("819343").darkened(rng.randf_range(0,0.42))
		for i in 7:
			var a := radial(i*TAU/7)
			var b := radial((i+1)*TAU/7)
			var tip := Vector3.UP*rng.randf_range(0.55,1.1)+a
			if stone: tip = Vector3.UP*0.78
			facet(pos+a*radius*0.65,pos+b*radius*0.65,pos+tip*radius,color,Vector3.UP)
	var thicket := MeshInstance3D.new()
	thicket.mesh = surface.commit()
	add_child(thicket)

# Pale, crooked trunks with branching crowns of blue-green foliage.
func limb(a: Vector3,b: Vector3,base: float,tip: float):
	var up := (b-a).normalized()
	var x := up.cross(Vector3.FORWARD).normalized()
	var y := up.cross(x)
	for k in 7:
		var angle := k*TAU/7
		var left := x*cos(angle)+y*sin(angle)
		var right := left.rotated(up,TAU/7)
		var bark := Color("d9c7a5").darkened(rng.randf_range(0,0.24))
		facet(a+left*base,a+right*base,b+left*tip,bark,left)
		facet(b+right*tip,b+left*tip,a+right*base,bark,right)

func leaves(p: Vector3, width: float, tint: Color):
	var ring := PackedVector3Array()
	for j in 9:
		ring.append(p+(radial(j*TAU/9)*rng.randf_range(0.72,1.2)+Vector3.UP*rng.randf_range(-0.28,0.17))*width)
	for j in 9:
		var shade := tint.darkened(rng.randf_range(0,0.17))
		facet(ring[j-1],ring[j],p+Vector3.UP*width*0.58,shade,Vector3.UP)
		facet(ring[j-1],ring[j],p-Vector3.UP*width*0.53,shade.darkened(0.18),Vector3.DOWN)

func gum(variant: int) -> Mesh:
	begin()
	var tint: Color = [Color("64774a"),Color("637c60"),Color("54745c")][variant%3]
	var elbow := Vector3(0.15,2.4,0.06)
	var fork := elbow+Vector3(rng.randf_range(-0.72,0.42),2.1,0.15)
	limb(Vector3.DOWN*0.55,elbow,0.32,0.21)
	limb(elbow,fork,0.21,0.17)
	for j in 6:
		var direction := radial(j*2.4)
		var start := elbow if j==0 else fork
		var branch := start+direction*rng.randf_range(0.7,1.6)+Vector3.UP*rng.randf_range(0.5,2.9)
		limb(start,branch,0.135,0.08)
		for k in 3:
			var tip := branch+direction.rotated(Vector3.UP,k-1)*1.35+Vector3.UP*rng.randf_range(1.0,2.6)
			limb(branch,tip,0.073,0.02)
			leaves(tip,rng.randf_range(1.1,1.85),tint.lightened(rng.randf_range(0,0.18)))
			leaves(tip+direction*0.84-Vector3.UP*0.73,0.87,tint)
	return surface.commit()
