extends Node3D

const Wipeout = preload("res://wipeout.gd")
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
var charging := false
var preload_amount := 0.0
var landing := 0.0
var landing_rate := 0.0
var squat := 0.0
var counterlean := 0.0
var gaze := 0.0
var whip_rate := 0.0
var air_time := 0.0
var spin := 0.0
var spin_rate := 0.0
var whip := 0.0
var max_whip := 0.0
var trick := ""
var trick_time := 0.0
var lift_effort := 0.0
var camera_side := 0.0
var drift_view := 0.0
var reason := ""
var slip := 0.0
var pressure := Vector2.ZERO
var rolling := Vector2.ZERO
var skid := 0.0
var steer_angle := 0.0
var bar_angle := 0.0
var held_at_launch := 0.0
var safe_position := Vector3.ZERO
var safe_yaw := 0.0
var wipeout: Wipeout
var dust := CPUParticles3D.new()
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
	var dirt := SphereMesh.new()
	dirt.radius = 0.022
	dirt.height = 0.035
	dirt.radial_segments = 5
	dirt.rings = 2
	var clay := StandardMaterial3D.new()
	clay.albedo_color = Color("aa7043")
	dirt.material = clay
	dust.mesh = dirt
	dust.emitting = false
	dust.local_coords = false
	dust.amount = 55
	dust.lifetime = 0.36
	dust.direction = Vector3(0,1,0.6)
	dust.spread = 45
	dust.initial_velocity_min = 0.7
	dust.initial_velocity_max = 2.2
	dust.scale_amount_min = 0.32
	dust.gravity = Vector3.DOWN*9.81
	add_child(dust)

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
		reset_motion(world)
	chase.make_current()

func recover(world):
	position = safe_position
	yaw = safe_yaw
	reset_motion(world)

func reset_motion(world):
	wipeout = null
	pressure = Vector2.ZERO
	rolling = Vector2.ZERO
	skid = 0
	steer_angle = 0
	bar_angle = 0
	crank = PI/2
	held_at_launch = 0
	safe_position = position
	safe_yaw = yaw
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
	cancel_hop()
	landing = 0
	landing_rate = 0
	counterlean = 0
	squat = 0
	gaze = 0
	whip_rate = 0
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
	drift_view = 0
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

func crash(cause := "Wipeout"):
	if crashed: return
	cancel_hop()
	crashed = true
	wipeout = Wipeout.new(self,cause)
	reason = cause
	spin = wrapf(spin,-PI,PI)
	speed = 0
	wheelie = 0
	lean = 0

func begin_hop():
	if on_ground and not crashed: charging = true

func cancel_hop():
	charging = false
	preload_amount = 0

func release_hop():
	if charging and on_ground and not crashed: hop()
	else: cancel_hop()

func hop():
	if not on_ground or crashed: return
	on_ground = false
	contact = [false,false]
	# Take the existing upward velocity off a lip with us. A flat-ground
	# hop tops out around half a metre, even with the rider tucked.
	lift = maxf(0,lift)+2.05+1.02*preload_amount
	position.y += maxf(compression.x,compression.y)+0.02
	compression = Vector2.ZERO
	pitch_rate += 0.42+0.22*preload_amount
	cancel_hop()

# Integrate at fixed intervals so a slow render frame can't skip a lip.
func advance(world, dt: float, pedal: float, steering: float, brake: bool, manual := false, pump := false, front_brake := false, rear_brake := false):
	accumulator += dt
	while accumulator+1e-9>=STEP:
		accumulator -= STEP
		if crashed:
			fall_time += STEP
			wipeout.advance(world,STEP)
			continue
		integrate(world,pedal,steering,brake or front_brake,brake or rear_brake,manual,pump)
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
	# A tuck reduces rotational inertia. Opening up slows the rotation
	# progressively so a rider needs to set up for the landing early.
	var limit := 4.45+0.85*crouch
	spin_rate = move_toward(spin_rate,flip*limit,STEP*(18 if flip!=0 else 21))
	spin += spin_rate*STEP
	# Sweep the rear end around the hips and ease back into line.
	var target := steering*0.94
	var rate := clampf((target-whip)*6,-2.15,2.15)
	whip_rate = move_toward(whip_rate,rate,STEP*14)
	whip += whip_rate*STEP
	max_whip = maxf(max_whip,absf(whip))

func touchdown(grade: float):
	var turns := roundi(spin/TAU)
	var error := wrapf(pitch+spin-grade,-PI,PI)
	if absf(whip)>0.68:
		crash("Landed sideways")
	elif absf(spin)>0.1 and (absf(error)>0.81 or absf(spin_rate)>4.0 and absf(error)>0.45):
		crash("Missed the rotation")
	if crashed: return
	# Touching down partway through a whip scrubs speed as the tyres
	# recover lateral grip. Preserve the incoming velocity in world space.
	if absf(whip)>0.01:
		yaw += whip
		var velocity := Vector2(speed,slip).rotated(whip)
		speed = velocity.x
		slip = velocity.y
		whip = 0
	if turns!=0 or max_whip>0.53:
		trick = "Backflip" if turns>0 else "Front flip"
		if absi(turns)>1: trick += " ×%d" % absi(turns)
		if turns==0: trick = "Whip"
		elif max_whip>0.53: trick += " + whip"
		trick_time = 1.8
	spin = wrapf(spin,-PI,PI)
	whip_rate = 0
	spin_rate = 0
	max_whip = 0

func integrate(world, pedal: float, steering: float, front_brake: bool, rear_brake: bool, manual: bool, pump: bool):
	trick_time = maxf(0,trick_time-STEP)
	var dir := Vector3.FORWARD.rotated(Vector3.UP,yaw)
	var right := dir.cross(Vector3.UP)
	var braking := front_brake or rear_brake
	weight_target = move_toward(weight_target,0,STEP*0.85)
	weight = move_toward(weight,weight_target,STEP*4)
	if charging: preload_amount = minf(1,preload_amount+STEP*2.8)
	# The rider's legs are a second spring above the bike suspension.
	landing_rate += STEP*(-170*landing-21*landing_rate)
	landing = clampf(landing+STEP*landing_rate,0,1)
	if landing==0: landing_rate = maxf(0,landing_rate)
	var prior := crouch
	crouch = move_toward(crouch,1 if pump else 0,STEP*4)
	# Crouching unweights the bike. Extending pushes into the downslope.
	var pump_load := (prior-crouch)/STEP*1.65
	var pulling := manual and speed>1.25 and not braking
	lift_effort = move_toward(lift_effort,1 if pulling and on_ground else 0,STEP*(5 if pulling else 9))
	var reach := axle*cos(pitch)
	var rise := axle*sin(pitch)
	var support := 0.0
	var front_load := 0.0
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
			if air_time>0.08:
				landing_rate = clampf(normal_speed*4.6,0,31)
			touchdown(atan(slope))
			if crashed: return
			dir = Vector3.FORWARD.rotated(Vector3.UP,yaw)
			right = dir.cross(Vector3.UP)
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
		if i==0: front_load = force
		support += force
		thrust -= force*slope
		torque += side*force*(reach+rise*slope)
	on_ground = contact[0] or contact[1]
	if not on_ground and charging: cancel_hop()
	var drive := 0.0
	var resistance := 0.0
	pressure = pressure.move_toward(Vector2(float(front_brake),float(rear_brake)),STEP*9)
	if on_ground:
		held_at_launch = pedal
		if contact[0] and contact[1] and absf(pitch)<0.35 and absf(lift)<1.8 and skid<0.2:
			# Keep the last rideable spot before a lip or a long slide.
			if safe_position.distance_to(position)>2 and maxf(absf(position.x),absf(position.z))<world.EXTENT-3:
				safe_position = position
				safe_yaw = yaw
		spin = move_toward(spin,0,STEP*5)
		whip = move_toward(whip,0,STEP*6)
		air_time = 0
		if contact[1] and not braking:
			# Power-limited pedalling at speed, with a slight cadence pulse.
			var effort := minf(1,7.5/maxf(absf(speed),0.01)) if speed*pedal>0 else 1.0
			drive = 5.6*pedal*effort*(1+0.09*sin(2*crank))
			if model.spec.get("assist",false) and pedal>0:
				drive += 3.6*(1-smoothstep(5.5,25.0/3.6,speed))
		# Brake traction follows the load on each tyre. The rear unloads
		# under deceleration and can lock after sustained brake input.
		var load_ratio := clampf(front_load/maxf(support,0.1),0,1)
		var load := minf(support,GRAVITY*1.35)
		var lock := pressure.y*smoothstep(1.5,4.5,absf(speed)) if contact[1] else 0.0
		skid = move_toward(skid,lock,STEP*(3.4 if lock>skid else 5.0))
		resistance = load*(pressure.x*load_ratio*1.22+pressure.y*(1-load_ratio)*(0.98-skid*0.34))
		# The centre of mass moves forward under braking and back on acceleration.
		torque += axle*(drive*0.42-signf(speed)*resistance*0.61+weight*5.5)
		var bank: float = (world.elevation(position+right*0.27)-world.elevation(position-right*0.27))/0.54
		var turn := corner(steering,bank,load_ratio)
		dir = dir.rotated(Vector3.UP,turn*STEP)
		right = dir.cross(Vector3.UP)
	else:
		air_time += STEP
		# Holding the pedal off a lip should not start a front flip.
		if pedal!=held_at_launch: held_at_launch = 0
		tweak(steering,0 if pedal==held_at_launch else -pedal)
		bar_angle = lerpf(bar_angle,-whip*0.48,STEP*11)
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
		torque = inertia*(-0.7-pitch_rate*1.7)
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
	# Hips stay over the contact patch, shoulders follow the turn more
	# slowly than the bike. Look ahead through the corner.
	squat = move_toward(squat,maxf(preload_amount,crouch*0.8),STEP*6.4)
	var relief := lean*0.56+whip*0.33
	counterlean = lerpf(counterlean,relief,STEP*11)
	gaze = lerpf(gaze,steering*0.39*smoothstep(0,4,absf(speed)) if on_ground else -whip*0.42,STEP*8)
	# Track the line of travel during a slide so the rider can see the
	# rear step out and aim at the exit while countersteering.
	var offset := atan2(slip,maxf(2,speed)) if on_ground and speed>0 else 0.0
	drift_view = lerpf(drift_view,offset,STEP*9)
	lift += STEP*(support-GRAVITY-(pump_load+preload_amount*3.4 if on_ground else 0.0))
	speed += STEP*(thrust+drive)
	speed = move_toward(speed,0,STEP*(resistance+0.012*speed*speed+(0.48 if on_ground else 0.0)))
	speed = clampf(speed,-4,16*model.factor)
	if on_ground and absf(speed)<0.01: slip = 0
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
	for i in 2:
		var drag := pressure.x*0.12 if i==0 else skid
		if contact[i]:
			rolling[i] = speed*(1-drag)
		else:
			rolling[i] = move_toward(rolling[i],0,STEP*(0.2+32*pressure[i]))
		model.wheel_spin[i].rotation.x -= rolling[i]*STEP/radius
	if pedal!=0 and on_ground and not braking:
		crank += rolling.y*STEP*1.3
	else:
		# Coast with level feet. Drop the outside pedal in a deep turn.
		var outside := clampf(lean*1.65,-1.32,1.32) if on_ground else 0.0
		var level := PI/2 if sin(crank)>=0 else -PI/2
		crank = rotate_toward(crank,level+signf(level)*outside,STEP*5)

func corner(steering: float, bank: float, front_share: float) -> float:
	# Bicycle steering geometry at low speeds, limited by lateral grip
	# at speed. Trail braking loads the front, a skid rotates the rear out.
	var trail := pressure.x*front_share
	steer_angle = move_toward(steer_angle,steering*(0.54+0.18*trail),STEP*3.8)
	var request := speed*tan(steer_angle)/(2*axle)
	var grip := clampf(9.5+signf(steer_angle)*bank*8,3,18)
	var limit := minf(2.45,grip/maxf(1,absf(speed)))
	var turn := clampf(request,-limit,limit)*(1+0.32*trail+0.58*skid)
	if not contact[0]: turn *= 0.32
	var target := atan(2*axle*turn/speed) if absf(speed)>0.4 else steer_angle
	target -= 0.8*atan2(slip,maxf(2,absf(speed)))
	bar_angle = move_toward(bar_angle,clampf(target,-0.59,0.59),STEP*3.8)
	yaw += turn*STEP
	# Resolve the existing velocity in the new frame before applying
	# tyre friction. This carries momentum outward instead of snapping
	# the travel direction to the bars.
	var velocity := Vector2(speed,slip).rotated(turn*STEP)
	var lateral := grip*(1.14+0.35*trail-0.20*skid)
	speed = velocity.x
	slip = move_toward(velocity.y,0,STEP*lateral)
	slip = clampf(slip,-absf(speed)*0.75,absf(speed)*0.75)
	lean = move_toward(lean,atan(clampf(turn*speed,-lateral,lateral)/GRAVITY),STEP*3.4)
	return turn

func update_pose(world):
	dust.emitting = not crashed and contact[1] and skid>0.48 and absf(speed)>2
	if dust.emitting:
		var hub := position+Vector3.BACK.rotated(Vector3.UP,yaw)*axle
		hub.y = world.elevation(hub)+0.035
		dust.global_transform = Transform3D(Basis(Vector3.UP,yaw),hub)
	if crashed:
		wipeout.draw(self,world)
		return
	# Physics follows the sprung frame. Render hubs at their contact heights.
	rotation = Vector3(pitch+atan2(compression.x-compression.y,2*axle),yaw,lean)
	var pivot := Vector3.UP*0.52*model.factor
	var twist := Basis(Vector3.RIGHT,spin)*Basis(Vector3.UP,whip)*Basis(Vector3.BACK,whip*0.43)
	model.basis = twist.scaled(Vector3.ONE*model.factor)
	model.position = pivot-twist*pivot+Vector3.UP*((compression.x+compression.y)*0.5)
	# A tilted wheel's vertical radius is shorter. Keep tyres on the trail.
	model.position -= basis.inverse()*Vector3.UP*(radius*(1-cos(lean)))
	var pull := lift_effort*0.66 if on_ground else 0.0
	var fold := clampf(squat+landing+0.08*pressure.x,0,1.1)
	model.steer(bar_angle)
	model.pose(compression.x,compression.y,crank,0,clampf(weight+pull-0.19*pressure.x,-1,1),
		fold,0,counterlean,gaze,whip)
	var behind := Vector3.BACK.rotated(Vector3.UP,yaw-drift_view)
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
