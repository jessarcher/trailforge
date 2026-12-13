extends Node3D

# Switchback is laid out by station (metres along the unbent straights and
# arcs) and signed offset to the rider's right. The two chicanes add a
# little extra distance. Both wheels use the normal editable heightfield.
const MAP := 3
const R := 21.0
const ARC := PI*R
const RUN := 120.0
const PERIOD := RUN+ARC
const LAST := 20.0+3*PERIOD
const FINISH := LAST+RUN
const SAMPLE := 0.125
const SECTIONS := [
	[0,"Roll in","Pedal to 36 km/h, then coast"],
	[24,"Skyline","Coast over the tables  •  No hop"],
	[111,"North bowl","Ease off  •  35–45 km/h"],
	[198,"The weave","Pedal through the S bends  •  40 km/h"],
	[285,"Pump alley","Carry speed into the left berm"],
	[370,"Timberline","Pedal over the boardwalk  •  42 km/h"],
	[430,"High road","Step-up and step-down"],
	[490,"South bowl","Ease off  •  35–45 km/h"],
	[574,"The chute","Pedal into the rollers  •  43 km/h"],
	[628,"Home straight","Coast over the big double"],
	[686,"Runout","Brake at the finish"]]
# Start, grade. Ease the grade change over the next 8 metres.
const GRADES := [[0,0.19],[37,0.115],[99,0.033],[192,-0.028],[254,0.105],
	[315,0.028],[388,-0.024],[421,0.145],[484,0.026],[566,0.11],[650,0.07],[682,0.005]]
# The hill supplies only the grade. Every surface on it comes from a
# player recipe, expressed as the same integer percentages as the drone.
const Plan = preload("res://jump_plan.gd")
# Name, design, scale, width, height, length, lip, wood.
const RECIPES := [
	["Skyline",2,100,200,100,100,100,false],
	["High table",2,180,130,100,95,100,false],
	["North double",8,140,155,100,91,100,false],
	["Pump table",2,130,165,100,88,100,false],
	["High road",6,155,140,100,92,100,false],
	["Step-down",10,110,185,95,98,100,false],
	["Big double",8,175,130,100,97,100,false],
	["Finish table",2,210,110,100,100,100,false],
	["Roll in",0,200,165,62,200,100,false],
	["Pump roller",0,180,180,65,190,100,false],
	["High roller",0,230,145,75,200,100,false],
	["Bowl",7,150,125,55,140,100,false],
	["Deep bowl",7,180,105,65,145,100,false],
	["North bend",4,410,65,40,160,100,false],
	["West return",3,410,65,40,160,100,false],
	["Link",Plan.TRAIL,100,190,100,100,100,false],
	["Boardwalk",Plan.TRAIL,100,175,100,190,100,true]]
# Position along the line at the centre of each design, recipe index.
const FEATURES := [
	[20,8],[46,0],[62,11],[82,1],[98,8],[118,2],
	[266,9],[277,8],[287,10],[305,3],
	[418,11],[448,4],[466,11],[482,5],
	[595,8],[608,10],[623,12],[650,6],[682,7]]
var grade_samples := PackedFloat32Array()
var built_heights := PackedFloat32Array()
var jump_marks := []
var surface := PackedByteArray()
var deck := {}
var sector := 0
var station := 0.0

static func weave(s: float) -> float:
	var f := clampf((s-207)/95,0,1)
	return 4.5*sin(TAU*f)*pow(sin(PI*f),2)

static func line(s: float) -> Vector3:
	var row := clampi(floori((s-20)/PERIOD),0,3)
	var sign_x := -1.0 if row%2==0 else 1.0
	var d := s-20-row*PERIOD
	var z := 63.0-row*R*2
	if d<=RUN or row==3:
		return Vector3(sign_x*(d-60),0,z+weave(s))
	var a := (d-RUN)/R
	return Vector3(sign_x*(60+R*sin(a)),0,z+R*(cos(a)-1))

static func heading(s: float) -> Vector3:
	return (line(s+0.15)-line(s-0.15)).normalized()

static func locate(p: Vector3) -> Vector2:
	# Two return bends on the west edge, one on the east.
	if p.x < -60 or (p.x>60 and absf(p.z)<42):
		var bend := 1 if p.x>60 else (0 if p.z>0 else 2)
		var rel := Vector2(absf(p.x)-60,p.z-(42-bend*42))
		return Vector2(140+bend*PERIOD+atan2(rel.x,rel.y)*R,(rel.length()-R)*(1 if bend==1 else -1))
	var row := clampi(floori((84-p.z)/42),0,3)
	var sign_x := -1.0 if row%2==0 else 1.0
	var s := 80+row*PERIOD+sign_x*p.x
	return Vector2(s,sign_x*(p.z-(63.0-row*42+weave(s))))

func bake():
	var h := 27.0
	var g := 0
	for i in ceili((FINISH+20)/SAMPLE):
		var s := i*SAMPLE
		if g+1<GRADES.size() and s>=GRADES[g+1][0]: g+=1
		var slope := lerpf(GRADES[maxi(0,g-1)][1],GRADES[g][1],smoothstep(0,8,s-GRADES[g][0]))
		h -= slope*SAMPLE
		grade_samples.append(h)

func shape(world):
	bake()
	# Sample in the same grid and coordinate space used by the shovel.
	for row in world.N:
		var z: float = (row-world.HALF)*world.STEP
		for col in world.N:
			var x: float = (col-world.HALF)*world.STEP
			var local := locate(Vector3(x,0,z))
			var s := local.x
			var u := local.y
			var edge := absf(u)
			if edge>15 or s < -9 or s>FINISH+15: continue
			var a := maxf(0,s)/SAMPLE
			var k := int(a)
			var y := lerpf(grade_samples[k],grade_samples[k+1],a-k)
			var blend := (1-smoothstep(5,15,edge))*smoothstep(-9,-4,s)*(1-smoothstep(FINISH+9,FINISH+15,s))
			var i: int = row*world.N+col
			world.heights[i] = lerpf(world.heights[i],y,blend)

func place(world, s: float, index: int):
	var recipe: Array = RECIPES[index]
	var dir := heading(s)
	var dimensions := Vector3(recipe[3],recipe[4],recipe[5])/100.0
	var plan := Plan.new(world,line(s),atan2(-dir.x,-dir.z),recipe[1],recipe[2]/100.0,false,dimensions,0,recipe[6]/100.0,Plan.Pace.TRAIL)
	assert(plan.valid and not plan.touches_wood)
	plan.finish(world,recipe[7])
	if plan.kind in [2,6,8,9,10]:
		var crests := Vector2(0.36,0.64) if plan.kind==2 else (Vector2(0.32,0.53) if plan.kind==6 else Vector2(0.26,0.59))
		jump_marks.append([s+(crests.x-0.5)*plan.size.z,s+(crests.y-0.5)*plan.size.z])

func build(world):
	for feature in FEATURES:
		place(world,feature[0],feature[1])
	for bend in 3:
		for fraction in [0.25,0.75]:
			place(world,140+bend*PERIOD+ARC*fraction,14 if bend==1 else 13)
	# Slight overlaps connect the straights through the weave. Pack the
	# links after excavating so they follow the bowls.
	for row in 4:
		var start := 20+row*PERIOD if row>0 else -3.0
		var end := start+RUN if row>0 else 140.0
		if row==3: end+=8
		var count := ceili((end-start)/9)
		for j in count:
			place(world,lerpf(start+4,end-4,float(j)/(count-1)),15)
	place(world,402.5,16)
	built_heights = world.heights.duplicate()
	surface = world.packed.duplicate()
	deck = world.planks.duplicate()

func update_station(pos: Vector3):
	station = clampf(locate(pos).x,0,FINISH)
	sector = 0
	while sector+1<SECTIONS.size() and station>=SECTIONS[sector+1][0]: sector+=1

func on_route(id: int, tiles: int) -> bool:
	var center := Vector3((id%tiles+0.5)*8-96,0,(floori(float(id)/tiles)+0.5)*8-96)
	return absf(locate(center).y)<11

const INK := Color("14282d")
const GOLD := Color("ffb425")
const WHITE := Color("f9f3df")
var signage := MultiMesh.new()
var markers: Array[Transform3D] = []
var colors := PackedColorArray()

func beam(a: Vector3, b: Vector3, thickness: float, color: Color, depth := 0.0):
	var along := (b-a).normalized()
	var ref := Vector3.UP if absf(along.y)<0.99 else Vector3.FORWARD
	var side := along.cross(ref).normalized()
	var shape := Basis(along*(a.distance_to(b)),side.cross(along)*thickness,side*(depth if depth>0 else thickness))
	markers.append(Transform3D(shape,(a+b)*0.5))
	colors.append(color)

func caption(at: Vector3, dir: Vector3, text: String):
	var sign_board := Label3D.new()
	sign_board.pixel_size = 0.0085
	sign_board.font_size = 66
	sign_board.outline_size = 0
	sign_board.text = text
	sign_board.modulate = WHITE
	sign_board.visibility_range_end = 80
	sign_board.double_sided = false
	add_child(sign_board)
	sign_board.position = at
	sign_board.look_at(at+dir)

func decorate(world):
	var up := Vector3.UP
	for gate in [[8,"S W I T C H B A C K"],[212,"0 2    /    W E A V E"],[399,"0 3    /    T I M B E R"],[583,"0 4    /    C H U T E"],[FINISH,"F I N I S H"]]:
		var forward := heading(gate[0])
		var side := forward.cross(up)
		var p := line(gate[0])
		p.y = world.elevation(p)+4.6
		for j in [-1,1]:
			var top: Vector3 = p+side*j*3.45
			var foot := top
			foot.y = world.elevation(foot)-0.25
			beam(foot,top,0.24,INK)
			beam(foot,foot+up*1.75,0.34,GOLD)
			beam(top-up*1.28,top-up*0.6,0.26,WHITE)
		beam(p-side*3.7,p+side*3.7,1.03,INK,0.29)
		beam(p-side*3.7+up*0.52,p+side*3.7+up*0.52,0.13,GOLD,0.3)
		caption(p-forward*0.16,forward,gate[1])
	# Each bend has a continuous outside rail and yellow direction boards.
	for bend in 3:
		var outside := -1.0 if bend!=1 else 1.0
		var last := Vector3.ZERO
		for i in 21:
			var s := 136+bend*PERIOD+i*(ARC+8)/20
			var dir := heading(s)
			var right := dir.cross(up)
			var p := line(s)+right*outside*3.97
			p.y = world.elevation(p)+0.88
			beam(p-up*1.25,p+up*0.04,0.105,INK)
			if i>0:
				beam(last,p,0.132,GOLD if i%2 else WHITE,0.06)
				beam(last-up*0.23,p-up*0.23,0.065,INK)
			last = p
			if i%3==1:
				var axis := (right-dir*outside).normalized()
				var middle := p+up*0.37
				beam(middle-axis*0.64,middle+axis*0.64,0.83,INK,0.08)
				var face := middle-(dir+right*outside).normalized()*0.06
				for j in [-1,1]:
					var tip: Vector3 = face+axis*(j*0.28-0.13*outside)
					for h in [-1,1]:
						beam(tip,tip+axis*0.29*outside+up*0.30*h,0.145,GOLD,0.07)
	for j in jump_marks:
		for i in [-1,1]:
			for mark in j:
				var p: Vector3 = line(mark)+heading(mark).cross(up)*i*2.94
				p.y = world.elevation(p)
				beam(p-up*0.3,p+up*1.12,0.085,INK)
				beam(p+up*0.72,p+up*1.21,0.12,GOLD if mark==j[0] else WHITE)
	for i in [-1,1]:
		var last := Vector3.ZERO
		for step in 11:
			var p: Vector3 = line(393+1.9*step)+Vector3.BACK*i*2.91
			p.y = world.elevation(p)+0.9
			beam(p-up*1.1,p,0.14,Color("6f472c"))
			if step>0:
				beam(last,p,0.12,Color("c89864"))
				beam(last-up*0.44,p-up*0.44,0.10,Color("8f613c"))
			last = p
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	var cube := BoxMesh.new()
	cube.material = material
	signage.mesh = cube
	signage.transform_format = MultiMesh.TRANSFORM_3D
	signage.use_colors = true
	signage.instance_count = markers.size()
	for i in markers.size():
		signage.set_instance_transform(i,markers[i])
		signage.set_instance_color(i,colors[i])
	var group := MultiMeshInstance3D.new()
	group.multimesh = signage
	add_child(group)
