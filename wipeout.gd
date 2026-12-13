extends RefCounted

# Two independent centres of mass, with the rider rotating around the torso.
const CHEST := Vector3(0,0.82,0.045)
var rider: Vector3
var frame: Vector3
var rider_v: Vector3
var frame_v: Vector3
var rider_start: Basis
var frame_start: Basis
var camera_start: Transform3D
var side: float
var tumble := 0.0
var roll := 0.0
var bike_spin := 0.0
var factor: float
var heading: Basis
var impact := -1.0
var elapsed := 0.0

func _init(bike, cause: String):
	factor = bike.model.factor
	heading = Basis(Vector3.UP,bike.yaw)
	rider = bike.model.rider.global_transform*CHEST
	frame = bike.model.global_position
	rider_start = bike.model.rider.global_basis.orthonormalized()
	frame_start = bike.model.global_basis.orthonormalized()
	camera_start = bike.chase.global_transform
	side = signf(bike.whip if absf(bike.whip)>0.1 else bike.lean)
	if side==0: side = 1
	var forward := -heading.z
	var across: Vector3 = heading.x*side
	var momentum: Vector3 = forward*bike.speed+heading.x*bike.slip
	var rebound := clampf(-bike.lift*0.23,1.0,3.6)
	rider_v = momentum*0.78+Vector3.UP*rebound
	frame_v = momentum*0.57+Vector3.UP*rebound*0.55
	match cause:
		"Looped out":
			rider_v = momentum*0.28-forward+Vector3.UP*0.8-across
			frame_v += forward*2.7
			tumble = 2.0
			bike_spin = -3.0
		"Over the bars","Nose first","Hit a wall","Trail boundary","Tree strike":
			rider_v += forward*1.9+Vector3.UP*1.7
			frame_v = -forward*0.8+across*1.5+Vector3.UP*1.5
			tumble = -7.3
			bike_spin = -4.5
		"Landed sideways":
			rider_v += across*2.1
			frame_v -= across*2.5
			roll = -side*4.8
		"Missed the rotation":
			tumble = clampf(bike.spin_rate,-9,9)
			if absf(tumble)<2: tumble = signf(bike.spin)*5.0
			rider_v -= across*1.8
			frame_v += across*2.0
			bike_spin = tumble*0.62
		_:
			rider_v += across*1.8
			frame_v -= across*1.6
			roll = -side*3.1
			bike_spin = 3.0

func advance(world,dt: float):
	elapsed += dt
	rider_v.y -= 9.81*dt
	frame_v.y -= 9.81*dt
	rider += rider_v*dt
	frame += frame_v*dt
	# Keep both bodies on the terrain even when the edge caused the fall.
	var border: float = world.EXTENT-0.45
	for axis in [0,2]:
		if absf(rider[axis])>border:
			rider[axis] = signf(rider[axis])*border
			rider_v[axis] *= -0.22
		if absf(frame[axis])>border:
			frame[axis] = signf(frame[axis])*border
			frame_v[axis] *= -0.32
	var floor_y: float = world.elevation(rider)+factor*0.27
	if rider.y<floor_y:
		if impact<0: impact = elapsed
		rider.y = floor_y
		rider_v.y = maxf(0,-rider_v.y*0.18)
		rider_v = rider_v.move_toward(Vector3.ZERO,dt*9)
	var frame_floor: float = world.elevation(frame)+factor*0.16
	if frame.y<frame_floor:
		frame.y = frame_floor
		frame_v.y = maxf(0,-frame_v.y*0.32)
		frame_v = frame_v.move_toward(Vector3.ZERO,dt*7)

func draw(bike,world):
	var t := elapsed
	var release := smoothstep(0,0.23,t)
	var settle := smoothstep(0,0.42,t-impact) if impact>=0 else 0.0
	bike.model.pose(0,0,bike.crank,release,0,0,t)
	# Keep the incoming rotation through flight, then roll onto a side.
	var body := rider_start*Basis(Vector3.RIGHT,tumble*t)*Basis(Vector3.BACK,roll*t)
	var rest := ground_basis(world,rider)*Basis(Vector3.BACK,-side*PI/2)
	body = body.slerp(rest,settle).scaled(Vector3.ONE*factor*bike.model.stature)
	var metal := frame_start*Basis(Vector3.RIGHT,bike_spin*t)*Basis(Vector3.BACK,side*2.7*t)
	var fallen := ground_basis(world,frame)*Basis(Vector3.UP,side*0.81)*Basis(Vector3.BACK,side*PI/2)
	metal = metal.slerp(fallen,smoothstep(0.22,0.95,t)).scaled(Vector3.ONE*factor)
	bike.model.global_transform = Transform3D(metal,frame)
	bike.model.rider.global_transform = Transform3D(body,rider-body*CHEST)
	# Follow the separation without inheriting either body's tumble.
	var focus := frame.lerp(rider,0.58)
	var distance := 2.35*lerpf(0.6,1.0,factor)+0.55*frame.distance_to(rider)
	var camera := focus+(heading*Vector3(-side*0.61,0.49,0.87))*distance
	camera.y = maxf(camera.y,world.elevation(camera)+0.55)
	var shot := Transform3D(Basis.IDENTITY,camera).looking_at(focus)
	bike.chase.global_transform = camera_start.interpolate_with(shot,smoothstep(0,0.45,t))

func ground_basis(world, p: Vector3) -> Basis:
	var x := heading.x*0.26
	var z := heading.z*0.26
	var across: Vector3 = x*2+Vector3.UP*(world.elevation(p+x)-world.elevation(p-x))
	var along: Vector3 = z*2+Vector3.UP*(world.elevation(p+z)-world.elevation(p-z))
	return Basis(across,along.cross(across),along).orthonormalized()
