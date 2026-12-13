extends Node3D

# Shadow-only figure in world space. The shovel seen by the player is
# camera-relative, so the shadow needs its own tool held between the hands.
var pieces: Array[MeshInstance3D] = []
var phase := 0.0
var stride := 0.0

func _ready():
	for i in 19:
		var part := MeshInstance3D.new()
		if i in [2,15,16,17,18]:
			var round_part := SphereMesh.new()
			round_part.height = 1.0
			round_part.radius = 0.5
			round_part.radial_segments = 12
			round_part.rings = 6
			part.mesh = round_part
		else:
			var limb := CylinderMesh.new()
			limb.height = 1.0
			limb.radial_segments = 10
			limb.bottom_radius = 0.50
			limb.top_radius = 0.36
			if i==0:
				limb.bottom_radius = 0.38
				limb.top_radius = 0.5
			if i in [1,5,10,13,14]:
				limb.top_radius = 0.5
			part.mesh = limb
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		pieces.append(part)
		add_child(part)

func segment(i: int,a: Vector3,b: Vector3,width: float,depth: float):
	var up := (b-a).normalized()
	var right := up.cross(Vector3.FORWARD).normalized()
	if right.length_squared()<0.01: right = Vector3.RIGHT
	var frame := Basis(right,up,right.cross(up))
	pieces[i].transform = Transform3D(frame.scaled_local(Vector3(width,a.distance_to(b)+depth*(0.70 if i==2 else 0.34),depth)),(a+b)/2)

func pose(world,dt: float):
	var foot := Vector3(world.eye.position.x,world.feet,world.eye.position.z)
	var travel := Vector2(foot.x-position.x,foot.z-position.z).length()
	position = foot
	rotation.y = world.eye.rotation.y
	var crouch := clampf((1.65-world.view_height)/0.65,0,1)
	stride = move_toward(stride,1.0 if travel>0.0001 and world.grounded else 0.0,dt*9)
	phase += travel*PI/1.85
	var hip := Vector3(0,0.91-0.46*crouch,0.12*crouch)
	var chest := Vector3(0,1.43-0.59*crouch,-0.06-0.17*crouch)
	var head := chest+Vector3(0,0.245,-0.05)
	segment(0,hip,chest,0.415,0.235)
	segment(1,chest,head,0.122,0.135)
	segment(2,head-Vector3.UP*0.09,head+Vector3.UP*0.09,0.184,0.211)
	segment(15,hip-Vector3.UP*0.095,hip+Vector3.UP*0.06,0.345,0.24)
	segment(16,chest-Vector3.RIGHT*0.19,chest+Vector3.RIGHT*0.19,0.17,0.205)
	var swing := sin(PI*world.cooldown/0.25)
	var grip := chest+Vector3(0.31,-0.38,-0.16)
	var blade := grip+Vector3(0.21,-0.36-swing*0.38,-1.03+swing*0.14)
	for leg in 2:
		var sign_x := 1 if leg else -1
		var step := sign_x*sin(phase)*stride
		var ankle := Vector3(sign_x*0.145,0.075+maxf(0,sign_x*cos(phase))*0.16*stride,0.1*sign_x+0.39*step)
		var knee := (hip+ankle)/2+Vector3(sign_x*0.09,0,-0.08-0.33*crouch)
		var shoulder := chest+Vector3(0.195*sign_x,0,0)
		var elbow := shoulder+Vector3(0.14*sign_x,-0.275,-0.11)
		var hand := grip.lerp(blade,0.02 if leg else 0.4)
		segment(17+leg,hand-Vector3.UP*0.043,hand+Vector3.UP*0.043,0.095,0.115)
		var k := 3+leg*5
		segment(k,hip+Vector3(sign_x*0.10,0,0),knee,0.167,0.182)
		segment(k+1,knee,ankle,0.125,0.14)
		segment(k+2,ankle,ankle+Vector3(0,-0.02,-0.19),0.125,0.14)
		segment(k+3,shoulder,elbow,0.131,0.131)
		segment(k+4,elbow,hand,0.107,0.105)
	segment(13,grip,blade,0.043,0.043)
	segment(14,blade,blade+(blade-grip).normalized()*0.25,0.25,0.08)
