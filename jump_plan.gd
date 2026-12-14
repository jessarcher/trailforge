extends RefCounted

# Width, height and length in metres. Positive local Z is the ride direction.
const NAMES = ["Roller", "Kicker", "Tabletop", "Left berm", "Right berm", "Landing", "Step-up", "Bomb hole",
	"Double", "Triple", "Step-down", "Drop",
	"Pump straight", "Rhythm line", "Whoops", "Camelback",
	"Left hip", "Right hip", "Left shark fin", "Right shark fin",
	"Spine", "Dirt quarter", "Volcano", "Halfpipe", "Trail straight"]
const BASIC_COUNT = 8
const BANK_SURFACE := 3
const GROUPS = ["JUMPS & DROPS","PUMP TRACK","DIRECTIONAL","DIRT PARK","CONNECTORS"]
const HOLE = 7
const TRAIL = 24
const SIZES = [Vector3(1.5,0.35,2.5), Vector3(1.75,0.65,9), Vector3(2.4,0.75,25.5),
	Vector3(2.8,1.1,PI*1.6),Vector3(2.8,1.1,PI*1.6),
	Vector3(2.3,0.92,14),Vector3(2.4,1.18,26),Vector3(2.8,0.72,5.2),
	Vector3(2.4,0.92,29),Vector3(2.6,1.1,31),Vector3(2.6,1.4,34),Vector3(2.6,1.2,16),
	Vector3(2,0.45,12),Vector3(2.2,0.8,14),Vector3(2,0.24,10),Vector3(2.5,0.87,29),
	Vector3(4,1,29),Vector3(4,1,29),Vector3(3.5,1.25,18),Vector3(3.5,1.25,18),
	Vector3(2.8,1.05,5),Vector3(3.5,1.6,5.5),Vector3(5,1.1,5),Vector3(4.5,1.3,9),Vector3(3,0.06,10)]
# At fixed speed, flight distance grows with launch slope (height/run).
# Scaling run and catch together by sqrt(height) keeps their ratio usable.
# SIZES uses fast approaches. Shorter run lengths for trail-speed lines.
const TRAIL_RUNS = {1:6.0,2:16.5,5:9.5,6:16.5,8:18.5,9:20.0,10:22.0,11:10.0,
	15:18.0,16:16.0,17:16.0,18:11.0,19:11.0}
enum Pace { FAST, TRAIL, COMPACT }
var turn := 0.0
var bend_radius := 0.0
var sweep := PI/2
var old_bank := false
var scale_factor: float
var grade_height: float
var grade: float
var follow_ground := false
var grade_run := false
var ends := Vector2.ZERO
var touches_wood := false
const PASSES = 8
var kind: int
var center: Vector3
var forward: Vector3
var side: Vector3
var size: Vector3
var cells := PackedInt32Array()
var target := PackedFloat32Array()
var footprint := {}
const SCOOP := 0.14
var required := 0.0
var fill_rate := 1.0
var area: float
var valid := true
var overlaps := false
var merge := false
var bias := 0.0
var recipe := []
var extend_from := -1
var lip := 1.0

func _init(world, point: Vector3, heading: float, choice: int, factor: float = 1.0, blend_join := false, dimensions := Vector3.ONE, skew := 0.0, steepness := 1.0, pace := Pace.FAST, outline_only := false, bend_degrees := 90):
	lip = clampf(steepness,0.6,2.2)
	recipe = [choice,point.x,point.z,wrapf(heading,-PI,PI),roundi(factor*100),roundi(dimensions.x*100),
		roundi(dimensions.y*100),roundi(dimensions.z*100),roundi(skew*100),roundi(lip*100),pace,0]
	bias = skew
	merge = blend_join
	kind = choice
	scale_factor = factor
	size = SIZES[kind]*factor*dimensions
	if kind in TRAIL_RUNS:
		var run: float = SIZES[kind].z if pace==Pace.FAST else TRAIL_RUNS[kind]
		if pace==Pace.COMPACT: run *= 0.5
		if pace==Pace.FAST and world.map_id==2:
			# Give the catch more room on the long descents.
			run *= 1.10
		size.z = run*sqrt(factor)*dimensions.z
	follow_ground = world.course!=null or kind==TRAIL
	grade_run = world.map_id in [1,2] and kind in TRAIL_RUNS and pace==Pace.FAST
	if kind in [3,4]:
		turn = -1.0 if kind==3 else 1.0
		bend_radius = size.z/(PI/2)
		old_bank = bend_degrees<0
		if not old_bank:
			# Add turn angle without tightening the riding radius. Keep
			# length as the independent radius control in the designer.
			recipe.append(clampi(bend_degrees,60,150))
			sweep = deg_to_rad(recipe[12])
			size.x *= 1.25
			size.y *= 1.32
		size.x = minf(size.x,size.z*1.21)
		size.z = sweep*bend_radius
	center = Vector3(point.x,0,point.z)
	grade = world.grade
	grade_height = world.elevation(center,world.original)
	# Use the saved angle for both placement and removal. A full extra
	# revolution can otherwise round a vertex onto the other side of the edge.
	forward = Vector3.FORWARD.rotated(Vector3.UP,recipe[3])
	side = forward.cross(Vector3.UP)
	if grade_run:
		ends = Vector2(world.elevation(trail_point(0,0),world.original),world.elevation(trail_point(0,1),world.original))
	# During continuous rotation the wire and ghost only need the analytic
	# profile. Recalculate the exact soil and overlap on release or placement.
	if outline_only: return
	area = world.STEP*world.STEP
	var span := side.abs()*size.x+forward.abs()*size.z if turn==0 else Vector3.ONE*(size.x+size.z)
	var ex := ceili(span.x*0.5/world.STEP)
	var ez := ceili(span.z*0.5/world.STEP)
	var cx: int = roundi(center.x/world.STEP)+world.HALF
	var cz: int = roundi(center.z/world.STEP)+world.HALF
	# Clip work to the grid plus one vertex to detect out-of-bounds designs.
	if not inside_grid(world,trail_point(0,0)) or not inside_grid(world,trail_point(0,1)):
		valid = false
	for z in range(maxi(0,cz-ez),mini(world.N,cz+ez+1)):
		for x in range(maxi(0,cx-ex),mini(world.N,cx+ex+1)):
			var d := Vector3((x-world.HALF)*world.STEP,0,(z-world.HALF)*world.STEP)-center
			if not contains(center+d):
				continue
			if not inside_grid(world,center+d) or x<=0 or z<=0 or x>=world.N-1 or z>=world.N-1:
				valid = false
				continue
			var i: int = z*world.N+x
			footprint[i] = true
			cells.append(i)
			var h := surface(world.original[i],d)
			# Keep compacted trail under the new feature. Loose starting
			# scoops still count as fill, never as a permanent bump.
			if world.packed[i]!=0:
				if world.packed[i]==2: touches_wood = true
				overlaps = true
				h = joined_height(h,foundation(world,i),world.original[i])
			target.append(h)
			required += (h-world.original[i])*area
	# An outline supplies bulk fill alongside each player scoop. Scale
	# labour with the square root of the missing volume, not total height.
	# Lock the rate at placement so each full load moves the bar equally.
	var loads := maxf(0,remaining(world.heights))/SCOOP
	if kind!=HOLE and loads>1:
		fill_rate = loads/maxi(1,roundi(sqrt(loads)))

func fill_scoops(missing: float) -> int:
	return maxi(0,ceili((missing-0.00001)/(SCOOP*fill_rate)))

func deposit(volume: float, missing: float) -> float:
	# The last scoop can return real surplus, never leftover bonus dirt.
	return maxf(volume,minf(missing,volume*fill_rate))

func inside_grid(world, p: Vector3) -> bool:
	return maxf(absf(p.x),absf(p.z))<world.EXTENT

# Both directions use the same circular parameterisation. For berms
# u goes from the inside edge (-1) to the outside bank (+1), t follows the arc.
func trail_coords(d: Vector3) -> Vector2:
	return coordinates(d,forward,size,turn,bend_radius)

static func coordinates(d: Vector3, direction: Vector3, bounds: Vector3, curve: float, radius: float) -> Vector2:
	var x := d.dot(direction.cross(Vector3.UP))
	var z := d.dot(direction)
	if curve==0:
		return Vector2(x*2/bounds.x,z/bounds.z+0.5)
	var radial := radius-curve*x
	var u := (Vector2(radial,z).length()-radius)*2/bounds.x
	return Vector2(u,atan2(z,radial)/(bounds.z/radius)+0.5)

func trail_point(u: float,t: float) -> Vector3:
	if turn==0:
		return center+side*u*size.x*0.5+forward*(t-0.5)*size.z
	var angle := (t-0.5)*sweep
	var r := bend_radius+u*size.x*0.5
	return center+side*turn*(bend_radius-r*cos(angle))+forward*r*sin(angle)

# Blend out the natural undulations on the riding line, preserving the
# hillside grade and meeting the original ground at the footprint edges.
func surface(base: float, d: Vector3) -> float:
	var uv := trail_coords(d)
	var u := absf(uv.x)
	var t := clampf(uv.y,0,1)
	if follow_ground: return base+profile(uv.x,t)
	if grade_run:
		var meet := shoulder(u)*smoothstep(0,0.11,minf(t,1-t))
		return lerpf(base,lerpf(ends.x,ends.y,t),meet)+profile(uv.x,t)
	var blend := shoulder(u)*smoothstep(0.0,0.25,minf(t,1-t))
	return lerpf(base,grade_height+d.z*grade,blend)+profile(uv.x,t)

# Bend only the uphill face, keeping the lip location and height fixed.
func face(fraction: float) -> float:
	var x := clampf(fraction,0,1)
	return pow(x,lip) if lip!=1.0 else x

# Straight-cut shoulders leave a broad, level deck. Keep the softer
# transitions on excavations and banks.
func shoulder(u: float) -> float:
	if kind==HOLE or turn!=0: return 1-smoothstep(0.42,1,u)
	return clampf((1-u)/0.28,0,1)

# A concave run-in reaches its steepest gradient at the edge. The
# backslope is a separate plane so the lip doesn't roll over early.
func ramp(x: float) -> float:
	return pow(face(x),1.85)

func cut(x: float) -> float:
	return clampf(x,0,1)

func mound(t: float, start: float, crest: float, end: float) -> float:
	return ramp((t-start)/(crest-start))*cut((end-t)/(end-crest))

func bank_fade(t: float) -> float:
	return smoothstep(0,0.32 if old_bank else 0.41,t)

func bank(u: float) -> float:
	if not old_bank:
		# A low inside lane opens into a progressively steeper wall.
		# Round both the top and the toe so tyre normals stay continuous.
		var rise := clampf((u+1)/1.69,0,1)
		return size.y*smoothstep(0,1,pow(rise,2.65))*(1-smoothstep(0.69,1,u))
	var face_ratio := clampf((u+1)/1.58,0,1)
	return size.y*smoothstep(0,1,face_ratio*face_ratio)*(1-smoothstep(0.58,1,u))

func profile(u: float,t: float) -> float:
	# Monotonic remap moves the crest without breaking the end tangents.
	t -= bias*t*(1-t)
	if turn!=0:
		# Gentle entry, rising riding face, rounded crest and short backslope.
		return bank(u)*bank_fade(minf(t,1-t))
	var shape := 0.0
	match kind:
		TRAIL: shape = smoothstep(0,0.12,minf(t,1-t))
		0: shape = pow(sin(PI*(face(t*2)*0.5 if t<0.5 else t)),2)
		1:
			shape = mound(t,0,0.76,1)
		2: shape = ramp(t/0.36)*pow(cut((1-t)/0.36),1.5)
		5: shape = cut(t/0.23)*pow(cut((1-t)/0.77),1.55)
		6:
			var takeoff := mound(t,0,0.32,0.43)
			var landing := cut((t-0.32)/0.21)*pow(cut((1-t)/0.47),1.55)
			shape = maxf(0.70*takeoff,landing)
		HOLE: shape = -pow(sin(PI*t),2)
		8,9,10:
			var triple := kind==9
			var down := kind==10
			var takeoff := mound(t,0,0.26,0.37)
			var landing := cut((t-0.36)/0.23)*pow(cut((1-t)/0.41),1.55)
			shape = maxf(takeoff,landing*(0.52 if down else 1.0))
			if triple: shape = maxf(shape,0.66*mound(t,0.37,0.45,0.51))
		11:
			shape = ramp(t/0.55)*cut((0.82-t)/0.06)
		12,13,14:
			var waves := 5 if kind==14 else 3
			var phase := t*waves
			var wave := fposmod(phase,1)
			shape = pow(sin(PI*(face(wave*2)*0.5 if wave<0.5 else wave)),2)
			if kind==13: shape *= 0.48+0.26*floor(phase)
		15:
			shape = mound(t,0,0.29,0.5)+mound(t,0.5,0.65,1)+0.44*pow(sin(PI*t),8)
		16,17:
			# Offset the landing across the trail and turn the crest diagonally.
			var across := u*(-1 if kind==16 else 1)
			var line := smoothstep(0.29,0.76,t)*0.5-0.21
			shape = mound(t,0,0.47+0.17*across,1)*(1-smoothstep(0.29,0.79,absf(across-line)))
		18,19:
			var across := u*(-1 if kind==18 else 1)
			shape = mound(t,0,0.69+across*0.12,1)*smoothstep(-0.94,0.54,across)
		20: shape = ramp(2*minf(t,1-t))
		21: shape = pow(face(t/0.74),2.6)*cut((1-t)/0.19)
		22:
			var radial := Vector2(u,2*t-1).length()
			shape = ramp((1-radial)/0.79)
		23:
			var wall := 1-2*minf(t,1-t)
			shape = ramp(wall/0.77)*cut((1-wall)/0.20)
	return size.y*shape*shoulder(absf(u))

func contains(point: Vector3) -> bool:
	var uv := trail_coords(point-center)
	return absf(uv.x)<=1.00001 and uv.y>=-0.00001 and uv.y<=1.00001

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

# Polynomial smooth maximum. Fade the fillet to zero at either toe so
# blending adds soil only where both features rise above the hillside.
func joined_height(new_y: float, old_y: float, base: float) -> float:
	var high := maxf(new_y,old_y)
	var width := minf(size.y*0.7,minf(new_y,old_y)-base)
	if kind==HOLE or (kind==TRAIL and old_y<base): return old_y
	if not merge or width<=0: return high
	var weight := maxf(0,1-absf(new_y-old_y)/width)
	return high+width*weight*weight*0.25

func foundation(world, i: int) -> float:
	var base: float = world.heights[i]
	if world.loose.has(i):
		for layer in world.loose[i].values():
			base -= layer
	return base

func wire_point(world, u: float, t: float) -> Vector3:
	var p := trail_point(u,t)
	p.y = deck_height(world,p) if world.drone.wood.button_pressed and kind!=HOLE else surface(world.elevation(p,world.original),p-center)
	var x := clampi(roundi(p.x/world.STEP)+world.HALF,0,world.N-1)
	var z := clampi(roundi(p.z/world.STEP)+world.HALF,0,world.N-1)
	var i: int = z*world.N+x
	if world.packed[i]!=0:
		p.y = joined_height(p.y,foundation(world,i),world.original[i])
	if merge and extend_from>=0 and t<0.56:
		var bank_y: float = world.elevation(p,world.original)+bank(u)*bank_fade(1-t+bias*t*(1-t))
		p.y = lerpf(p.y,bank_y,1-smoothstep(0.41,0.56,t))
	p.y += 0.035
	return p

func draw(world, mesh: ImmediateMesh, minimal := false):
	mesh.clear_surfaces()
	mesh.surface_begin(Mesh.PRIMITIVE_LINES)
	for line in range(-4,5,4 if minimal else 1):
		var segments := 80 if kind>=BASIC_COUNT else 30
		for j in segments:
			mesh.surface_add_vertex(wire_point(world,line/4.0,float(j)/segments))
			mesh.surface_add_vertex(wire_point(world,line/4.0,float(j+1)/segments))
	for row in range(0,11,10 if minimal else 1):
		for j in 12:
			mesh.surface_add_vertex(wire_point(world,j/6.0-1,row/10.0))
			mesh.surface_add_vertex(wire_point(world,(j+1)/6.0-1,row/10.0))
	for sign_x in [-1,1]:
		mesh.surface_add_vertex(wire_point(world,0,0.62))
		mesh.surface_add_vertex(wire_point(world,sign_x*0.28,0.51))
	mesh.surface_end()

func log_cost() -> int:
	return maxi(3,ceili(size.x*size.z*(0.55+0.15*size.y)))

# Finish a design identically whether packed by the player or placed at
# map creation. The caller handles inventory, credit and undo history.
func deck_height(world,p: Vector3) -> float:
	var uv := trail_coords(p-center)
	var t := clampf(uv.y,0,1)
	var u := clampf(uv.x,-1,1)
	if turn!=0: u = minf(u,0.69)
	elif kind not in [16,17,18,19,22]: u = 0.
	var base: float = world.elevation(p,world.original)
	var line := lerpf(ends.x,ends.y,t) if grade_run else grade_height+(p.z-center.z)*grade
	var height := profile(u,t)
	if kind in [16,17,18,19,22]: height = profile(u*0.72,t)
	return maxf(base,lerpf(base,line,smoothstep(0.,0.13,minf(t,1.-t)))+height)

func finish(world, wood := false):
	for j in cells.size():
		var i := cells[j]
		if not wood:
			world.heights[i] = target[j]
			world.packed[i] = BANK_SURFACE if turn!=0 and not old_bank else 1
			continue
		var support: float = foundation(world,i)
		var ground := maxf(world.original[i],support) if world.packed[i] else float(world.original[i])
		world.packed[i] = 2
		world.loose.erase(i)
		var p := Vector3((i%world.N-world.HALF)*world.STEP,0,(floori(float(i)/world.N)-world.HALF)*world.STEP)
		var uv := trail_coords(p-center)
		if world.course and not world.course.built_heights.size():
			# The baked Switchback boardwalk follows its existing terrain.
			world.heights[i] = maxf(world.heights[i],target[j])
			world.planks[i] = Vector2(uv.x*size.x*0.5,uv.y*size.z)
		else:
			world.heights[i] = maxf(ground,deck_height(world,p))
			# Older saves only contain a Vector2 (plank UV). The third
			# component preserves the visible ground beneath a new trestle.
			world.planks[i] = Vector3(uv.x*size.x*0.5,uv.y*size.z,ground)
