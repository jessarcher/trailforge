extends Node3D

const Model = preload("res://bike_model.gd")
var model := Model.new()
var axle: float
var radius: float
var compression := Vector2.ZERO
var spring_velocity := Vector2.ZERO
var wheelie := 0.0
var crashed := false
var fall_time := 0.0
var speed := 0.0
var yaw := 0.0
var pitch := 0.0
var lean := 0.0
var lift := 0.0
var crank := 0.0
var on_ground := true
var chase := Camera3D.new()

func _ready():
	hide()
	add_child(model)
	add_child(chase)
	chase.top_level = true
	chase.fov = 72
	chase.current = false

func mount(world, index: int, colours: Array):
	var changed: bool = model.spec!=Model.BIKES[index]
	model.configure(index,colours)
	axle = model.half_base*model.factor
	radius = model.radius*model.factor
	chase.environment = world.eye.environment
	if not visible:
		yaw = world.eye.rotation.y
		position = world.eye.position
	if not visible or changed or crashed:
		crashed = false
		fall_time = 0
		compression = Vector2.ZERO
		spring_velocity = Vector2.ZERO
		wheelie = 0
		speed = 0
		lift = 0
		lean = 0
		on_ground = true
		var ahead := Vector3.FORWARD.rotated(Vector3.UP,yaw)*axle
		var front: float = world.elevation(position+ahead)
		var back: float = world.elevation(position-ahead)
		pitch = atan2(front-back,axle*2)
		position.y = (front+back)/2+radius
		show()
		update_pose(world)
	chase.make_current()

func crash():
	crashed = true
	speed = 0
	wheelie = 0
	lean = 0

func advance(world, dt: float, pedal: float, steering: float, brake: bool, manual := false):
	var steps := maxi(1,ceili(dt*120))
	for step in steps:
		if crashed:
			fall_time += dt/steps
			continue
		integrate(world,dt/steps,pedal,steering,brake,manual)
	update_pose(world)

# Damped springs with separate stops and landing loads at each axle.
func suspend(dt: float, impact: float, grade: float, brake: bool):
	var travel := Vector2(model.spec.fork,model.spec.shock)
	var load := Vector2(0.22,0.26) if on_ground else Vector2.ZERO
	if on_ground:
		var transfer := clampf((grade-pitch)*2.5+(0.24 if brake else 0.0)-wheelie,-0.55,0.55)
		load += Vector2(transfer,-transfer)
		spring_velocity += Vector2(0.32+transfer*0.3,0.32-transfer*0.3)*impact
	for i in 2:
		if travel[i]==0: continue
		var target := travel[i]*clampf(load[i],0,1)
		spring_velocity[i] += ((target-compression[i])*370-spring_velocity[i]*23)*dt
		compression[i] = clampf(compression[i]+spring_velocity[i]*dt,0,travel[i])
		if compression[i]==0 or compression[i]==travel[i]: spring_velocity[i] = 0

func integrate(world, dt: float, pedal: float, steering: float, brake: bool, manual: bool):
	var pulling := manual and pedal>0 and speed>1.3 and not brake and on_ground
	wheelie = move_toward(wheelie,0.68 if pulling else 0.0,dt*1.7)
	if on_ground:
		var drive := 5.6*pedal-7.5*sin(pitch)
		if model.spec.get("assist",false) and pedal>0 and not brake:
			# Taper the motor out at 25 km/h. Gravity can still take you faster.
			drive += 3.6*(1-smoothstep(5.5,25.0/3.6,speed))
		speed = clampf(speed+drive*dt,-3.0,13.0*model.factor)
		speed = move_toward(speed,0,(14 if brake else 0.55+0.012*speed*speed)*dt)
		yaw += steering*clampf(speed*0.53,-1.6,2.2)*dt*(1-wheelie*0.65)
	lean = move_toward(lean,steering*minf(absf(speed)*0.06,0.43),dt*2.7)
	var dir := Vector3.FORWARD.rotated(Vector3.UP,yaw)
	var next := position+dir*speed*dt
	var bound: float = world.EXTENT-1
	if maxf(absf(next.x),absf(next.z))>bound:
		if absf(speed)>5:
			crash()
			return
		speed = 0
		next.x = clampf(next.x,-bound,bound)
		next.z = clampf(next.z,-bound,bound)
	var front: float = world.elevation(next+dir*axle)
	var back: float = world.elevation(next-dir*axle)
	var floor_y := maxf((front+back)*0.5+radius,world.elevation(next)+radius*0.67)
	var grade := atan2(front-back,2*axle)
	if speed>5 and grade>0.84 and front>position.y+radius:
		crash()
		return
	if on_ground and lift>1.0 and lift>speed*tan(grade)+0.15:
		on_ground = false
	lift -= 15*dt
	next.y += lift*dt
	var impact := 0.0
	if next.y<=floor_y or (on_ground and next.y-floor_y<0.018):
		next.y = floor_y
		if not on_ground:
			impact = maxf(0,speed*sin(grade)-lift*cos(grade))
			var mismatch := absf(pitch+wheelie-grade)
			if impact>9.5+model.spec.shock*9 or (impact>5 and mismatch>0.94):
				position = next
				crash()
				return
		on_ground = true
		lift = clampf(speed*tan(grade),-6,7.5)
		pitch = lerpf(pitch,grade,1-exp(-27*dt))
	else:
		on_ground = false
		pitch = move_toward(pitch,clampf(atan2(lift,maxf(absf(speed),1)),-0.6,0.6),dt*1.9)
	suspend(dt,impact,grade,brake)
	position = next
	for hub in model.wheels:
		hub.rotation.x -= speed*dt/radius
	if pedal!=0 and on_ground: crank += speed*dt*1.3

func update_pose(world):
	rotation = Vector3(pitch,yaw,lean)
	var fall := smoothstep(0,0.72,fall_time)
	# Rotate around the rear contact point during a wheelie.
	model.rotation = Vector3(wheelie,0,fall*1.45)
	model.position = Vector3(0,axle*sin(wheelie)-radius*fall*0.64,axle*(1-cos(wheelie)))
	model.pose(compression.x,compression.y,crank,fall)
	var behind := Vector3.BACK.rotated(Vector3.UP,yaw)
	var target := position+Vector3.UP*0.72-behind*1.3
	var cam := position+(behind*3.85+Vector3.UP*2.05)*lerpf(0.66,1,model.factor)
	cam += Vector3.RIGHT.rotated(Vector3.UP,yaw)*wheelie*1.8*model.factor
	# Lift the chase camera over the feature just ridden.
	for j in range(1,9):
		var t := j/8.0
		var check := (position+Vector3.UP*1.2).lerp(cam,t)
		cam.y += maxf(0,world.elevation(check)+0.35-check.y)/t
	chase.position = cam
	chase.look_at(target)
