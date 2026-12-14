extends Node3D

# Stylised trail bikes. Geometry and travel are gameplay approximations in metres.
const BIKES = [
	{"title":"Polygon Siskiu T7  •  2024", "wheel":27.5, "base":1.15, "fork":0.15, "shock":0.14, "seat":0.55, "frame":"171b20", "trim":"f5f5ee"},
	{"title":"Trek Marlin 7", "wheel":29, "base":1.12, "fork":0.10, "shock":0.0, "seat":0.62, "frame":"a4471c", "trim":"18191b"},
	{"title":"Santa Cruz V10", "wheel":29, "base":1.28, "fork":0.20, "shock":0.208, "seat":0.48, "frame":"152d50", "trim":"ecefea"},
	{"title":"Polygon Trid ZZ", "wheel":26, "base":1.06, "fork":0.10, "shock":0.10, "seat":0.37, "frame":"e0d8bc", "trim":"343329"},
	{"title":"Tiny Baby Bike", "wheel":12, "base":0.52, "fork":0.0, "shock":0.0, "seat":0.46, "frame":"ff7caf", "trim":"76fff2"},
	{"title":"CUBE Stereo Hybrid ONE44", "wheel":29, "base":1.24, "fork":0.15, "shock":0.14, "seat":0.56, "frame":"e4e6ea", "trim":"272830", "assist":true}
]
var paint := StandardMaterial3D.new()
var rim := StandardMaterial3D.new()
var helmet := StandardMaterial3D.new()
var trim := StandardMaterial3D.new()
var rubber := StandardMaterial3D.new()
var alloy := StandardMaterial3D.new()
var jersey := StandardMaterial3D.new()
const Hardware = preload("res://racing/hardware.gd")
var stanchion := StandardMaterial3D.new()
var decal := StandardMaterial3D.new()
var spider: Node3D
var shock_start := -1
var model_labels: Array[Label3D] = []
var spec: Dictionary
var frame: Node3D
var rider: Node3D
var head: Node3D
var platforms: Array[Node3D] = []
var joints: Array[Node3D] = []
var sidewall := StandardMaterial3D.new()
var wheels: Array[Node3D] = []
var legs: Array[Node3D] = []
var links := []
var arms: Array[Node3D] = []
var pads: Array[Node3D] = []
var boots: Array[Node3D] = []
var grips := Vector3.ZERO
var bar_spin := 0.0
var stunt := 0
var extension := 0.0
var bars_pivot: Node3D
var wheel_spin: Array[Node3D] = []
var fabric := StandardMaterial3D.new()
const Racer = preload("res://racing/rider.gd")
const Shape = preload("res://racing/shape.gd")
var lens := ShaderMaterial.new()
var prints: Array[ShaderMaterial] = []
var half_base: float
var radius: float
var factor: float

# Fit changes the frame and cockpit, never the preset's rim diameter.
const HEIGHTS := [163,174,185]
const MINI_HEIGHTS := [88,95,102]
var river := false
var rider_id := 0
var fit := 1
var stature := 1.0
var grip_offset := 0.32
var crank_length := 0.17
var shoulder_width := 0.18
var hair := StandardMaterial3D.new()
var webbing := StandardMaterial3D.new()
var piping := StandardMaterial3D.new()
var braid: Node3D

func configure(index: int, colours: Array, person := 0, size_index := 1):
	paint.albedo_color = colours[0]
	trim.albedo_color = colours[1]
	rim.albedo_color = colours[2]
	helmet.albedo_color = colours[3]
	jersey.albedo_color = colours[4]
	for ink in prints:
		ink.set_shader_parameter("dye",jersey.albedo_color)
		ink.set_shader_parameter("accent",trim.albedo_color)
	if spec == BIKES[index] and person==rider_id and size_index==fit:
		for badge in model_labels: badge.modulate = trim.albedo_color
		return
	shock_start = -1
	model_labels.clear()
	rider_id = person
	fit = size_index
	spec = BIKES[index]
	factor = 12.0/27.5 if index==4 else 1.0
	scale = Vector3.ONE*factor
	var size_step := fit-1
	var wheelbase: float = spec.base+size_step*(0.014 if index==4 else 0.032)
	half_base = wheelbase*0.5/factor
	stature = float(MINI_HEIGHTS[fit] if index==4 else HEIGHTS[fit])/(174*factor)
	grip_offset = 0.32+size_step*0.012
	crank_length = (0.091+size_step*0.005)/factor if index==4 else 0.17+size_step*0.005
	shoulder_width = 0.168 if rider_id==1 else 0.19
	radius = spec.wheel*0.0127/factor
	for part in get_children(): part.free()
	wheels.clear()
	wheel_spin.clear()
	legs.clear()
	links.clear()
	arms.clear()
	prints.clear()
	pads.clear()
	boots.clear()
	platforms.clear()
	joints.clear()
	braid = null
	frame = Node3D.new()
	add_child(frame)
	rider = Node3D.new()
	frame.add_child(rider)
	build(index)
	for badge in model_labels: badge.modulate = trim.albedo_color
	pose(0,0,PI/2,0)

func tube(parent: Node3D, a: Vector3, b: Vector3, r: float, mat: Material) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.height = 1
	mesh.radial_segments = 10
	mesh.top_radius = r
	mesh.bottom_radius = r
	part.mesh = mesh
	part.material_override = mat
	parent.add_child(part)
	connect_points(part,a,b)
	return part

func connect_points(part: Node3D,a: Vector3,b: Vector3):
	var axis := (b-a).normalized()
	var side := axis.cross(Vector3.FORWARD)
	if side.length_squared()<0.001: side = axis.cross(Vector3.UP)
	side = side.normalized()
	part.transform = Transform3D(Basis(side,b-a,side.cross(axis)),(a+b)*0.5)

func oval(parent: Node3D, at: Vector3, size: Vector3, mat: Material):
	var part := MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radial_segments = 16
	mesh.rings = 8
	part.mesh = mesh
	part.position = at
	part.scale = size
	part.material_override = mat
	parent.add_child(part)

func box(parent: Node3D, at: Vector3, size: Vector3, mat: Material) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	node.mesh = mesh
	node.material_override = mat
	node.position = at
	parent.add_child(node)
	return node

func tread(hub: Node3D):
	var knob := BoxMesh.new()
	knob.size = Vector3(0.015,0.014,0.021)
	var group := MultiMesh.new()
	group.transform_format = MultiMesh.TRANSFORM_3D
	group.mesh = knob
	group.instance_count = 208
	for i in group.instance_count:
		var side := 1 if i%2 else -1
		var shoulder := i%4>=2
		var row := floori(i/4.0)
		var angle := (row+(0.48 if shoulder else 0.0))*TAU/52
		var basis := Basis(Vector3.RIGHT,angle)
		var point := Vector3(side*(0.024 if shoulder else 0.009),radius-(0.012 if shoulder else 0.004),0)
		var face := Basis(Vector3.BACK,-side*(0.76 if shoulder else 0.18))
		var chevron := Basis(Vector3.UP,side*(0.34 if row%2 else -0.21))
		group.set_instance_transform(i,Transform3D(basis*face*chevron,basis*point))
	var batch := MultiMeshInstance3D.new()
	batch.multimesh = group
	batch.material_override = rubber
	hub.add_child(batch)

# A thin annulus for the brake track and tyre sidewall beads.
func ring(parent: Node3D, x: float, outer: float, width: float, mat: Material):
	var node := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.outer_radius = outer
	torus.inner_radius = outer-width
	torus.rings = 48
	torus.ring_segments = 6
	node.rotation.z = PI/2
	node.position.x = x
	node.mesh = torus
	node.material_override = mat
	parent.add_child(node)

func wheel(z: float):
	var pivot := Node3D.new()
	add_child(pivot)
	pivot.position.z = z
	wheels.append(pivot)
	var hub := Node3D.new()
	pivot.add_child(hub)
	wheel_spin.append(hub)
	oval(pivot,Vector3(-0.051,0.068,0),Vector3(0.05,0.07,0.055),paint)
	tread(hub)
	for is_rim in [false,true]:
		var part := MeshInstance3D.new()
		var torus := TorusMesh.new()
		torus.outer_radius = radius-0.056 if is_rim else radius
		torus.inner_radius = radius-0.079 if is_rim else radius-0.062
		torus.rings = 64
		torus.ring_segments = 12
		part.rotation.z = PI/2
		part.mesh = torus
		part.material_override = rim if is_rim else rubber
		hub.add_child(part)
	for side in [-1,1]:
		ring(hub,side*0.026,radius-0.027 if spec.get("assist",false) else radius-0.042,0.026 if spec.get("assist",false) else 0.008,sidewall)
		for i in 3:
			var angle := i*TAU/3
			var mark := Vector3(0.031*side,radius-0.034,0).rotated(Vector3.RIGHT,angle)
			box(hub,mark,Vector3(0.002,0.012,0.064),trim).rotation.x = angle
	for j in 32:
		var side := 1 if j%2 else -1
		var spoke := Vector3(0,cos(j*TAU/32),sin(j*TAU/32))
		tube(hub,Vector3.RIGHT*0.038*side+spoke.rotated(Vector3.RIGHT,side*1.23)*0.029,spoke*(radius-0.079),0.0013,alloy)
	Hardware.wheel(self,hub,z>0)
	Hardware.side_print(self,hub)
	Hardware.valve(self,hub)
	for s in [-1,1]:
		tube(pivot,Vector3.RIGHT*0.062*s,Vector3.RIGHT*0.088*s,0.014,alloy)
		tube(pivot,Vector3.RIGHT*0.088*s,Vector3.RIGHT*0.089*s,0.007,rubber)
	tube(hub,Vector3.LEFT*0.06,Vector3.RIGHT*0.06,0.023,rubber)
	ring(hub,-0.055,0.093,0.015,alloy)
	ring(hub,-0.055,0.079,0.005,alloy)
	tube(hub,Vector3.LEFT*0.052,Vector3.LEFT*0.058,0.034,alloy)

# Each link connects a point on the sprung frame to a moving hub.
func link(hub: int, start: Vector3, end: Vector3, width: float, mat: Material, a:=0.0, b:=1.0):
	links.append([tube(self,Vector3.ZERO,Vector3.UP,width,mat),hub,start,end,a,b])

func build(index: int):
	rubber.albedo_color = Color("171c20")
	rubber.roughness = 0.91
	sidewall.albedo_color = Color("b68356" if index==5 else "373532")
	for enamel in [paint,trim,helmet,rim]:
		enamel.clearcoat_enabled = true
		enamel.clearcoat = 0.54
		enamel.clearcoat_roughness = 0.23
	paint.metallic = 0.32
	paint.roughness = 0.31
	trim.roughness = 0.34
	rim.metallic = 0.42
	rim.roughness = 0.29
	helmet.roughness = 0.26
	alloy.roughness = 0.27
	alloy.albedo_color = Color("bbc1c2")
	alloy.metallic = 0.72
	fabric.albedo_color = Color("35404b")
	stanchion.albedo_color = Color("cb923b") if index==2 else Color("838b91" if index==1 else "24292c")
	stanchion.metallic = 0.65
	stanchion.roughness = 0.23
	decal.albedo_color = Color("ffce59")
	fabric.metallic = 0.06
	wheel(-half_base)
	wheel(half_base)
	var bb := Vector3(0,-0.025,0.12)
	var saddle := Vector3(0,[0.47,0.51,0.445,0.349,0.37,0.48][index]+(stature-1)*0.55,0.24)
	var collar := bb.lerp(saddle,[0.76,0.68,0.78,0.72,0.78,0.76][index])
	var stem := Vector3(0,[0.449,0.422,0.485,0.396,0.362,0.454][index]+0.014*(fit-1),[0.216,0.167,0.241,0.176,0.153,0.221][index]-half_base)
	var bars := Vector3(0,[0.637,0.605,0.635,0.594,0.563,0.645][index]+(stature-1)*0.44,stem.z-0.07-0.016*(fit-1))
	var bar_end := grip_offset+0.065
	grips = bars
	bars_pivot = Node3D.new()
	frame.add_child(bars_pivot)
	# Chain runs from the ring to the cassette and back via the tensioner.
	link(1,bb+Vector3(0.076,0.078,0),Vector3(0.054,0.062,0),0.004,rubber)
	link(1,bb+Vector3(0.076,-0.078,0),Vector3(0.066,-0.125,-0.03),0.004,rubber)
	Hardware.chain(self)
	var dropout := Vector3(0.074,0,half_base)
	var pulley := dropout+Vector3(0,-0.125,-0.03)
	tube(self,dropout,dropout+Vector3(0,-0.053,0.019),0.021,fabric)
	tube(self,dropout+Vector3(0,-0.053,0.019),pulley,0.011,rubber)
	tube(self,pulley-Vector3.RIGHT*0.011,pulley+Vector3.RIGHT*0.003,0.024,fabric)
	tube(self,pulley,pulley+Vector3.RIGHT*0.005,0.009,alloy)
	if spec.get("assist",false):
		# Integrated battery case, mid-drive and charge indicator.
		tube(frame,bb.lerp(stem,0.17),bb.lerp(stem,0.72),0.048,rubber)
		tube(frame,bb+Vector3.LEFT*0.083,bb+Vector3.RIGHT*0.083,0.106,rubber)
		tube(frame,bb+Vector3.RIGHT*0.084,bb+Vector3.RIGHT*0.086,0.047,trim)
		for i in 4:
			var mark := bb.lerp(stem,0.38+i*0.045)+Vector3.RIGHT*0.06
			oval(frame,mark,Vector3(0.01,0.016,0.016),trim)
	tube(frame,collar,saddle,0.015,fabric)
	var steerer := Vector3(0,bars.y-0.035,stem.z+0.05)
	tube(frame,steerer,steerer+Vector3.UP*0.015,0.027,rubber)
	tube(frame,steerer+Vector3.UP*0.015,steerer+Vector3.UP*0.02,0.022,trim)
	tube(frame,stem,steerer,0.026,rubber)
	tube(frame,stem,stem.lerp(steerer,0.78),0.036,paint)
	tube(frame,steerer,bars,0.023,alloy)
	tube(bars_pivot,bars-Vector3.RIGHT*0.028,bars+Vector3.RIGHT*0.028,0.029,rubber)
	Hardware.race_plate(self,bars)
	var seat := Shape.loft(frame,[
		[-0.146,0.006,0.006],[-0.133,0.021,0.013],[-0.042,0.024,0.015],
		[0.035,0.053,0.022],[0.083,0.074,0.025,-0.006],[0.112,0.069,0.019,-0.014],
		[0.128,0.04,0.009,-0.016],[0.13,0.002,0.002,-0.016]],rubber,24,0,0.78)
	seat.rotation.x = PI/2
	seat.position = saddle
	tube(frame,bb-Vector3.RIGHT*0.052,bb+Vector3.RIGHT*0.06,0.044,rubber)
	spider = Node3D.new()
	frame.add_child(spider)
	spider.position = bb
	ring(spider,0.071,0.081,0.013,fabric)
	ring(spider,0.071,0.079,0.005,alloy)
	Hardware.radial(spider,rubber,5,Vector3(0.07,0.044,0),Vector3(0.008,0.066,0.017),0.35)
	Hardware.radial(spider,alloy,32,Vector3(0.07,0.081,0),Vector3(0.004,0.007,0.006))
	tube(frame,saddle-Vector3.UP*0.052,saddle-Vector3.UP*0.022,0.025,rubber)
	tube(frame,collar,collar.lerp(saddle,0.16),0.025,rubber)
	for s in [-1,1]:
		var offset: Vector3 = Vector3.RIGHT*0.065*s
		var crown := stem+offset
		tube(frame,saddle+Vector3(0.027*s,-0.024,0.084),saddle+Vector3(0.021*s,-0.021,-0.08),0.005,alloy)
		var clamp_bolt := collar.lerp(saddle,0.08)+Vector3(0.024*s,0,0)
		tube(frame,clamp_bolt,clamp_bolt+Vector3.RIGHT*s*0.005,0.006,alloy)
		var pedal := Node3D.new()
		frame.add_child(pedal)
		platforms.append(pedal)
		box(pedal,Vector3.ZERO,Vector3(0.108,0.018,0.112),trim)
		for edge in [-1,1]:
			box(pedal,Vector3(0,0,0.046*edge),Vector3(0.111,0.024,0.012),rubber)
		for n in 4:
			var stripe: Vector3 = bars+Vector3.RIGHT*s*(grip_offset-0.046+n*0.03)
			tube(bars_pivot,stripe,stripe+Vector3.RIGHT*s*0.003,0.018,fabric)
		tube(frame,stem,crown,0.024,rubber)
		if index==2:
			var upper := steerer+offset
			tube(frame,crown,upper+Vector3.UP*0.022,0.019,stanchion)
			tube(frame,steerer,upper,0.026,fabric)
		if spec.fork>0:
			tube(frame,crown,crown+Vector3.UP*0.021,0.019,fabric)
			tube(frame,crown+Vector3.UP*0.021,crown+Vector3.UP*0.026,0.013,alloy)
			link(0,crown,offset,0.018,stanchion)
			link(0,crown,offset,0.026,paint if index==5 else rubber,0.44,1)
			link(0,crown,offset,0.028,fabric,0.44,0.47)
			for n in 3:
				link(0,crown,offset,0.027,trim,0.56+n*0.037,0.576+n*0.037)
		else:
			link(0,crown,offset,0.019,paint)
		var bend := bars+Vector3(0.146*s,0.002,-0.022)
		tube(bars_pivot,bars,bars+Vector3(0.084*s,-0.014,-0.013),0.018,rubber)
		tube(bars_pivot,bars+Vector3(0.084*s,-0.014,-0.013),bend,0.016,rubber)
		tube(bars_pivot,bend,bars+Vector3.RIGHT*s*bar_end,0.013,rubber)
		var lever: Vector3 = bars+Vector3.RIGHT*s*(grip_offset-0.065)
		tube(bars_pivot,lever,bars+Vector3.RIGHT*s*bar_end,0.017,rubber)
		for edge in [grip_offset-0.061,bar_end-0.008]:
			var lock: Vector3 = bars+Vector3.RIGHT*s*edge
			tube(bars_pivot,lock,lock+Vector3.RIGHT*s*0.009,0.019,trim)
		box(bars_pivot,lever+Vector3(0,-0.019,-0.014),Vector3(0.041,0.032,0.049),fabric)
		tube(bars_pivot,lever,lever+Vector3(0.074*s,-0.036,-0.043),0.008,alloy)
		var last := lever
		for n in range(1,9):
			var t := n/8.0
			var pt := lever.lerp(stem,t)+Vector3(-0.058*s,-0.105,-0.079)*sin(PI*t)
			tube(bars_pivot,last,pt,0.003,rubber)
			last = pt
	preload("res://racing/chassis.gd").build(self,index,bb,stem,stem.lerp(steerer,0.62),collar)
	if spec.fork>0: Hardware.fork_arch(self)
	Racer.new().build(self)
	for rigid in [frame,bars_pivot,wheel_spin[0],wheel_spin[1],boots[0],boots[1],arms[3],arms[7]]:
		Shape.batch(rigid)

# Place a joint on the circle where the two limb segments meet.
# Project the bend direction perpendicular to the hand / foot reach.
func joint(a: Vector3, b: Vector3, pole: Vector3, length: float) -> Vector3:
	var axis := (b-a).normalized()
	var bend := pole.slide(axis).normalized()
	var height := sqrt(maxf(0.0025,length*length-a.distance_squared_to(b)*0.25))
	return (a+b)*0.5+bend*height

func steer(angle: float):
	bars_pivot.rotation.y = angle
	bars_pivot.position = grips-bars_pivot.basis*grips
	wheels[0].rotation.y = angle

func pose(front: float, rear: float, crank: float, fall: float, weight := 0.0, crouch := 0.0, elapsed := 0.0, counterlean := 0.0, gaze := 0.0, whip := 0.0, speed := 0.0, off := 0.0):
	spider.rotation.x = -crank
	frame.rotation.x = atan2(rear-front,2*half_base)
	frame.position.y = -(front+rear)*0.5
	for i in links.size():
		var item: Array = links[i]
		var a: Vector3 = frame.transform*item[2]
		var b: Vector3 = wheels[item[1]].transform*item[3]
		if shock_start>=0 and i>=shock_start:
			var rest: Vector3 = frame.transform*(item[3]+Vector3.BACK*half_base)
			b = rest.move_toward(a,rear*0.32)
		# Keep the fork lowers at a fixed length as the stanchions slide in.
		if item[1]==0 and item[4]>0:
			a = b+(a-b).normalized()*0.4977
		connect_points(item[0],a.lerp(b,item[4]),a.lerp(b,item[5]))
	# Animate the torso about the hips, then solve limb endpoints in rider space.
	var pivot := Vector3(0,0.69,0.22)
	var body_angles := Vector3(0.18*weight-0.145*crouch,gaze*0.32-whip*0.29,-counterlean)
	# Slide to the left pedal before swinging the right leg over the saddle.
	var stand := smoothstep(0.54,1.0,off)
	var sweep := sin(PI*off)
	body_angles += Vector3(0.57*stand-0.12*sweep,-0.32*off,0.14*sweep)
	rider.basis = Basis.from_euler(body_angles).scaled(Vector3.ONE*stature)
	var shift := Vector3(counterlean*0.19,-0.145*crouch,weight*0.118+0.085*crouch)
	# Drop the hips slightly as the low pedal approaches full extension.
	var hip_height := pivot.y*stature-0.024*absf(cos(crank))
	rider.position = Vector3(0,hip_height,0.22)-rider.basis*pivot+shift*stature
	rider.position += Vector3(-0.31*smoothstep(0.06,0.8,off),0.07*sweep-0.15*stand,-0.07*off)
	var neck := Racer.NECK
	head.rotation = Vector3(0.14*crouch-0.14*weight,gaze*0.68,-counterlean*0.31)
	head.rotation.x -= 0.48*stand
	head.position = neck-head.basis*neck
	if braid:
		braid.rotation = Vector3(-0.18*crouch+0.10*weight-0.32*smoothstep(0,16,speed),-gaze*0.7+counterlean,0)

	var brace := smoothstep(0.38,0.85,elapsed)
	if stunt==5: rider.transform = Transform3D(Basis(Vector3.UP,-frame.rotation.y),Vector3.ZERO)*rider.transform
	var inv := rider.transform.affine_inverse()
	for j in 2:
		var s := j*2-1
		var shoulder := Racer.SHOULDER+Vector3.RIGHT*shoulder_width*s
		var flail := sin(elapsed*12+s)*(1-brace)
		var reach := Vector3(s*(0.56-0.27*brace),1.14+0.24*flail,-0.42-0.11*brace)
		var hand := (inv*bars_pivot.transform*(grips+Vector3.RIGHT*s*grip_offset)).lerp(reach,fall)
		if stunt in [1,2]:
			var free_hand := Vector3(0.76*s,0.78,-0.20) if stunt==2 else Vector3(s*0.39,0.51,-0.36)
			hand = hand.lerp(free_hand,extension)
		if off>0 and j==1:
			hand = hand.lerp(inv*Vector3(-0.16,0.52,0.08),smoothstep(0.47,1.0,off))
		var elbow := joint(shoulder,hand,Vector3(0.94*s,0.12,0.80),0.311)
		pose_arm(j,shoulder,elbow,hand,(inv.basis*bars_pivot.basis).orthonormalized())
		var pedal := Vector3(0.13*s,-0.025+crank_length*s*cos(crank),0.12-crank_length*s*sin(crank))
		platforms[j].position = pedal
		var kick := Vector3(0.21*s,0.11+0.13*flail,0.38+0.24*flail)
		var foot := (inv*(pedal+Vector3.UP*0.058)).lerp(kick,fall)
		if stunt==3: foot = foot.lerp(inv*Vector3(s*0.18,0.53,1.08),extension)
		if stunt==4 and j==1: foot = foot.lerp(inv*Vector3(-0.71,0.4,-0.30),extension)
		if off>0:
			var shoe := pedal+Vector3.UP*0.058
			var ground := Vector3(-0.32+s*0.12,-radius+0.06,0.12+s*0.08)
			if j==0:
				shoe = shoe.lerp(ground,smoothstep(0,0.42,off))
			else:
				var arc := smoothstep(0.08,0.93,off)
				shoe = shoe.lerp(ground,arc)+Vector3(0.26*cos(PI*arc),0.86,0.55)*sin(PI*arc)
			foot = inv*shoe
		var hip := Vector3(0.091*s,0.67,0.22)
		var ankle := foot+inv.basis*Vector3(0,0.047,0.068)
		var knee := joint(hip,ankle,Vector3(0.21*s,-0.05,-1),0.418)
		connect_points(legs[j*3],hip,knee)
		connect_points(legs[j*3+1],knee,ankle)
		connect_points(legs[j*3+2],inv*Vector3(0,-0.025,0.12),inv*pedal)
		legs[j*3+2].visible = fall<0.15
		pads[j].position = knee
		boots[j].position = foot
		boots[j].basis = inv.basis.orthonormalized()

func pose_arm(j: int, shoulder: Vector3, elbow: Vector3, hand: Vector3, hand_basis: Basis):
	joints[j].position = elbow
	connect_points(arms[j*4],shoulder,elbow)
	connect_points(arms[j*4+1],elbow,hand)
	for segment in [j*4,j*4+1]:
		arms[segment].scale *= Vector3(shoulder_width/0.19,1,shoulder_width/0.19)
	connect_points(arms[j*4+2],elbow.lerp(hand,0.85),elbow.lerp(hand,0.968))
	arms[j*4+3].basis = hand_basis
	arms[j*4+3].position = hand
