extends Node3D

# Stylised trail bikes. Geometry and travel are gameplay approximations in metres.
const BIKES = [
	{"title":"Polygon Siskiu T7  •  2024 S", "wheel":27.5, "base":1.15, "fork":0.15, "shock":0.14, "seat":0.55, "frame":"171b20", "trim":"f5f5ee"},
	{"title":"Trek Marlin 7", "wheel":29, "base":1.12, "fork":0.10, "shock":0.0, "seat":0.62, "frame":"17639c", "trim":"82e8ef"},
	{"title":"Santa Cruz V10", "wheel":29, "base":1.28, "fork":0.20, "shock":0.208, "seat":0.48, "frame":"d74429", "trim":"ffbe55"},
	{"title":"Polygon Trid ZZ", "wheel":26, "base":1.06, "fork":0.10, "shock":0.10, "seat":0.37, "frame":"694bab", "trim":"d8fa56"},
	{"title":"Tiny Baby Bike", "wheel":12, "base":0.52, "fork":0.0, "shock":0.0, "seat":0.46, "frame":"ff7caf", "trim":"76fff2"},
	{"title":"CUBE Stereo Hybrid ONE44", "wheel":29, "base":1.24, "fork":0.15, "shock":0.14, "seat":0.56, "frame":"12746f", "trim":"cbff56", "assist":true}
]
var paint := StandardMaterial3D.new()
var rim := StandardMaterial3D.new()
var helmet := StandardMaterial3D.new()
var trim := StandardMaterial3D.new()
var rubber := StandardMaterial3D.new()
var alloy := StandardMaterial3D.new()
var jersey := StandardMaterial3D.new()
var skin := StandardMaterial3D.new()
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
var bars_pivot: Node3D
var wheel_spin: Array[Node3D] = []
var fabric := StandardMaterial3D.new()
var lens := StandardMaterial3D.new()
var half_base: float
var radius: float
var factor: float

func configure(index: int, colours: Array):
	paint.albedo_color = colours[0]
	trim.albedo_color = colours[1]
	rim.albedo_color = colours[2]
	helmet.albedo_color = colours[3]
	jersey.albedo_color = colours[4]
	if spec == BIKES[index]: return
	spec = BIKES[index]
	factor = 12.0/27.5 if index==4 else 1.0
	scale = Vector3.ONE*factor
	half_base = spec.base*0.5/factor
	radius = spec.wheel*0.0127/factor
	for part in get_children(): part.free()
	wheels.clear()
	wheel_spin.clear()
	legs.clear()
	links.clear()
	arms.clear()
	pads.clear()
	boots.clear()
	platforms.clear()
	joints.clear()
	frame = Node3D.new()
	add_child(frame)
	rider = Node3D.new()
	frame.add_child(rider)
	build(index)
	pose(0,0,0,0)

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
	knob.size = Vector3(0.027,0.013,0.026)
	var group := MultiMesh.new()
	group.transform_format = MultiMesh.TRANSFORM_3D
	group.mesh = knob
	group.instance_count = 144
	for i in 144:
		var flank := i%3-1
		var angle := (floori(i/3.0)+0.5*absf(flank))*TAU/48
		var basis := Basis(Vector3.RIGHT,angle)
		var point := basis*Vector3(flank*0.023,radius-0.004-0.008*absf(flank),0)
		group.set_instance_transform(i,Transform3D(basis*Basis(Vector3.BACK,-flank*0.6),point))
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
		ring(hub,side*0.026,radius-0.042,0.008,sidewall)
		for i in 3:
			var angle := i*TAU/3
			var mark := Vector3(0.03*side,radius-0.034,0).rotated(Vector3.RIGHT,angle)
			box(hub,mark,Vector3(0.003,0.009,0.057),trim).rotation.x = angle
	for j in 24:
		var side := 1 if j%2 else -1
		var spoke := Vector3(0,cos(j*TAU/24),sin(j*TAU/24))
		tube(hub,Vector3.RIGHT*0.038*side+spoke.rotated(Vector3.RIGHT,side*1.2)*0.02,spoke*(radius-0.07),0.0016,alloy)
		if j%4==0:
			tube(hub,Vector3.LEFT*0.055,Vector3.LEFT*0.055+spoke*0.08,0.006,alloy)
	if z>0:
		for i in 5:
			var cog := Vector3.RIGHT*(0.027+i*0.008)
			tube(hub,cog,cog+Vector3.RIGHT*0.005,0.098-i*0.014,alloy)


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
	sidewall.albedo_color = Color("46433b")
	paint.metallic = 0.27
	paint.roughness = 0.31
	trim.roughness = 0.34
	rim.metallic = 0.42
	rim.roughness = 0.29
	helmet.roughness = 0.26
	alloy.roughness = 0.27
	alloy.albedo_color = Color("bbc1c2")
	alloy.metallic = 0.55
	fabric.albedo_color = Color("35404b")
	lens.albedo_color = Color("248d9e")
	lens.metallic = 0.5
	lens.roughness = 0.18
	skin.albedo_color = Color("b4764c")
	wheel(-half_base)
	wheel(half_base)
	var bb := Vector3(0,-0.025,0.12)
	var saddle := Vector3(0,spec.seat,0.24)
	var collar := bb.lerp(saddle,0.72)
	var stem := Vector3(0,0.46,0.19-half_base)
	var bars := Vector3(0,0.68,stem.z-0.07)
	grips = bars
	bars_pivot = Node3D.new()
	frame.add_child(bars_pivot)
	# Chain runs from the ring to the cassette and back via the tensioner.
	link(1,bb+Vector3(0.076,0.078,0),Vector3(0.054,0.062,0),0.005,alloy)
	link(1,bb+Vector3(0.076,-0.078,0),Vector3(0.066,-0.125,-0.03),0.005,alloy)
	tube(self,Vector3(0.068,0,half_base),Vector3(0.068,-0.125,half_base-0.03),0.015,rubber)
	if spec.get("assist",false):
		# Integrated battery case, mid-drive and charge indicator.
		tube(frame,bb,stem,0.074,paint)
		tube(frame,bb.lerp(stem,0.78),stem,0.075,trim)
		tube(frame,bb+Vector3.LEFT*0.083,bb+Vector3.RIGHT*0.083,0.106,rubber)
		tube(frame,bb+Vector3.RIGHT*0.084,bb+Vector3.RIGHT*0.086,0.047,trim)
		for i in 4:
			var mark := bb.lerp(stem,0.38+i*0.045)+Vector3.RIGHT*0.074
			oval(frame,mark,Vector3(0.01,0.016,0.016),trim)
	else:
		tube(frame,bb,stem,0.043,paint)
		tube(frame,bb.lerp(stem,0.53),stem,0.044,trim)
	tube(frame,bb,collar,0.031,paint)
	tube(frame,collar,saddle,0.017,alloy)
	tube(frame,collar,stem+Vector3.UP*0.08,0.029,paint)
	tube(frame,stem,bars,0.027,trim)
	tube(bars_pivot,bars-Vector3.RIGHT*0.39,bars+Vector3.RIGHT*0.39,0.016,rubber)
	oval(frame,saddle,Vector3(0.16,0.065,0.3),rubber)
	tube(frame,bb,bb+Vector3.RIGHT*0.066,0.078,rubber)
	var chainring := Node3D.new()
	frame.add_child(chainring)
	chainring.position = bb
	ring(chainring,0.071,0.081,0.009,alloy)
	tube(frame,saddle-Vector3.UP*0.052,saddle-Vector3.UP*0.032,0.027,rubber)
	tube(frame,collar,collar.lerp(saddle,0.11),0.033,rubber)
	for n in 3:
		var band := 0.31+n*0.055
		tube(frame,bb.lerp(stem,band),bb.lerp(stem,band+0.026),0.075 if index==5 else 0.044,trim)
	for s in [-1,1]:
		var offset: Vector3 = Vector3.RIGHT*0.065*s
		var crown := stem+offset
		var bolt := collar+offset*0.38
		tube(frame,bolt,bolt+offset*0.28,0.026,rubber)
		tube(frame,bolt+offset*0.28,bolt+offset*0.33,0.014,alloy)
		tube(frame,saddle+Vector3(0.027*s,-0.048,0.1),saddle+Vector3(0.027*s,-0.04,-0.1),0.005,alloy)
		var pedal := Node3D.new()
		frame.add_child(pedal)
		platforms.append(pedal)
		box(pedal,Vector3.ZERO,Vector3(0.108,0.018,0.112),trim)
		for edge in [-1,1]:
			box(pedal,Vector3(0,0,0.046*edge),Vector3(0.111,0.024,0.012),rubber)
		tube(frame,stem,crown,0.024,rubber)
		if index==2: tube(frame,crown,bars+offset,0.021,alloy)
		link(0,crown,offset,0.018,alloy)
		link(0,crown,offset,0.026,rubber,0.44,1)
		link(0,crown,offset,0.027,trim,0.6,0.72)
		link(1,bb+offset,offset,0.016,paint)
		link(1,collar+offset*0.35,offset,0.014,trim)
		tube(bars_pivot,bars+offset*4,bars+offset*6,0.022,trim)
		var lever := bars+offset*3.9
		tube(bars_pivot,lever,lever+Vector3(0.074*s,-0.036,-0.043),0.008,alloy)
		var last := lever
		for n in range(1,9):
			var t := n/8.0
			var pt := lever.lerp(stem,t)+Vector3(0.08*s,-0.09,-0.14)*sin(PI*t)
			tube(bars_pivot,last,pt,0.004,rubber)
			last = pt
	if spec.shock>0:
		var mount := bb.lerp(stem,0.55)
		link(1,mount,Vector3.ZERO,0.019,alloy,0,0.57)
		link(1,mount,Vector3.ZERO,0.036,rubber,0.06,0.37)
		for n in 6:
			link(1,mount,Vector3.ZERO,0.04,trim,0.08+n*0.045,0.1+n*0.045)
	var hip := Vector3(0,0.69,0.22)
	var shoulders := Vector3(0,1.09,-0.13)
	var torso := tube(rider,hip,shoulders,0.148,jersey)
	torso.mesh.top_radius = 0.19
	tube(rider,hip.lerp(shoulders,0.08),hip.lerp(shoulders,0.15),0.158,fabric)
	tube(rider,hip.lerp(shoulders,0.79),hip.lerp(shoulders,0.84),0.188,trim)
	tube(rider,shoulders,Vector3(0,1.21,-0.2),0.082,skin)
	for s in [-1,1]:
		tube(rider,Vector3(0.105*s,1.065,0.044),Vector3(0.075*s,0.82,0.285),0.018,rubber)
	oval(rider,Vector3(0,0.938,0.174),Vector3(0.232,0.31,0.145),fabric)
	box(rider,Vector3(0,0.982,0.238),Vector3(0.106,0.026,0.012),trim).rotation.x = -0.83
	oval(rider,hip,Vector3(0.36,0.24,0.32),rubber)
	oval(rider,shoulders,Vector3(0.46,0.27,0.31),jersey)
	# Helmet, goggles and chin guard swivel together at the base of the neck.
	head = Node3D.new()
	rider.add_child(head)
	oval(head,Vector3(0,1.26,-0.23),Vector3(0.22,0.28,0.24),skin)
	oval(head,Vector3(0,1.283,-0.235),Vector3(0.247,0.081,0.28),rubber)
	oval(head,Vector3(0,1.28,-0.341),Vector3(0.207,0.081,0.089),lens)
	# Extended rear shell, liner, visor, chin straps and vent insets.
	oval(head,Vector3(0,1.32,-0.21),Vector3(0.30,0.20,0.35),rubber)
	oval(head,Vector3(0,1.36,-0.22),Vector3(0.31,0.23,0.38),helmet)
	oval(head,Vector3(0,1.37,-0.40),Vector3(0.31,0.036,0.24),helmet)
	for s in [-1,1]:
		tube(head,Vector3(0.12*s,1.34,-0.17),Vector3(0.065*s,1.17,-0.28),0.013,rubber)
		for n in 2:
			oval(head,Vector3((0.035+n*0.05)*s,1.38,-0.04-0.02*n),Vector3(0.034,0.055,0.036),rubber)
		oval(head,Vector3(0.065*s,1.459,-0.23),Vector3(0.043,0.024,0.15),rubber)
		tube(head,Vector3(0.131*s,1.28,-0.2),Vector3(0.103*s,1.18,-0.346),0.026,helmet)
		tube(head,Vector3(0.103*s,1.18,-0.346),Vector3(0,1.18,-0.38),0.026,helmet)
		oval(head,Vector3(0.127*s,1.272,-0.22),Vector3(0.029,0.064,0.074),trim)
		# Pack piping, sternum straps and reflective tabs.
		tube(rider,Vector3(0.081*s,1.012,0.11),Vector3(0.078*s,0.817,0.272),0.009,trim)
		box(rider,Vector3(0.056*s,0.913,0.304),Vector3(0.036,0.013,0.014),alloy).rotation.x = -0.83
		var elbow := Node3D.new()
		rider.add_child(elbow)
		joints.append(elbow)
		oval(elbow,Vector3.ZERO,Vector3(0.119,0.122,0.127),fabric)
		arms.append(tube(rider,Vector3.ZERO,Vector3.UP,0.072,jersey))
		arms.append(tube(rider,Vector3.ZERO,Vector3.UP,0.051,skin))
		# Raise the cuff slightly to keep it from flickering against the sleeve.
		arms.append(tube(rider,Vector3.ZERO,Vector3.UP,0.074,trim))
		var hand := Node3D.new()
		rider.add_child(hand)
		arms.append(hand)
		oval(hand,Vector3.ZERO,Vector3(0.105,0.101,0.119),rubber)
		oval(hand,Vector3.UP*0.03,Vector3(0.086,0.05,0.07),trim)
		for width in [0.082,0.056,0.017]:
			legs.append(tube(rider,Vector3.ZERO,Vector3.UP,width,rubber))
		arms[-4].mesh.bottom_radius = 0.083
		arms[-4].mesh.top_radius = 0.062
		arms[-3].mesh.top_radius = 0.035
		legs[-3].mesh.bottom_radius = 0.097
		legs[-3].mesh.top_radius = 0.07
		legs[-2].mesh.top_radius = 0.041
		var pad := Node3D.new()
		rider.add_child(pad)
		pads.append(pad)
		oval(pad,Vector3.ZERO,Vector3(0.155,0.206,0.17),fabric)
		oval(pad,Vector3.FORWARD*0.048,Vector3(0.136,0.16,0.116),rubber)
		var shoe := Node3D.new()
		rider.add_child(shoe)
		boots.append(shoe)
		box(shoe,Vector3(0,-0.058,0),Vector3(0.108,0.018,0.102),trim)
		box(shoe,Vector3(0,-0.037,0),Vector3(0.105,0.024,0.224),alloy)
		oval(shoe,Vector3.ZERO,Vector3(0.129,0.107,0.268),fabric)
		for j in 3:
			box(shoe,Vector3(0,0.048,-0.029*j),Vector3(0.075,0.009,0.012),trim)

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

func pose(front: float, rear: float, crank: float, fall: float, weight := 0.0, crouch := 0.0, elapsed := 0.0, counterlean := 0.0, gaze := 0.0, whip := 0.0):
	frame.rotation.x = atan2(rear-front,2*half_base)
	frame.position.y = -(front+rear)*0.5
	for item in links:
		var a: Vector3 = frame.transform*item[2]
		var b: Vector3 = wheels[item[1]].transform*item[3]
		# Keep the fork lowers at a fixed length as the stanchions slide in.
		if item[1]==0 and item[4]>0:
			a = b+(a-b).normalized()*0.4977
		connect_points(item[0],a.lerp(b,item[4]),a.lerp(b,item[5]))
	# Animate the torso about the hips, then solve limb endpoints in rider space.
	var pivot := Vector3(0,0.69,0.22)
	rider.rotation = Vector3(0.22*weight-0.24*crouch,gaze*0.32-whip*0.29,-counterlean)
	var shift := Vector3(counterlean*0.19,-0.145*crouch,weight*0.118+0.085*crouch)
	rider.position = pivot-rider.basis*pivot+shift
	var neck := Vector3(0,1.19,-0.19)
	head.rotation = Vector3(0.17*crouch-0.12*weight,gaze*0.68,-counterlean*0.31)
	head.position = neck-head.basis*neck
	var brace := smoothstep(0.38,0.85,elapsed)
	var inv := rider.transform.affine_inverse()
	for j in 2:
		var s := j*2-1
		var shoulder := Vector3(0.16*s,1.09,-0.13)
		var flail := sin(elapsed*12+s)*(1-brace)
		var reach := Vector3(s*(0.56-0.27*brace),1.14+0.24*flail,-0.42-0.11*brace)
		var hand := (inv*bars_pivot.transform*(grips+Vector3.RIGHT*s*0.32)).lerp(reach,fall)
		var elbow := joint(shoulder,hand,Vector3(0.85*s,-0.36,0.88),0.318)
		joints[j].position = elbow
		connect_points(arms[j*4],shoulder,elbow)
		connect_points(arms[j*4+1],elbow,hand)
		connect_points(arms[j*4+2],elbow.lerp(shoulder,0.06),elbow.lerp(shoulder,0.19))
		arms[j*4+3].position = hand
		var pedal := Vector3(0.13*s,-0.025+0.16*s*cos(crank),0.12-0.16*s*sin(crank))
		platforms[j].position = pedal
		var kick := Vector3(0.21*s,0.11+0.13*flail,0.38+0.24*flail)
		var foot := (inv*(pedal+Vector3.UP*0.058)).lerp(kick,fall)
		var hip := Vector3(0.105*s,0.67,0.22)
		var knee := joint(hip,foot,Vector3(0.23*s,-0.05,-1),0.413)
		connect_points(legs[j*3],hip,knee)
		connect_points(legs[j*3+1],knee,foot)
		connect_points(legs[j*3+2],inv*Vector3(0,-0.025,0.12),inv*pedal)
		legs[j*3+2].visible = fall<0.15
		pads[j].position = knee
		boots[j].position = foot
		boots[j].basis = inv.basis
