extends Node3D

# Reuse a handful of hand-shaped procedural conifers throughout the valley.
const Meadow = preload("res://scenery/meadow.gd")
var meadow: Meadow
var rng := RandomNumberGenerator.new()
var surface := SurfaceTool.new()
var material := StandardMaterial3D.new()
var canopy := ShaderMaterial.new()
var field := NoiseTexture2D.new()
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
	# Share the seamless fractal field between the weather and the ridges.
	if not field.noise:
		var noise := FastNoiseLite.new()
		noise.frequency = 0.013
		noise.fractal_octaves = 6
		field.noise = noise
		field.seamless = true
		field.generate_mipmaps = true
		canopy.shader = preload("res://scenery/forest.gdshader")
		canopy.set_shader_parameter("grain",field)
	var sky := ShaderMaterial.new()
	sky.shader = preload("res://scenery/valley_sky.gdshader")
	sky.set_shader_parameter("vapour",field)
	var horizon := Color("ffebce")
	var top := Color("2168ad")
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	env.sky.radiance_size = Sky.RADIANCE_SIZE_64
	env.sky.sky_material = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("bfd8fa")
	env.ambient_light_energy = 0.49
	env.fog_enabled = true
	env.fog_light_color = Color("93b5cf")
	env.fog_density = 0.0026
	env.fog_sky_affect = 0.07
	env.fog_sun_scatter = 0.04
	world.eye.environment = env
	sun.rotation_degrees = Vector3(-32,52,0)
	sun.light_color = Color("fff0ce")
	sun.light_energy = 0.91
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 55
	sun.shadow_bias = 0.22
	sun.shadow_normal_bias = 0.72
	if bush:
		top = Color("3279b3")
		horizon = Color("ffdfa7")
		env.fog_light_color = Color("e7c493")
		sun.light_color = Color("ffe2b2")
	if world.map_id>=5:
		var palette: Array = world.Valley.BIOMES[world.map_id-5]
		top = Color(palette[5])
		horizon = Color(palette[6])
		env.fog_light_color = horizon.lerp(top,0.42)
		if world.map_id==7: env.fog_density = 0.012
	sky.set_shader_parameter("zenith",top)
	sky.set_shader_parameter("horizon",horizon)
	world.get_world_3d().environment = env
	build_hills(world,field)
	for variant in 6:
		var pine := rainforest(variant) if world.map_id==9 else (gum(variant) if bush else evergreen(variant))
		pine.surface_set_material(0,canopy)
		variants.append(pine)
		for side in 4:
			var poses: Array[Transform3D] = []
			for j in 48:
				var p := Vector3(lerpf(-limit-10,limit+10,(j+rng.randf())/48.0),0,limit+rng.randf_range(0.9,29))
				p = p.rotated(Vector3.UP,side*PI/2)
				p.y = land(p.x,p.z)-0.38
				var scale_y := rng.randf_range(0.65,1.44)
				var width := scale_y*rng.randf_range(0.72,1.25)
				var basis_x := Basis(Vector3.UP,rng.randf_range(0,TAU)).scaled(Vector3(width,scale_y,width))
				poses.append(Transform3D(basis_x,p))
				if poses.size()==12:
					scatter(pine,poses)
					poses.clear()
	undergrowth()
	if DisplayServer.get_name()!="headless":
		meadow = Meadow.new()
		add_child(meadow)
		meadow.setup(world)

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
			var tint := leaf.darkened(0.19).lightened(0.055*f).darkened(rng.randf_range(0,0.2))
			for flank in [left,right]:
				facet(crest,flank,spine,tint,ray+Vector3.UP)
				facet(spine,flank,tip,tint.lightened(0.018),Vector3.UP)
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

func build_hills(world,field: NoiseTexture2D):
	begin()
	# Match the edge of the editable grid to the surrounding forest floor.
	for side in 4:
		var outward := Vector3.FORWARD.rotated(Vector3.UP,side*PI/2)
		var tangent := outward.cross(Vector3.UP)
		var last := PackedVector3Array()
		for row in 16:
			var band := PackedVector3Array()
			for i in range(0,world.N,8):
				var p: Vector3 = (outward+tangent*(2.0*i/(world.N-1)-1))*(limit+row*2.5)
				p.y = world.elevation(p,world.original) if row==0 else land(p.x,p.z)
				band.append(p)
				if row>0 and i>0:
					var green := Color("93703f" if bush else "475d32").darkened(rng.randf_range(0,0.12))
					facet(last[band.size()-2],last[band.size()-1],p,green,Vector3.UP)
					facet(last[band.size()-2],p,band[band.size()-2],green,Vector3.UP)
			last = band
	var mesh := surface.commit()
	var stone := ShaderMaterial.new()
	stone.shader = preload("res://scenery/ridgeline.gdshader")
	stone.set_shader_parameter("stone",field)
	stone.set_shader_parameter("arid",bush)
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_material(stone)
	# A low foothill range, then glacial peaks. Follow the valley grade
	# without extending steep downhill runs into the distant sky.
	var rock := FastNoiseLite.new()
	rock.frequency = 0.032
	rock.fractal_octaves = 5
	for layer in 2:
		var previous := PackedVector3Array()
		var levels := PackedFloat32Array()
		for row in 22:
			var ring := PackedVector3Array()
			var heights := PackedFloat32Array()
			var t := row/21.0
			for j in 512:
				var a := TAU*j/512
				var radius := limit*1.42+layer*61+t*(58+11*sin(a*7)+9*cos(a*13))
				var p := radial(a)*radius
				var crest := absf(sin(a*5.0+layer)+0.57*sin(a*13)+0.19*cos(a*31))
				var peak := (24+13*crest) if layer==0 else (54+32*crest)
				var ridge := 1-absf(rock.get_noise_2d(p.x,p.z))
				var h := lerpf(-17,peak,t)+(ridge-0.63)*t*(16+layer*24)
				p.y = h*(0.53 if bush else 1.0)+clampf(p.z,-limit,limit)*grade
				ring.append(p)
				heights.append(clampf(h/89,0,1))
			if row>0:
				for j in ring.size():
					slope_face(previous[j-1],previous[j],ring[j],levels[j-1],levels[j],heights[j])
					slope_face(previous[j-1],ring[j],ring[j-1],levels[j-1],heights[j],heights[j-1])
			previous = ring
			levels = heights
	var hills := MeshInstance3D.new()
	hills.mesh = surface.commit(mesh)
	hills.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(hills)

func slope_face(a: Vector3,b: Vector3,c: Vector3,x: float,y: float,z: float):
	var normal := (c-a).cross(b-a).normalized()
	if normal.y<0: normal = -normal
	surface.set_normal(normal)
	surface.set_color(Color(x,0,0))
	surface.add_vertex(a)
	surface.set_color(Color(y,0,0))
	surface.add_vertex(b)
	surface.set_color(Color(z,0,0))
	surface.add_vertex(c)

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
		var bark := Color("4b4130" if get_parent().map_id==9 else "f2debf").darkened(rng.randf_range(0,0.24))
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

# Rainforest trees have spreading buttresses, layered crowns and hanging
# climbers. Each mesh is also the one that falls when the trunk is cut.
func rainforest(variant: int) -> Mesh:
	begin()
	var top := Vector3(rng.randf_range(-1,1),rng.randf_range(8,14),rng.randf_range(-1,1))
	var elbow := top*0.45+radial(variant)*0.6
	var green: Color = [Color("235533"),Color("356730"),Color("13523e")][variant%3]
	limb(Vector3.DOWN*0.6,elbow,0.39,0.24)
	limb(elbow,top,0.25,0.12)
	for i in 7:
		var ray := radial(i*2.4)
		var root := ray*rng.randf_range(0.78,1.48)-Vector3.UP*0.38
		for side in [-1,1]:
			facet(root,ray.rotated(Vector3.UP,side*0.6)*0.34-Vector3.UP*0.28,elbow*0.46,Color("403b22"),ray)
		var stem := elbow.lerp(top,i/8.0)
		var crown := stem+ray*rng.randf_range(2.3,4.2)+Vector3.UP*rng.randf_range(1.7,3.4)
		limb(stem,crown,0.16,0.046)
		leaves(crown,2.52,green)
		for n in 4:
			var edge := crown+radial(1.57*n+i)*1.89
			leaves(edge+Vector3.UP*rng.randf_range(-0.48,0.96),1.44,green.lightened(0.014*n))
			if n!=0: continue
			var last := edge
			for k in 7:
				var p := last+Vector3(0.12*sin(k),-0.55,0.15*cos(k))
				facet(last,last+Vector3.RIGHT*0.072,p,green,Vector3.UP)
				facet(p,p+Vector3.RIGHT*0.072,last+Vector3.RIGHT*0.072,green,Vector3.UP)
				facet(p,p+ray*0.13,last+ray*0.22,green.lightened(0.063),Vector3.UP)
				last = p
	leaves(top,2.67,green)
	return surface.commit()
