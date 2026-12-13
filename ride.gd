extends Node3D

# A simple bicycle controller. The two contact points determine the grade,
# with gravity and takeoff velocity applied separately from steering.
const AXLE = 0.59
const RADIUS = 0.36
var paint := StandardMaterial3D.new()
var rubber := StandardMaterial3D.new()
var alloy := StandardMaterial3D.new()
var jersey := StandardMaterial3D.new()
var skin := StandardMaterial3D.new()
var wheels: Array[Node3D] = []
var legs: Array[Node3D] = []
var speed := 0.0
var yaw := 0.0
var pitch := 0.0
var lean := 0.0
var lift := 0.0
var crank := 0.0
var on_ground := true
var chase := Camera3D.new()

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

func oval(at: Vector3, size: Vector3, mat: Material):
	var part := MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radial_segments = 16
	mesh.rings = 8
	part.mesh = mesh
	part.position = at
	part.scale = size
	part.material_override = mat
	add_child(part)

func wheel(z: float):
	var hub := Node3D.new()
	add_child(hub)
	hub.position.z = z
	wheels.append(hub)
	for rim in [false,true]:
		var part := MeshInstance3D.new()
		var torus := TorusMesh.new()
		torus.outer_radius = 0.302 if rim else RADIUS
		torus.inner_radius = 0.282 if rim else 0.30
		torus.rings = 32
		torus.ring_segments = 8
		part.rotation.z = PI/2
		part.mesh = torus
		part.material_override = paint if rim else rubber
		hub.add_child(part)
	for j in 12:
		tube(hub,Vector3.ZERO,Vector3(0,cos(j*TAU/12),sin(j*TAU/12))*0.29,0.004,alloy)

func _ready():
	hide()
	rubber.albedo_color = Color("191f22")
	alloy.albedo_color = Color("bbc1c2")
	alloy.metallic = 0.55
	jersey.albedo_color = Color("274863")
	skin.albedo_color = Color("b4764c")
	wheel(-AXLE)
	wheel(AXLE)
	var bb := Vector3(0,-0.025,0.12)
	var saddle := Vector3(0,0.55,0.24)
	var stem := Vector3(0,0.46,-0.39)
	var bars := Vector3(0,0.68,-0.46)
	var rear := Vector3.BACK*AXLE
	tube(self,rear,bb,0.026,paint)
	tube(self,rear,saddle,0.021,paint)
	tube(self,bb,stem,0.047,paint)
	tube(self,bb,saddle,0.029,paint)
	tube(self,bb.lerp(saddle,0.74),stem,0.032,paint)
	tube(self,stem,bars,0.028,alloy)
	tube(self,bars-Vector3.RIGHT*0.39,bars+Vector3.RIGHT*0.39,0.016,rubber)
	oval(saddle,Vector3(0.18,0.08,0.32),rubber)
	var hip := Vector3(0,0.69,0.22)
	var shoulders := Vector3(0,1.09,-0.13)
	tube(self,hip,shoulders,0.17,jersey)
	oval(hip,Vector3(0.36,0.24,0.32),rubber)
	oval(shoulders,Vector3(0.46,0.27,0.31),jersey)
	oval(Vector3(0,1.26,-0.23),Vector3(0.22,0.28,0.24),skin)
	oval(Vector3(0,1.36,-0.23),Vector3(0.29,0.22,0.34),paint)
	oval(Vector3(0,1.36,-0.38),Vector3(0.29,0.04,0.23),rubber)
	for s in [-1,1]:
		var offset: Vector3 = Vector3.RIGHT*0.06*s
		tube(self,stem+offset,Vector3.FORWARD*AXLE+offset,0.025,rubber)
		var elbow := Vector3(0.35*s,0.85,-0.18)
		tube(self,shoulders+Vector3.RIGHT*0.16*s,elbow,0.072,jersey)
		tube(self,elbow,bars+Vector3.RIGHT*0.32*s,0.053,skin)
		for width in [0.09,0.064,0.06,0.02]:
			legs.append(tube(self,Vector3.ZERO,Vector3.UP,width,rubber))
	add_child(chase)
	chase.top_level = true
	chase.fov = 72
	chase.current = false

func mount(world, colour: Color):
	paint.albedo_color = colour
	if not visible:
		yaw = world.eye.rotation.y
		position = world.eye.position
		speed = 0
		lift = 0
		lean = 0
		on_ground = true
		var ahead := Vector3.FORWARD.rotated(Vector3.UP,yaw)*AXLE
		var front: float = world.elevation(position+ahead)
		var back: float = world.elevation(position-ahead)
		pitch = atan2(front-back,AXLE*2)
		position.y = (front+back)/2+RADIUS
		show()
		update_pose(world)
	chase.make_current()

func advance(world, dt: float, pedal: float, steering: float, brake: bool):
	# Substeps keep tyre sampling stable on narrow lips at low frame rates.
	var steps := maxi(1,ceili(dt*120))
	for step in steps:
		integrate(world,dt/steps,pedal,steering,brake)
	update_pose(world)

func integrate(world, dt: float, pedal: float, steering: float, brake: bool):
	if on_ground:
		var drive := 5.6*pedal-7.5*sin(pitch)
		speed = clampf(speed+drive*dt,-3.0,13.0)
		speed = move_toward(speed,0,(14 if brake else 0.55+0.012*speed*speed)*dt)
		yaw += steering*clampf(speed*0.53,-1.6,2.2)*dt
	lean = move_toward(lean,steering*minf(absf(speed)*0.06,0.43),dt*2.7)
	var dir := Vector3.FORWARD.rotated(Vector3.UP,yaw)
	var next := position+dir*speed*dt
	var bound: float = world.EXTENT-1
	if maxf(absf(next.x),absf(next.z))>bound:
		speed = 0
		next.x = clampf(next.x,-bound,bound)
		next.z = clampf(next.z,-bound,bound)
	var front: float = world.elevation(next+dir*AXLE)
	var back: float = world.elevation(next-dir*AXLE)
	var floor_y := maxf((front+back)*0.5+RADIUS,world.elevation(next)+0.24)
	var grade := atan2(front-back,2*AXLE)
	if on_ground and lift>1.0 and lift>speed*tan(grade)+0.15:
		on_ground = false
	lift -= 15*dt
	next.y += lift*dt
	if next.y<=floor_y or (on_ground and next.y-floor_y<0.018):
		next.y = floor_y
		on_ground = true
		lift = clampf(speed*tan(grade),-6,7.5)
		pitch = lerpf(pitch,grade,1-exp(-27*dt))
	else:
		on_ground = false
		pitch = move_toward(pitch,clampf(atan2(lift,maxf(absf(speed),1)),-0.6,0.6),dt*1.9)
	position = next
	for hub in wheels:
		hub.rotation.x -= speed*dt/RADIUS
	if pedal!=0 and on_ground: crank += speed*dt*1.3

func update_pose(world):
	rotation = Vector3(pitch,yaw,lean)
	for j in 2:
		var s := j*2-1
		var foot := Vector3(0.13*s,-0.02+0.16*s*cos(crank),0.12-0.16*s*sin(crank))
		var hip := Vector3(0.105*s,0.67,0.22)
		var knee := (hip+foot)/2+Vector3(0.05*s,0,-0.18-0.1*s*cos(crank))
		connect_points(legs[j*4],hip,knee)
		connect_points(legs[j*4+1],knee,foot)
		connect_points(legs[j*4+2],foot+Vector3.BACK*0.09,foot+Vector3.FORWARD*0.14)
		connect_points(legs[j*4+3],Vector3(0,-0.025,0.12),foot)
	var behind := Vector3.BACK.rotated(Vector3.UP,yaw)
	var target := position+Vector3.UP*0.72-behind*1.3
	var cam := position+behind*3.85+Vector3.UP*2.05
	# Lift the chase camera over the feature just ridden.
	for j in range(1,9):
		var t := j/8.0
		var check := (position+Vector3.UP*1.2).lerp(cam,t)
		cam.y += maxf(0,world.elevation(check)+0.35-check.y)/t
	chase.position = cam
	chase.look_at(target)
