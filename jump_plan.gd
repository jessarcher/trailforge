extends RefCounted

# Width, length and height in metres. Positive local Z is the ride direction.
const NAMES = ["Roller", "Kicker", "Tabletop"]
const SIZES = [Vector3(1.5,0.35,2.5), Vector3(1.75,0.65,3.0), Vector3(2.0,0.75,4.5)]
const TIERS = ["Standard", "Large", "XL"]
const SCALE = [1.0, 1.3, 1.6]
var tier: int
const PASSES = 8
var kind: int
var center: Vector3
var forward: Vector3
var side: Vector3
var size: Vector3
var cells := PackedInt32Array()
var target := PackedFloat32Array()
var shoulders := PackedInt32Array()
var required := 0.0
var area: float
var valid := true

func _init(world, point: Vector3, heading: float, choice: int, scale_index: int = 0):
	kind = choice
	tier = scale_index
	size = SIZES[kind]*SCALE[tier]
	center = Vector3(point.x,0,point.z)
	forward = Vector3.FORWARD.rotated(Vector3.UP,heading)
	side = forward.cross(Vector3.UP)
	area = world.STEP*world.STEP
	var margin := size.z*0.5+size.x*0.5+0.5
	var extent := int(ceil(margin/world.STEP))
	var cx := roundi(center.x/world.STEP)+64
	var cz := roundi(center.z/world.STEP)+64
	for z in range(cz-extent,cz+extent+1):
		for x in range(cx-extent,cx+extent+1):
			var d := Vector3((x-64)*world.STEP,0,(z-64)*world.STEP)-center
			var across := absf(d.dot(side))
			var along := d.dot(forward)
			if absf(along)>size.z*0.5 or across>size.x*0.5+0.5:
				continue
			if x<=0 or z<=0 or x>=world.N-1 or z>=world.N-1:
				valid = false
				continue
			var i: int = z*world.N+x
			if across>size.x*0.5:
				shoulders.append(i)
				continue
			cells.append(i)
			var rise := profile(across*2/size.x,along/size.z+0.5)
			target.append(world.original[i]+rise)
			required += rise*area

func profile(u: float, t: float) -> float:
	var shape: float
	match kind:
		0: shape = pow(sin(PI*t),2)
		1: shape = pow(t/0.8,2) if t<0.8 else (1-t)/0.2
		2: shape = smoothstep(0.0,0.36,t)*smoothstep(0.0,0.36,1-t)
	return size.y*shape*(1-smoothstep(0.5,1.0,absf(u)))

func contains(point: Vector3) -> bool:
	var d := point-center
	return absf(d.dot(side))<=size.x*0.5 and absf(d.dot(forward))<=size.z*0.5

func remaining(heights: PackedFloat32Array) -> float:
	var delta := 0.0
	for j in cells.size():
		delta += target[j]-heights[cells[j]]
	return delta*area

# Each pass transfers an equal fraction of the remaining deformation.
# Surplus soil rolls onto the shoulders instead of disappearing.
func shape(heights: PackedFloat32Array, passes_left: int):
	var surplus := -remaining(heights)/area
	for j in cells.size():
		var i := cells[j]
		heights[i] += (target[j]-heights[i])/passes_left
	for i in shoulders:
		heights[i] += surplus/(shoulders.size()*passes_left)

func wire_point(world, u: float, t: float) -> Vector3:
	var p := center + side*u*size.x*0.5 + forward*(t-0.5)*size.z
	p.y = world.elevation(p,world.original)+profile(u,t)+0.035
	return p

func draw(world, mesh: ImmediateMesh):
	mesh.clear_surfaces()
	mesh.surface_begin(Mesh.PRIMITIVE_LINES)
	for line in range(-2,3):
		for j in 30:
			mesh.surface_add_vertex(wire_point(world,line/2.0,j/30.0))
			mesh.surface_add_vertex(wire_point(world,line/2.0,(j+1)/30.0))
	for row in 11:
		for j in 12:
			mesh.surface_add_vertex(wire_point(world,j/6.0-1,row/10.0))
			mesh.surface_add_vertex(wire_point(world,(j+1)/6.0-1,row/10.0))
	for sign_x in [-1,1]:
		mesh.surface_add_vertex(wire_point(world,0,0.62))
		mesh.surface_add_vertex(wire_point(world,sign_x*0.28,0.51))
	mesh.surface_end()
