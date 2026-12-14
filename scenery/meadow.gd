extends Node3D

# Keep the active ring aligned with the shovel tile boundaries. Rebuilding
# one patch (including after undo) must never reshuffle its neighbours.
var world
var patches := {}
var pending := {}
var centre := Vector2i(-100,-100)
var rng := RandomNumberGenerator.new()
var material := ShaderMaterial.new()
var blades: Array[Mesh] = []
var jungle := false

func setup(game):
	world = game
	jungle = world.map_id==9
	material.shader = preload("res://scenery/meadow.gdshader")
	rng.seed = 473
	var grass := Color("789540")
	if world.map_id==1: grass = Color("be944b")
	if world.map_id>=5: grass = Color(world.Valley.BIOMES[world.map_id-5][4])
	blades.append(tuft(grass,false))
	blades.append(tuft(grass,true))

func tint(mesh: SurfaceTool, color: Color):
	mesh.set_uv(Vector2(color.r,color.g))
	mesh.set_uv2(Vector2(color.b,0))

func tuft(base: Color, bloom: bool) -> Mesh:
	var mesh := SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	mesh.set_material(material)
	mesh.set_normal(Vector3.UP)
	for j in 14:
		var ray := Vector3.FORWARD.rotated(Vector3.UP,j*2.4)
		var root := ray*rng.randf_range(0.01,0.14)-Vector3.UP*0.023
		var width := ray.cross(Vector3.UP)*rng.randf_range(0.011,0.024)
		var tip := root+Vector3.UP*rng.randf_range(0.08,0.20)+ray*rng.randf_range(0.03,0.14)
		tint(mesh,base.darkened(0.54))
		mesh.add_vertex(root-width)
		mesh.add_vertex(root+width)
		tint(mesh,base.lightened(rng.randf_range(0.04,0.26)))
		mesh.add_vertex(tip)
	if bloom and jungle:
		# Folded lance-shaped leaves and a lighter midrib on each frond.
		for j in 11:
			var ray := Vector3.FORWARD.rotated(Vector3.UP,2.4*j)
			var root := Vector3.DOWN*0.035
			var reach := rng.randf_range(0.28,0.61)
			var tip := ray*reach+Vector3.UP*(0.57-reach*0.7)
			var spine := tip*0.49+Vector3.UP*0.23
			for side in [-1,1]:
				var elbow: Vector3 = spine+ray.cross(Vector3.UP)*0.061*side-Vector3.UP*0.049
				for end in [root,tip]:
					tint(mesh,Color("144930"))
					mesh.add_vertex(elbow)
					tint(mesh,Color("558932"))
					mesh.add_vertex(spine)
					tint(mesh,Color("86ad41") if end==tip else Color("0a301b"))
					mesh.add_vertex(end)
	elif bloom:
		for i in 3:
			var root := Vector3.RIGHT.rotated(Vector3.UP,i*2.1)*0.125
			var tip := root+Vector3.UP*rng.randf_range(0.18,0.30)
			tint(mesh,base)
			mesh.add_vertex(root-Vector3.RIGHT*0.006)
			mesh.add_vertex(root+Vector3.RIGHT*0.006)
			mesh.add_vertex(tip)
			for j in 5:
				tint(mesh,Color("ffb22e"))
				mesh.add_vertex(tip)
				tint(mesh,Color("fff6d5") if i else Color("ffca43"))
				for edge in [0,1]:
					mesh.add_vertex(tip+Vector3.UP*0.012+Vector3.RIGHT.rotated(Vector3.UP,(j+edge)*TAU/5)*0.027)
	return mesh.commit()

func invalidate(ids = null):
	for id in patches.keys() if ids==null else ids:
		if patches.has(id):
			patches[id].free()
			patches.erase(id)
			pending[id] = true

func _process(_dt):
	var cam := get_viewport().get_camera_3d()
	if not cam: return
	var at := cam.global_position
	var edge: float = world.STEP*world.TILE
	var tile := Vector2i(floori((at.x+world.FULL_EXTENT)/edge),floori((at.z+world.FULL_EXTENT)/edge))
	if tile!=centre:
		centre = tile
		var wanted := {}
		pending.clear()
		for r in 3:
			for z in range(-r,r+1):
				for x in range(-r,r+1):
					if maxi(absi(x),absi(z))!=r: continue
					var cell := tile+Vector2i(x,z)
					if cell.x<0 or cell.y<0 or cell.x>=world.TILES or cell.y>=world.TILES: continue
					var id: int = cell.y*world.TILES+cell.x
					if not world.chunks[id].visible: continue
					wanted[id] = true
					if not patches.has(id): pending[id] = true
		for id in patches.keys():
			if not wanted.has(id):
				patches[id].free()
				patches.erase(id)
	var budget := 9 if patches.is_empty() else 3
	for id in pending.keys():
		plant(id,edge)
		pending.erase(id)
		budget -= 1
		if budget==0: break

func plant(id: int, edge: float):
	var patch := Node3D.new()
	patches[id] = patch
	add_child(patch)
	var x0: float = (id%world.TILES)*edge-world.FULL_EXTENT
	var z0: float = floorf(float(id)/world.TILES)*edge-world.FULL_EXTENT
	var sparse: bool = world.map_id in [6,10,11,12]
	var n: int = world.N
	var heights: PackedFloat32Array = world.heights
	var original: PackedFloat32Array = world.original
	var packed: PackedByteArray = world.packed
	for layer in 2:
		if sparse and layer==1: continue
		rng.seed = 24353+id*7+layer
		var batch := MultiMesh.new()
		batch.transform_format = MultiMesh.TRANSFORM_3D
		batch.use_custom_data = true
		batch.mesh = blades[layer]
		batch.instance_count = (140 if sparse else 610) if layer==0 else (54 if jungle else 12)
		var count := 0
		for j in batch.instance_count:
			var p := Vector3(x0+rng.randf()*edge,0,z0+rng.randf()*edge)
			var spin := rng.randf()*TAU
			var tone := rng.randf()
			if world.grounds.cut.has(world.grounds.grass_cell(p)): continue
			var field: float = world.lawn.get_noise_2d(p.x*0.72,p.z*0.72)
			var size := clampf(0.77+0.5*field+tone*0.4,0.4,1.5)
			var i: int = roundi(p.x/world.STEP)+world.HALF+(roundi(p.z/world.STEP)+world.HALF)*n
			var reach := 4 if layer and jungle else 1
			if i<n*reach+reach or i>=n*(n-reach)-reach: continue
			var clear := true
			for offset in [0,reach,-reach,reach*n,-reach*n]:
				var k: int = i+offset
				if packed[k]!=0 or absf(heights[k]-original[k])>0.005:
					clear = false
					break
			if not clear: continue
			p.y = world.elevation(p)
			var axes := Basis(Vector3.UP,spin).scaled(Vector3(size,size*(1.32 if jungle else 1.0),size))
			batch.set_instance_transform(count,Transform3D(axes,p))
			batch.set_instance_custom_data(count,Color(tone,0,0))
			count += 1
		batch.visible_instance_count = count
		var group := MultiMeshInstance3D.new()
		group.multimesh = batch
		group.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		patch.add_child(group)
