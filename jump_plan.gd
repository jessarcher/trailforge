extends RefCounted

# Width, length and height in metres. Positive local Z is the ride direction.
const NAMES = ["Roller", "Kicker", "Tabletop"]
const SIZES = [Vector3(1.5,0.35,2.5), Vector3(1.75,0.65,3.0), Vector3(2.0,0.75,4.5)]
var scale_factor: float
var grade_height: float
const PASSES = 8
var kind: int
var center: Vector3
var forward: Vector3
var side: Vector3
var size: Vector3
var cells := PackedInt32Array()
var target := PackedFloat32Array()
var footprint := {}
var required := 0.0
var area: float
var valid := true

func _init(world, point: Vector3, heading: float, choice: int, factor: float = 1.0):
	kind = choice
	scale_factor = factor
	size = SIZES[kind]*factor
	center = Vector3(point.x,0,point.z)
	grade_height = world.elevation(center,world.original)
	forward = Vector3.FORWARD.rotated(Vector3.UP,heading)
	side = forward.cross(Vector3.UP)
	area = world.STEP*world.STEP
	var margin := size.z*0.5+size.x*0.5
	var extent := int(ceil(margin/world.STEP))
	var cx: int = roundi(center.x/world.STEP)+world.HALF
	var cz: int = roundi(center.z/world.STEP)+world.HALF
	for z in range(cz-extent,cz+extent+1):
		for x in range(cx-extent,cx+extent+1):
			var d := Vector3((x-world.HALF)*world.STEP,0,(z-world.HALF)*world.STEP)-center
			var across := absf(d.dot(side))
			var along := d.dot(forward)
			if absf(along)>size.z*0.5 or across>size.x*0.5:
				continue
			if x<=0 or z<=0 or x>=world.N-1 or z>=world.N-1:
				valid = false
				continue
			var i: int = z*world.N+x
			footprint[i] = true
			cells.append(i)
			var h := surface(world.original[i],d)
			target.append(h)
			required += (h-world.original[i])*area

# Blend out the natural undulations on the riding line, preserving the
# hillside grade and meeting the original ground at the footprint edges.
func surface(base: float, d: Vector3) -> float:
	var u := absf(d.dot(side))*2/size.x
	var t := clampf(d.dot(forward)/size.z+0.5,0,1)
	var blend := (1-smoothstep(0.42,1.0,u))*smoothstep(0.0,0.25,minf(t,1-t))
	return lerpf(base,grade_height+d.z*0.072,blend)+profile(u,t)

func profile(u: float, t: float) -> float:
	var shape := 0.0
	match kind:
		0: shape = pow(sin(PI*t),2)
		1:
			# A rising takeoff with a rounded lip and eased back slope.
			var ramp := clampf(t/0.76,0,1)
			shape = smoothstep(0,1,ramp*ramp)*(1-smoothstep(0.76,1.0,t))
		2: shape = smoothstep(0,0.36,minf(t,1-t))
	return size.y*shape*(1-smoothstep(0.42,1.0,absf(u)))

func contains(point: Vector3) -> bool:
	var d := point-center
	return absf(d.dot(side))<=size.x*0.5 and absf(d.dot(forward))<=size.z*0.5

func remaining(heights: PackedFloat32Array) -> float:
	var delta := 0.0
	for j in cells.size():
		delta += target[j]-heights[cells[j]]
	return delta*area

# Only the designed surface moves. Return the signed volume freed by
# this pass so extra soil never forms ridges around the footprint.
func shape(heights: PackedFloat32Array, passes_left: int) -> float:
	var released := 0.0
	for j in cells.size():
		var i := cells[j]
		var before := heights[i]
		heights[i] = target[j] if passes_left==1 else lerpf(before,target[j],1.0/passes_left)
		released += before-heights[i]
	return released*area

func wire_point(world, u: float, t: float) -> Vector3:
	var p := center + side*u*size.x*0.5 + forward*(t-0.5)*size.z
	p.y = surface(world.elevation(p,world.original),p-center)+0.035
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
