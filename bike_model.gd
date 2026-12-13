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
var wheels: Array[Node3D] = []
var legs: Array[Node3D] = []
var links := []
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
	legs.clear()
	links.clear()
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

func wheel(z: float):
	var hub := Node3D.new()
	add_child(hub)
	hub.position.z = z
	wheels.append(hub)
	for is_rim in [false,true]:
		var part := MeshInstance3D.new()
		var torus := TorusMesh.new()
		torus.outer_radius = radius-0.056 if is_rim else radius
		torus.inner_radius = radius-0.079 if is_rim else radius-0.062
		torus.rings = 32
		torus.ring_segments = 8
		part.rotation.z = PI/2
		part.mesh = torus
		part.material_override = rim if is_rim else rubber
		hub.add_child(part)
	for j in 20:
		tube(hub,Vector3.ZERO,Vector3(0,cos(j*TAU/20),sin(j*TAU/20))*(radius-0.07),0.002,alloy)

	tube(hub,Vector3.LEFT*0.06,Vector3.RIGHT*0.06,0.023,rubber)
	tube(hub,Vector3.LEFT*0.047,Vector3.LEFT*0.052,0.09,alloy)
	tube(hub,Vector3.LEFT*0.052,Vector3.LEFT*0.054,0.066,rubber)

# Each link connects a point on the sprung frame to a moving hub.
func link(hub: int, start: Vector3, end: Vector3, width: float, mat: Material, a:=0.0, b:=1.0):
	links.append([tube(self,Vector3.ZERO,Vector3.UP,width,mat),hub,start,end,a,b])

func build(index: int):
	rubber.albedo_color = Color("191f22")
	alloy.albedo_color = Color("bbc1c2")
	alloy.metallic = 0.55
	skin.albedo_color = Color("b4764c")
	wheel(-half_base)
	wheel(half_base)
	var bb := Vector3(0,-0.025,0.12)
	var saddle := Vector3(0,spec.seat,0.24)
	var collar := bb.lerp(saddle,0.72)
	var stem := Vector3(0,0.46,0.19-half_base)
	var bars := Vector3(0,0.68,stem.z-0.07)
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
	tube(frame,bars-Vector3.RIGHT*0.39,bars+Vector3.RIGHT*0.39,0.016,rubber)
	oval(frame,saddle,Vector3(0.16,0.065,0.3),rubber)
	tube(frame,bb,bb+Vector3.RIGHT*0.066,0.078,rubber)
	for s in [-1,1]:
		var offset: Vector3 = Vector3.RIGHT*0.065*s
		var crown := stem+offset
		tube(frame,stem,crown,0.024,rubber)
		if index==2: tube(frame,crown,bars+offset,0.021,alloy)
		link(0,crown,offset,0.018,alloy)
		link(0,crown,offset,0.026,rubber,0.44,1)
		link(0,crown,offset,0.027,trim,0.6,0.72)
		link(1,bb+offset,offset,0.016,paint)
		link(1,collar+offset*0.35,offset,0.014,trim)
		tube(frame,bars+offset*4,bars+offset*6,0.022,trim)
	if spec.shock>0:
		var mount := bb.lerp(stem,0.55)
		link(1,mount,Vector3.ZERO,0.019,alloy,0,0.57)
		link(1,mount,Vector3.ZERO,0.036,rubber,0.06,0.37)
		for n in 6:
			link(1,mount,Vector3.ZERO,0.04,trim,0.08+n*0.045,0.1+n*0.045)
	var hip := Vector3(0,0.69,0.22)
	var shoulders := Vector3(0,1.09,-0.13)
	tube(rider,hip,shoulders,0.17,jersey)
	oval(rider,hip,Vector3(0.36,0.24,0.32),rubber)
	oval(rider,shoulders,Vector3(0.46,0.27,0.31),jersey)
	oval(rider,Vector3(0,1.26,-0.23),Vector3(0.22,0.28,0.24),skin)
	# Extended rear shell, liner, visor, chin straps and vent insets.
	oval(rider,Vector3(0,1.32,-0.21),Vector3(0.30,0.20,0.35),rubber)
	oval(rider,Vector3(0,1.36,-0.22),Vector3(0.31,0.23,0.38),helmet)
	oval(rider,Vector3(0,1.37,-0.40),Vector3(0.31,0.036,0.24),helmet)
	for s in [-1,1]:
		tube(rider,Vector3(0.12*s,1.34,-0.17),Vector3(0.065*s,1.17,-0.28),0.013,rubber)
		for n in 2:
			oval(rider,Vector3((0.035+n*0.05)*s,1.38,-0.04-0.02*n),Vector3(0.034,0.055,0.036),rubber)
		oval(rider,Vector3(0.065*s,1.459,-0.23),Vector3(0.043,0.024,0.15),rubber)
		var elbow := Vector3(0.35*s,0.85,-0.18)
		tube(rider,shoulders+Vector3.RIGHT*0.16*s,elbow,0.072,jersey)
		tube(rider,elbow,bars+Vector3.RIGHT*0.32*s,0.053,skin)
		for width in [0.09,0.064,0.06,0.02]:
			legs.append(tube(rider,Vector3.ZERO,Vector3.UP,width,rubber))

func pose(front: float, rear: float, crank: float, fall: float):
	frame.rotation.x = atan2(rear-front,2*half_base)
	frame.position.y = -(front+rear)*0.5
	for item in links:
		var a: Vector3 = frame.transform*item[2]
		var b: Vector3 = wheels[item[1]].position+item[3]
		# Keep the fork lowers at a fixed length as the stanchions slide in.
		if item[1]==0 and item[4]>0:
			a = b+(a-b).normalized()*0.4977
		connect_points(item[0],a.lerp(b,item[4]),a.lerp(b,item[5]))
	rider.rotation.z = -fall*2.9
	rider.position = Vector3(fall*0.55,sin(PI*fall)*0.54-0.08*fall,-fall*0.68).rotated(Vector3.BACK,-fall*1.45)
	for j in 2:
		var s := j*2-1
		var foot := Vector3(0.13*s,-0.02+0.16*s*cos(crank),0.12-0.16*s*sin(crank))
		var hip := Vector3(0.105*s,0.67,0.22)
		var knee := (hip+foot)/2+Vector3(0.05*s,0,-0.18-0.1*s*cos(crank))
		connect_points(legs[j*4],hip,knee)
		connect_points(legs[j*4+1],knee,foot)
		connect_points(legs[j*4+2],foot+Vector3.BACK*0.09,foot+Vector3.FORWARD*0.14)
		connect_points(legs[j*4+3],Vector3(0,-0.025,0.12),foot)
