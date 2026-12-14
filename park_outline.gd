extends MeshInstance3D

const GOLD := Color("ffc344")
const GREEN := Color("4df9ad")
var world
var lines := ImmediateMesh.new()
var labels := []
var previous := {}
var dirty := true

func setup(game):
	world = game
	mesh = lines
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	material_override = mat
	for caption in ["START","FINISH"]:
		var label := Label3D.new()
		label.text = caption
		label.modulate = GOLD
		label.outline_size = 9
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		label.pixel_size = 0.014
		label.visibility_range_begin = 4.0
		label.visibility_range_begin_margin = 0.3
		add_child(label)
		labels.append(label)

func stripe(a: Vector3,b: Vector3,width: float,tint: Color):
	var side := (b-a).cross(Vector3.UP).normalized()*width
	lines.surface_set_color(tint)
	for v in [a-side,a+side,b-side,b-side,a+side,b+side]:
		v.y = world.elevation(v)+0.06
		lines.surface_add_vertex(v)

func refresh(park):
	visible = park.allowed and not park.active and not world.bike.visible and park.route.has("area")
	if not visible or (not dirty and is_same(previous,park.route)): return
	previous = park.route
	dirty = false
	lines.clear_surfaces()
	lines.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	var area: Rect2 = previous.area
	var corners := [Vector3(area.position.x,0,area.end.y),Vector3(area.end.x,0,area.end.y),
		Vector3(area.end.x,0,area.position.y),Vector3(area.position.x,0,area.position.y)]
	for j in 4:
		var a: Vector3 = corners[j]
		var b: Vector3 = corners[(j+1)%4]
		var n := ceili(a.distance_to(b)*3)
		for i in n:
			stripe(a.lerp(b,float(i)/n),a.lerp(b,float(i+1)/n),0.10,GOLD)
	var points: PackedVector3Array = previous.points
	for i in range(1,points.size()):
		if i%5!=0: stripe(points[i-1],points[i],0.065,GREEN)
		if i%12==0:
			for side in [-1,1]: stripe(points[i]+Vector3(side*0.32,0,0.4),points[i],0.06,GREEN)
	lines.surface_end()
	for i in 2:
		var pos := points[0 if i==0 else -1]
		pos.y = world.elevation(pos)+1.3
		labels[i].position = pos
