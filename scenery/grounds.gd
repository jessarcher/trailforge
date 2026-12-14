extends Node3D

# One permanent ID per outcrop, independent of tree felling, unlocked area
# and the order in which the player visits maps. Colours follow map order.
const ROCK := [
	["Granite","83817a","bcc2bd"],["Sandstone","ad7144","f0c387"],["Basalt","434a52","8893a0"],
	["Slate","656a74","a7b5bf"],["Gneiss","6b707a","d1d6da"],["Shale","4e4640","94826d"],
	["Red sandstone","a24c24","eb9556"],["Schist","525c5b","93a58d"],["Granite","87817b","b1aea6"],
	["Mossy basalt","313b34","668245"],["Frosted granite","64778e","eff6ff"],["Ironstone","783c27","bc6b40"],
	["Bluestone","495162","878fa2"],["Quartzite","777576","d4cdd1"]]
const Equipment = preload("res://equipment.gd")
var world
var rocks := {}
var bins := {}
var damage := {}
var cut := {}
var broken := {}
var mineral := ""
var mask := Image.create(512,512,false,Image.FORMAT_L8)
var texture: ImageTexture
var chips := CPUParticles3D.new()
var rng := RandomNumberGenerator.new()
var stone := StandardMaterial3D.new()
var aimed := -1
var obstruction := false

func setup(game):
	world = game
	texture = ImageTexture.create_from_image(mask)
	game.chunks[0].material_override.set_shader_parameter("cut_map",texture)
	stone.vertex_color_use_as_albedo = true
	stone.cull_mode = BaseMaterial3D.CULL_DISABLED
	chips.one_shot = true
	chips.emitting = false
	chips.lifetime = 0.46
	chips.amount = 22
	chips.explosiveness = 0.95
	chips.gravity = Vector3.DOWN*11
	chips.direction = Vector3.UP
	chips.spread = 64
	chips.initial_velocity_min = 1.2
	chips.initial_velocity_max = 3.6
	chips.angular_velocity_max = 480
	chips.scale_amount_min = 0.034
	chips.scale_amount_max = 0.12
	add_child(chips)

func outcrop(base: Color,top: Color) -> Mesh:
	var mesh := SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	mesh.set_material(stone)
	var lower := PackedVector3Array()
	for tier in 4:
		var ring := PackedVector3Array()
		for j in 8:
			var r: float = [0.96,1.,0.74,0.38][tier]*rng.randf_range(0.83,1.11)
			var y: float = [-0.46,0.17,0.63,0.84][tier]+rng.randf_range(-0.09,0.09)
			var a := j*TAU/8+tier*0.11
			ring.append(Vector3(cos(a)*r+0.1*y,y,sin(a)*r*0.89))
		for j in 8:
			if tier>0:
				mesh.set_color(base.lerp(top,0.17*(tier-1)+rng.randf_range(0.,0.25)))
				for v in [lower[j-1],lower[j],ring[j],lower[j-1],ring[j],ring[j-1]]: mesh.add_vertex(v)
			if tier==3:
				mesh.set_color(top.darkened(rng.randf_range(0.,0.16)))
				for v in [ring[j-1],ring[j],Vector3(0,0.93,0)]: mesh.add_vertex(v)
		lower = ring
	mesh.generate_normals()
	return mesh.commit()

func reset():
	for node in rocks.values(): node.free()
	rocks.clear()
	bins.clear()
	damage.clear()
	chips.emitting = false
	aimed = -1
	var map: int = world.map_id
	var state: Dictionary = world.career.park.grounds.get(map,{})
	broken = state.get("broken",{})
	cut = state.get("cut",{})
	mask.fill(Color.BLACK)
	for key in cut: mask.set_pixelv(key,Color.WHITE)
	texture.update(mask)
	var palette: Array = ROCK[map]
	mineral = palette[0]
	stone.roughness = 0.44 if map==9 else 0.89
	rng.seed = 3547+map
	var forms := []
	for j in 5: forms.append(outcrop(Color(palette[1]),Color(palette[2])))
	chips.mesh = forms[0]
	for id in 198:
		var at := Vector3(rng.randf_range(-125,125),0,rng.randf_range(-125,125))
		var radius := rng.randf_range(0.43,1.09)
		var angle := rng.randf()*TAU
		if maxf(absf(at.x),absf(at.z))>world.EXTENT-2: continue
		if world.course:
			if absf(world.course.locate(at).y)<10: continue
		elif absf(at.x)<22: continue
		if world.timber.nearby(at,radius+0.65,true)>=0: continue
		if collision(at,1.5,true)>=0: continue
		var node := MeshInstance3D.new()
		node.mesh = forms[id%forms.size()]
		node.position = at
		node.scale = Vector3.ONE*radius
		node.rotation.y = angle
		add_child(node)
		rocks[id] = node
		var bin := cell(at)
		if not bins.has(bin): bins[bin] = []
		bins[bin].append(id)
		# Keep broken rocks in the spacing pass so smaller rocks cannot respawn in their place.
		if broken.has(id): node.hide()
		else: settle(node)

func cell(at: Vector3) -> Vector2i:
	return Vector2i(floori(at.x/5),floori(at.z/5))

func settle(node: Node3D):
	var p := node.position
	node.position.y = world.elevation(p)-0.055
	# Keep older trails clear when upgrading an existing save.
	for j in 9:
		var test := p if j==8 else p+Vector3.RIGHT.rotated(Vector3.UP,j*PI/4)*node.scale.x
		if world.packed[world.removal.index_at(test)]:
			node.hide()
			return
	node.show()

func refresh(tiles = null):
	for id in rocks:
		if broken.has(id): continue
		var node: Node3D = rocks[id]
		if tiles!=null:
			var tile := Vector2i((Vector2(node.position.x,node.position.z)+Vector2.ONE*world.FULL_EXTENT)/(world.STEP*world.TILE))
			if not tiles.has(tile.y*world.TILES+tile.x): continue
		settle(node)

func collision(p: Vector3,radius: float,placing := false) -> int:
	if not world.course and absf(p.x)<20: return -1
	var bin := cell(p)
	for z in range(bin.y-1,bin.y+2):
		for x in range(bin.x-1,bin.x+2):
			var key := Vector2i(x,z)
			if not bins.has(key): continue
			for id in bins[key]:
				var node: Node3D = rocks[id]
				if not placing and not node.visible: continue
				var offset := p-node.position
				var r := node.scale.x
				if not placing and (offset.y>r*0.93+radius or offset.y< -radius): continue
				if offset.x*offset.x+offset.z*offset.z<pow(r*0.89+radius,2): return id
	return -1

func obstructs(plan) -> bool:
	obstruction = false
	for node in rocks.values():
		if node.visible and plan.contains(node.position):
			obstruction = true
			break
	return obstruction

func aim() -> int:
	for step in range(1,40):
		var p: Vector3 = world.eye.position-world.eye.basis.z*(step*0.1)
		if p.y<world.elevation(p)-0.06: break
		var id := collision(p,0.06)
		if id>=0: return id
	return -1

func remember():
	world.career.park.grounds[world.map_id] = {"broken":broken,"cut":cut}
	world.career.dirty = true

func strike(id: int,tier: int):
	if not rocks.has(id) or broken.has(id): return
	var node: Node3D = rocks[id]
	damage[id] = damage.get(id,0)+1
	var done: bool = damage[id]>=Equipment.ROCK_HITS[tier]
	chips.position = node.position+Vector3.UP*node.scale.x*0.69
	chips.restart()
	world.sound.play_tool("break" if done else "pick")
	if done:
		broken[id] = true
		node.hide()
		remember()
		world.notice = mineral+" cleared"
		world.notice_time = 1.1

func grass_cell(p: Vector3) -> Vector2i:
	return Vector2i(floori(p.x*2)+256,floori(p.z*2)+256)

func mow(p: Vector3,radius: float):
	var centre := grass_cell(p)
	var reach := ceili(radius*2)
	var dirty := {}
	for z in range(maxi(0,centre.y-reach),mini(512,centre.y+reach+1)):
		for x in range(maxi(0,centre.x-reach),mini(512,centre.x+reach+1)):
			var key := Vector2i(x,z)
			if cut.has(key) or Vector2(x*0.5-127.75-p.x,z*0.5-127.75-p.z).length_squared()>radius*radius: continue
			cut[key] = true
			mask.set_pixelv(key,Color.WHITE)
			dirty[(z>>4)*world.TILES+(x>>4)] = true
	if dirty.is_empty(): return
	texture.update(mask)
	if world.woodland.meadow: world.woodland.meadow.invalidate(dirty)
	world.sound.play_tool("cut")
	remember()
