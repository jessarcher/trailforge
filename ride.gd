extends Node3D

const Model = preload("res://bike_model.gd")
var model := Model.new()
var axle: float
var radius: float
var compression := Vector2.ZERO
const GRAVITY := 9.81
const STEP := 1.0/240
var accumulator := 0.0
var contact := [true,true]
var travel := Vector2.ZERO
var pitch_rate := 0.0
var weight := 0.0
var weight_target := 0.0
var crouch := 0.0
var air_time := 0.0
var spin := 0.0
var spin_rate := 0.0
var whip := 0.0
var max_whip := 0.0
var trick := ""
var trick_time := 0.0
var lift_effort := 0.0
var camera_side := 0.0
var reason := ""
var slip := 0.0
var balance := false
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
		travel = Vector2(model.spec.fork,model.spec.shock)
		accumulator = 0
		contact = [true,true]
		pitch_rate = 0
		weight = 0
		weight_target = 0
		crouch = 0
		slip = 0
		air_time = 0
		spin = 0
		spin_rate = 0
		whip = 0
		max_whip = 0
		trick_time = 0
		trick = ""
		lift_effort = 0
		camera_side = 0
		reason = ""
		balance = false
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

func crash(cause := "Wipeout"):
	crashed = true
	reason = cause
	spin = wrapf(spin,-PI,PI)
	speed = 0
	wheelie = 0
	lean = 0

func hop():
	if not on_ground or crashed: return
	on_ground = false
	contact = [false,false]
	lift = maxf(0,lift)+3.25+crouch*1.05
	position.y += maxf(compression.x,compression.y)+0.02
	compression = Vector2.ZERO
	pitch_rate += 0.42

# Integrate at fixed intervals so a slow render frame can't skip a lip.
func advance(world, dt: float, pedal: float, steering: float, brake: bool, manual := false, pump := false, front_brake := false, rear_brake := false, flip := 0.0):
	accumulator += dt
	while accumulator+1e-9>=STEP:
		accumulator -= STEP
		if crashed:
			fall_time += STEP
			spin = move_toward(spin,0,STEP*8)
			whip = move_toward(whip,0,STEP*4)
			continue
		integrate(world,pedal,steering,brake or front_brake,brake or rear_brake,manual,pump,flip)
	update_pose(world)

# The circular tyre rolls over the highest supporting sample under its arc.
# Return axle height and the local grade at the point of contact.
func tyre(world, p: Vector3, dir: Vector3) -> Vector2:
	var at := p
	var y: float = world.elevation(p)+radius
	for f in [-0.8,-0.45,0.45,0.8]:
		var q: Vector3 = p+dir*(radius*f)
		var h: float = world.elevation(q)+radius*sqrt(1.0-f*f)
		if h>y:
			at = q
			y = h
	var run := dir*0.09
	return Vector2(y,(world.elevation(at+run)-world.elevation(at-run))/0.18)

# Spin around the rider's centre of mass independently of the ballistic
# trajectory. Tucking speeds rotation. Opening up brakes it before touchdown.
func tweak(steering: float, flip: float):
	var stick := flip
	if stick==0:
		stick = signf(weight)*smoothstep(0.46,0.93,absf(weight))
	var limit := 8.35+crouch*1.7
	spin_rate = move_toward(spin_rate,stick*limit,STEP*(48 if stick!=0 else 56))
	spin += spin_rate*STEP
	whip = move_toward(whip,steering*1.08,STEP*(3.8 if steering!=0 else 5.2))
	max_whip = maxf(max_whip,absf(whip))

func touchdown(grade: float):
	var turns := roundi(spin/TAU)
	var error := wrapf(pitch+spin-grade,-PI,PI)
	if absf(whip)>0.68:
		crash("Landed sideways")
	elif absf(spin)>0.1 and (absf(error)>0.81 or absf(spin_rate)>7.5 and absf(error)>0.45):
		crash("Missed the rotation")
	if not crashed and (turns!=0 or max_whip>0.53):
		trick = "Backflip" if turns>0 else "Front flip"
		if absi(turns)>1: trick += " ×%d" % absi(turns)
		if turns==0: trick = "Whip"
		elif max_whip>0.53: trick += " + whip"
		trick_time = 1.8
	spin = wrapf(spin,-PI,PI)
	spin_rate = 0
	max_whip = 0

func integrate(world, pedal: float, steering: float, front_brake: bool, rear_brake: bool, manual: bool, pump: bool, flip: float):
	trick_time = maxf(0,trick_time-STEP)
	var dir := Vector3.FORWARD.rotated(Vector3.UP,yaw)
	var right := dir.cross(Vector3.UP)
	var braking := front_brake or rear_brake
	weight_target = move_toward(weight_target,0,STEP*0.85)
	weight = move_toward(weight,weight_target,STEP*4)
	var prior := crouch
	crouch = move_toward(crouch,1 if pump else 0,STEP*4)
	# Crouching unweights the bike. Extending pushes into the downslope.
	var pump_load := (prior-crouch)/STEP*1.65
	var pulling := manual and speed>1.25 and not braking
	lift_effort = move_toward(lift_effort,1 if pulling and on_ground else 0,STEP*(5 if pulling else 9))
	var reach := axle*cos(pitch)
	var rise := axle*sin(pitch)
	var support := 0.0
	var thrust := 0.0
	var torque := 0.0
	var rear_grade := 0.0
	var was_grounded := on_ground
	var was_rear: bool = contact[1]
	for i in 2:
		var side := 1.0 if i==0 else -1.0
		var hub := position+dir*reach*side
		var ground := tyre(world,hub,dir)
		var slope := ground.y
		if i==1: rear_grade = atan(slope)
		var depth := ground.x-position.y-side*rise
		var closing := speed*slope-lift-side*pitch_rate*(reach+rise*slope)
		var normal_speed := closing/sqrt(1+slope*slope)
		var struck: bool = not contact[i] or not was_grounded
		contact[i] = depth>=-0.001 and (depth>0 or closing>=0)
		compression[i] = clampf(depth,0,travel[i])
		if not contact[i]: continue
		if not was_grounded:
			# Classify an unfinished trick on the first tyre strike, before
			# testing the force of the landing at either wheel.
			touchdown(atan(slope))
			if crashed: return
			was_grounded = true
		var mismatch := absf(wrapf(pitch+spin-atan(slope),-PI,PI))
		if struck and (normal_speed>8.2+travel[i]*14 or (normal_speed>4.8 and mismatch>0.96)):
			crash("Nose first" if i==0 and mismatch>0.8 else "Hard landing")
			return
		if normal_speed>6.2 and absf(slope)>1.45 and slope*speed>0:
			crash("Hit a wall")
			return
		# Force per unit mass. At rest each wheel supports half the weight.
		# A rigid end has only a short compliant tyre, no suspension travel.
		var sag := maxf(0.008,travel[i]*0.25)
		var stiffness := 0.5*GRAVITY/sag
		var damping := sqrt(2*stiffness)*0.67
		var force := stiffness*maxf(0,depth)+damping*closing
		var excess := depth-travel[i]-0.012
		if excess>0:
			force += 2700*excess+maxf(0,closing)*30
		force = clampf(force/(1+slope*slope),0,220)
		support += force
		thrust -= force*slope
		torque += side*force*(reach+rise*slope)
	on_ground = contact[0] or contact[1]
	var drive := 0.0
	var resistance := 0.0
	if on_ground:
		spin = move_toward(spin,0,STEP*5)
		whip = move_toward(whip,0,STEP*6)
		air_time = 0
		if contact[1] and not braking:
			drive = 5.6*pedal
			if model.spec.get("assist",false) and pedal>0:
				drive += 3.6*(1-smoothstep(5.5,25.0/3.6,speed))
		if front_brake and contact[0]: resistance += 9.0
		if rear_brake and contact[1]: resistance += 5.0
		# The centre of mass moves forward under braking and back on acceleration.
		torque += axle*(drive*0.42-signf(speed)*resistance*0.61+weight*5.5)
		var bank: float = (world.elevation(position+right*0.27)-world.elevation(position-right*0.27))/0.54
		var requested := steering*clampf(speed*0.53,-1.6,2.2)
		var grip := clampf(9.5+signf(steering)*bank*8-resistance*0.28,3,18)
		var turn := clampf(requested,-grip/maxf(1,absf(speed)),grip/maxf(1,absf(speed)))
		if not contact[0]: turn *= 0.32
		yaw += turn*STEP
		slip = move_toward(slip,(requested-turn)*absf(speed)*0.11,STEP*5)
		lean = move_toward(lean,atan(turn*speed/GRAVITY),STEP*3.4)
	else:
		air_time += STEP
		tweak(steering,flip)
		lean = move_toward(lean,0,STEP)
	var inertia := maxf(0.17,1.55*axle*axle)
	balance = pulling and contact[1]
	if balance:
		# Rider and drive torques about the rear hub. Leverage fades as
		# the front lifts, and the pedal stroke pulses twice per revolution.
		var angle := pitch-rear_grade
		var leverage := cos(angle)
		var cadence := 1.0+0.24*sin(crank*2)
		var drive_moment := drive*cadence*0.29
		var body := lift_effort*(1.39-1.17*angle)+weight*1.25
		var gravity := (0.94*leverage-0.66*sin(angle))*lift_effort
		var correction := 0.57*lift_effort-1.44*angle
		var effort := GRAVITY*(body+correction-gravity)+drive_moment
		torque = inertia*(effort*0.63/axle-pitch_rate*5.9)
	elif not on_ground:
		torque = inertia*(weight*3.2-0.7-pitch_rate*1.7)
	else:
		if rear_brake and contact[1] and not contact[0]:
			torque -= inertia*5.5
		torque -= inertia*pitch_rate*2.4
	pitch_rate = clampf(pitch_rate+STEP*torque/inertia,-4.2,4.2)
	pitch += pitch_rate*STEP
	wheelie = maxf(0,pitch-rear_grade) if contact[1] and not contact[0] else 0.0
	if absf(pitch)>1.38 or (wheelie>1.21 and was_rear and balance):
		crash("Looped out" if pitch>0 else "Over the bars")
		return
	var side_view := 2.45 if absf(spin)>0.12 and not on_ground else clampf(wheelie*2,0,1.7)
	camera_side = move_toward(camera_side,side_view,STEP*5)
	lift += STEP*(support-GRAVITY-(pump_load if on_ground else 0.0))
	speed += STEP*(thrust+drive)
	speed = move_toward(speed,0,STEP*(resistance+0.012*speed*speed+(0.48 if on_ground else 0.0)))
	speed = clampf(speed,-4,16*model.factor)
	var next := position+(dir*speed+Vector3.UP*lift+right*slip)*STEP
	var bound: float = world.EXTENT-1
	if maxf(absf(next.x),absf(next.z))>bound:
		if absf(speed)>5:
			crash("Trail boundary")
			return
		speed = 0
		slip = 0
		next.x = clampf(next.x,-bound,bound)
		next.z = clampf(next.z,-bound,bound)
	position = next
	for hub in model.wheels:
		hub.rotation.x -= speed*STEP/radius
	if pedal!=0 and on_ground: crank += speed*STEP*1.3

func update_pose(world):
	# Physics follows the sprung frame. Render hubs at their contact heights.
	rotation = Vector3(pitch+atan2(compression.x-compression.y,2*axle),yaw,lean)
	var fall := smoothstep(0,0.72,fall_time)
	var pivot := Vector3.UP*0.52*model.factor
	var twist := Basis(Vector3.RIGHT,spin)*Basis(Vector3.UP,whip)*Basis(Vector3.BACK,fall*1.45+whip*0.43)
	model.basis = twist.scaled(Vector3.ONE*model.factor)
	model.position = pivot-twist*pivot+Vector3.UP*((compression.x+compression.y)*0.5-radius*fall*0.64)
	var pull := lift_effort*0.66 if on_ground else 0.0
	model.pose(compression.x,compression.y,crank,fall,clampf(weight+pull,-1,1),crouch)
	var behind := Vector3.BACK.rotated(Vector3.UP,yaw)
	var target := position+Vector3.UP*0.72-behind*1.3
	var cam := position+(behind*3.85+Vector3.UP*2.05)*lerpf(0.66,1,model.factor)
	cam += Vector3.RIGHT.rotated(Vector3.UP,yaw)*camera_side*model.factor
	# Lift the chase camera over the feature just ridden.
	for j in range(1,9):
		var t := j/8.0
		var check := (position+Vector3.UP*1.2).lerp(cam,t)
		cam.y += maxf(0,world.elevation(check)+0.35-check.y)/t
	chase.position = cam
	chase.look_at(target)
