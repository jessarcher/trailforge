extends Node3D

# The continuous wheel surface belongs to the physics grid. Render an
# independent, open trestle from the recipe, with no per-board colliders.
# Inventory is map-local. The same cut determines bark, board colour,
# framing and grain spacing, including after restoring a saved design.
const TIMBER := [
	["Alpine pine","e0aa6a","88502e",1.0],
	["White gum","f8d6a2","bd8655",0.74],
	["Douglas fir","d49055","8a4127",1.12],
	["Cedar","bf7141","703d2b",1.3],
	["Silver fir","f0c788","986440",0.94],
	["Redwood","bf6342","713323",1.27],
	["Ironbark","9d5735","623623",0.82],
	["Beech","ebb489","915441",1.38],
	["Pine","eabf75","a56936",1.04],
	["Dark oak","92613c","512f21",0.58],
	["Spruce","edd1a1","97775a",1.52],
	["Bloodwood","b25a36","713423",0.88],
	["Ash","d3b995","8d6c53",1.18],
	["Mountain larch","cc834b","743f24",1.1]]
var species := ""
var structures := {}
var material := ShaderMaterial.new()
var mesh := SurfaceTool.new()
var rng := RandomNumberGenerator.new()
var plank := Color("c88a52")
var beam := Color("83502d")
var grain_offset := 0.0

func setup(game):
	material.shader = preload("res://scenery/timber_deck.gdshader")
	select_species(game.map_id)
	material.set_shader_parameter("grain",game.chunks[0].material_override.get_shader_parameter("grain"))

func select_species(map: int):
	var local: Array = TIMBER[map]
	species = local[0]
	plank = Color(local[1])
	beam = Color(local[2])
	material.set_shader_parameter("spacing",local[3])

func clear():
	for node in structures.values(): node.free()
	structures.clear()

func sync(game):
	for id in structures.keys():
		if not game.career.features.has(id) and not game.career.extras.has(id):
			structures[id].free()
			structures.erase(id)
	for source in [game.career.features,game.career.extras]:
		for id in source:
			var f: Dictionary = source[id]
			if f.map!=game.map_id or not f.get("framed",false) or structures.has(id): continue
			var plan = game.removal.shape(f)
			if plan: build(game,plan,id)

func face(a: Vector3,b: Vector3,c: Vector3,d: Vector3,tint: Color,outer := 0):
	var normal := (b-a).cross(d-a).normalized()
	if normal.length_squared()<0.1: return
	mesh.set_normal(normal)
	mesh.set_color(tint)
	var width := a.distance_to(b)
	var depth := d.distance_to(a)
	var corners := [a,b,c,d]
	for j in [0,2,1,0,3,2]:
		var x := width if j==1 or j==2 else 0.
		var y := depth if j>=2 else 0.
		mesh.set_uv(Vector2(x,grain_offset+y))
		var edge := 2.
		if outer&1: edge = x
		if outer&2: edge = width-x
		mesh.set_uv2(Vector2(edge,y-depth*0.5))
		mesh.add_vertex(corners[j])

func block(a: Vector3,b: Vector3,c: Vector3,d: Vector3,drop: Vector3,tint: Color,outer := 0):
	if (b-a).cross(d-a).dot(drop)>0:
		var tmp := a
		a = d
		d = tmp
		tmp = b
		b = c
		c = tmp
	face(a,b,c,d,tint,outer)
	face(d+drop,c+drop,b+drop,a+drop,tint.darkened(0.36))
	var ring := [a,b,c,d]
	for i in 4:
		var p: Vector3 = ring[i-1]
		var q: Vector3 = ring[i]
		face(q,p,p+drop,q+drop,tint.darkened(0.17))

func rail(a: Vector3,b: Vector3,width: float,height: float):
	if a.distance_squared_to(b)<0.0001: return
	var axis := (b-a).normalized()
	var side := axis.cross(Vector3.UP if absf(axis.y)<0.98 else Vector3.RIGHT).normalized()
	var offset := side*width*0.5
	var depth := axis.cross(side)*height
	block(a-offset-depth*0.5,b-offset-depth*0.5,b+offset-depth*0.5,a+offset-depth*0.5,depth,beam)

func top(game,plan,u: float,t: float) -> Vector3:
	var p: Vector3 = plan.trail_point(u,t)
	p.y = plan.deck_height(game,p)+0.012
	# Keep the boards on top of a pre-existing crossing or landing.
	var inner: Vector3 = plan.trail_point(u*maxf(0.,1.-0.32/plan.size.x),t)
	var i: int = game.removal.index_at(inner)
	if game.planks.get(i) is Vector3:
		p.y = maxf(p.y,game.planks[i].z+0.012)
	return p

func build(game,plan,id: int):
	rng.seed = id+145
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	mesh.set_material(material)
	var boards := maxi(3,ceili(plan.size.z/0.185))
	var spans := maxi(1,ceili(plan.size.x/1.45))
	if plan.turn!=0 or plan.kind in [16,17,18,19,22]: spans = maxi(6,spans)
	# Narrow strips follow a bank transversely. Straight ramps use square
	# cut boards without the tapered shoulders of an earthen mound.
	for j in boards:
		var t0 := (j+0.025)/boards
		var t1 := (j+0.975)/boards
		grain_offset = rng.randf()
		var tint := plank.darkened(rng.randf_range(0,0.19))
		var a := top(game,plan,-1,t0)
		var d := top(game,plan,-1,t1)
		for k in spans:
			var u := 2.0*(k+1)/spans-1
			var b := top(game,plan,u,t0)
			var c := top(game,plan,u,t1)
			block(a,b,c,d,Vector3.DOWN*0.058,tint,int(k==0)+2*int(k==spans-1))
			a = b
			d = c
	var sides := maxi(1,ceili(plan.size.x/1.45))
	var sections := maxi(2,ceili(plan.size.z/1.38))
	for k in sides+1:
		var u := (k*2.0/sides-1)*maxf(0.56,1.-0.18/plan.size.x)
		var last := Vector3.ZERO
		var last_foot := Vector3.ZERO
		var post := Vector3.ZERO
		for j in sections*5+1:
			var t := float(j)/(sections*5)
			var p := top(game,plan,u,t)-Vector3.UP*0.115
			var foot := Vector3(p.x,game.elevation(p,game.original)-0.10,p.z)
			if j and maxf(p.y-foot.y,last.y-last_foot.y)>0.09:
				rail(last,p,0.098,0.148)
			last = p
			last_foot = foot
			if j%5: continue
			if p.y>foot.y+0.12:
				rail(foot,p,0.135,0.135)
				if j and p.y-foot.y>0.45:
					rail(post,foot.lerp(p,0.22),0.074,0.083)
				if k==0 and plan.turn==0:
					var end := top(game,plan,-u,t)-Vector3.UP*0.216
					rail(p-Vector3.UP*0.101,end,0.115,0.09)
			post = p
	var node := MeshInstance3D.new()
	node.mesh = mesh.commit()
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
	add_child(node)
	structures[id] = node
