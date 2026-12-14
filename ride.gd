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
# Horizontal span, peak clearance under the bike and elapsed seconds.
signal jump_landed(result: Vector3)
signal spin_landed(degrees: int)
signal motion_reset
const MIN_FLIGHT := 0.08
var flight := Vector3.ZERO
var takeoff := Vector2.ZERO
var pending_jump := Vector3.ZERO
var settle_time := 0.0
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
const Rider = preload("res://rider_mass.gd")
var rider := Rider.new()
var frame_accel := Vector3.ZERO
var grip_remaining := 1.0
var tyre_grip := Vector2.ONE
var roll_rate := 0.0
var gyro := 0.0
var previous_steering := 0.0
var steer_impulse := 0.0
var spin_momentum := 0.0
var launch_rate := 0.0
var fakie := false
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
var downhill := false
var steer_input := 0.0
var turn_preview := 0.0
var summit_run := false
var spec_power := 1.0
var spec_grip := 1.0
var spec_stop := 1.0
var spec_roll := 1.0
var spec_hop := 1.0
var spec_spring := 1.0
var spec_return := 1.0
var spec_turn := 1.0
var spec_recovery := 1.0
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

func mount(world, index: int, colours: Array, person := 0, fit := 1):
	summit_run = world.map_id==world.BigAir.MAP
	var changed: bool = model.spec!=Model.BIKES[index] or model.fit!=fit
	model.configure(index,colours,person,fit)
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
	flight = Vector3.ZERO
	pending_jump = Vector3.ZERO
	settle_time = 0
	motion_reset.emit()
	wipeout = null
	pressure = Vector2.ZERO
	rolling = Vector2.ZERO
	rider = Rider.new()
	frame_accel = Vector3.ZERO
	roll_rate = 0
	gyro = 0
	steer_input = 0
	turn_preview = 0
	previous_steering = 0
	steer_impulse = 0
	spin_momentum = 0
	launch_rate = 0
	fakie = false
	grip_remaining = 1
	tyre_grip = Vector2.ONE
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
	flight = Vector3.ZERO
	pending_jump = Vector3.ZERO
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
	# A compressed rider can push against the rising face of a lip. Fade
	# the extra impulse on flat ground, on a downslope and at low speed.
	var pop := smoothstep(0.25,1.24,lift)*smoothstep(4.,9.,speed)*preload_amount
	lift = maxf(0,lift)+(2.05+1.02*preload_amount+0.73*pop)*spec_hop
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
		var before := position
		integrate(world,pedal,steering,brake or front_brake,brake or rear_brake,manual,pump)
		if not crashed: track_jump(world,before)
	update_pose(world)

# Sample on physics ticks so a slow frame cannot skip a takeoff or peak.
func track_jump(world, before: Vector3):
	if not on_ground:
		if flight.z==0: takeoff = Vector2(before.x,before.z)
		flight.x = takeoff.distance_to(Vector2(position.x,position.z))
		flight.y = maxf(flight.y,position.y-radius-world.elevation(position))
		flight.z = air_time
	elif flight.z>0:
		# Ignore tyre chatter. Give the second wheel time to touch down
		# before awarding records, in case the landing causes a wipeout.
		if flight.z>=MIN_FLIGHT:
			pending_jump = flight
			settle_time = 0.075
		flight = Vector3.ZERO
	if pending_jump.z>0:
		settle_time -= STEP
		if settle_time<=0:
			jump_landed.emit(pending_jump)
			pending_jump = Vector3.ZERO

# The circular tyre rolls over the highest supporting sample under its arc.
# Return axle height, longitudinal grade and cross slope.
func tyre(world, p: Vector3, dir: Vector3, berm := false) -> Vector3:
	var at := p
	var y: float = world.elevation(p)+radius
	for f in [-0.86,-0.60,-0.32,0.32,0.60,0.86]:
		var q: Vector3 = p+dir*(radius*f)
		var h: float = world.elevation(q)+radius*sqrt(1.0-f*f)
		if h>y:
			at = q
			y = h
	# The tyre shoulders can ride up a bank before the centre. A small
	# amount of casing compliance softens high-frequency chatter.
	var half_width := 0.032*model.factor
	var across := dir.cross(Vector3.UP)*half_width
	var left: float = world.elevation(at-across)
	var right: float = world.elevation(at+across)
	var centre: float = world.elevation(at)
	y += maxf(0,maxf(left,right)-centre-half_width*0.31)*0.74
	# Average the bank normal over the tyre contact patch. Keep the
	# existing short samples at takeoffs so the lip stays crisp.
	if berm:
		var patch := dir*0.16
		var cross_patch := dir.cross(Vector3.UP)*0.10
		var grade: float = (world.elevation(at+patch)-world.elevation(at-patch))/0.32
		var cross_grade: float = (world.elevation(at+cross_patch)-world.elevation(at-cross_patch))/0.20
		return Vector3(y,grade,cross_grade)
	var run := dir*0.085
	var slope: float = (world.elevation(at+run)-world.elevation(at-run))/0.17
	return Vector3(y,slope,(right-left)/(2*half_width))

func tweak(steering: float, flip: float):
	# Allow new trick inputs throughout the flight. Tucking still speeds up flips.
	if air_time<=STEP*1.1:
		launch_rate = clampf(pitch_rate,-1.5,1.5)
	var inertia := 1.0-0.16*crouch
	if flip!=0:
		var launch := clampf(launch_rate*0.18+rider.velocity.z*0.26,-0.45,0.45)
		spin_momentum = move_toward(spin_momentum,flip*4.45+launch,STEP*18)
	else:
		spin_momentum = move_toward(spin_momentum,0,STEP*21)
	spin_rate = spin_momentum/inertia
	spin += spin_rate*STEP
	# Brief taps whip the tail and spring back. Hold to spin freely about
	# the hips, independent of the direction of travel and the chase camera.
	var rate := steering*5.0
	if steering==0 and max_whip<1.35:
		rate = clampf(-whip*9,-4,4)
	whip_rate = move_toward(whip_rate,rate,STEP*22)
	whip += whip_rate*STEP
	max_whip = maxf(max_whip,absf(whip))

func touchdown(grade: float):
	var turns := roundi(spin/TAU)
	var error := wrapf(pitch+spin-grade,-PI,PI)
	var halves := roundi(whip/PI)
	var residual := whip-halves*PI
	if absf(residual)>0.78:
		crash("Landed sideways")
	elif absf(spin)>0.1 and (absf(error)>0.93 or absf(spin_rate)>4.0 and absf(error)>0.53):
		crash("Missed the rotation")
	if crashed: return
	# Keep the simulation axes travel-relative. Odd half turns put the
	# rider backwards on those axes until another 180 or a complete stop.
	if halves: spin_landed.emit(absi(halves)*180)
	if halves%2!=0: fakie = not fakie
	whip = residual
	# Let the tyres straighten a small whip without changing the line.
	# On larger landings preserve both world velocity and camera bearing
	# while the remaining skid gradually brings the chase view around.
	var redirect := signf(whip)*maxf(0,absf(whip)-deg_to_rad(10))
	if redirect!=0 and halves==0:
		yaw += redirect
		drift_view += redirect
		var velocity := Vector2(speed,slip).rotated(redirect)
		speed = velocity.x
		slip = velocity.y
		whip -= redirect
	speed *= 1.0-0.14*whip*whip
	steer_angle = 0
	steer_impulse = 0
	if turns!=0 or max_whip>0.53:
		trick = "Backflip" if turns>0 else "Front flip"
		if absi(turns)>1: trick += " ×%d" % absi(turns)
		var sideways := "%d°" % (absi(halves)*180) if halves else "Whip"
		if turns==0: trick = sideways
		elif max_whip>0.53: trick += " + "+sideways
		trick_time = 1.8
	spin = wrapf(spin,-PI,PI)
	whip_rate = 0
	spin_momentum = 0
	spin_rate = 0
	max_whip = 0

func integrate(world, pedal: float, steering: float, front_brake: bool, rear_brake: bool, manual: bool, pump: bool):
	trick_time = maxf(0,trick_time-STEP)
	if fakie and on_ground:
		if absf(speed)<0.25:
			fakie = false
			yaw += PI
			speed = -speed
			slip = -slip
			pitch = -pitch
			pitch_rate = -pitch_rate
			compression = Vector2(compression.y,compression.x)
			contact.reverse()
		else:
			manual = false
			if pedal>0: rear_brake = true
			pedal = 0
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
	var previous_crouch := crouch
	crouch = move_toward(crouch,1 if pump else 0,STEP*4)
	var stance := Vector3(lean,-maxf(crouch,preload_amount),weight+lift_effort*0.48)
	var reaction := rider.step(STEP,stance,frame_accel)
	var pump_load := clampf(-reaction.y*0.29+(previous_crouch-crouch)*1.55/STEP,-8,10)
	var pulling := manual and speed>1.25 and not braking
	lift_effort = move_toward(lift_effort,1 if pulling and on_ground else 0,STEP*(5 if pulling else 9))
	var reach := axle*cos(pitch)
	var rise := axle*sin(pitch)
	var support := 0.0
	var front_load := 0.0
	var bank_force := 0.0
	var rolling_drag := 0.0
	var has_surface: bool = world.has_method("tyre_surface")
	var thrust := 0.0
	var torque := 0.0
	var rear_grade := 0.0
	var was_grounded := on_ground
	var was_rear: bool = contact[1]
	for i in 2:
		var side := 1.0 if i==0 else -1.0
		var hub := position+dir*reach*side
		var berm: bool = world.has_method("on_berm") and world.on_berm(hub)
		var ground := tyre(world,hub,dir,berm)
		var slope := ground.y
		if i==1: rear_grade = atan(slope)
		var depth := ground.x-position.y-side*rise
		var closing := speed*slope+slip*ground.z-lift-side*pitch_rate*(reach+rise*slope)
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
		if struck and (normal_speed>9.25+travel[i]*14 or (normal_speed>5.45 and mismatch>1.05)):
			crash("Nose first" if i==0 and mismatch>0.8 else "Hard landing")
			return
		if normal_speed>7.0 and absf(slope)>1.45 and slope*speed>0:
			crash("Hit a wall")
			return
		# Force per unit mass. At rest each wheel supports half the weight.
		# A rigid end has only a short compliant tyre, no suspension travel.
		# On rigid bikes the rider's legs absorb the sharp part of the
		# impact. Keep that extra give out of the rendered fork travel.
		var give := maxf(travel[i],0.10*landing)
		var sag := maxf(0.008,give*0.25)
		var stiffness := 0.5*GRAVITY*spec_spring/sag
		# Separate compression and rebound damping and a progressive end stop.
		var damping := sqrt(2*stiffness)*(0.64 if closing>=0 else 0.73*spec_return)
		stiffness *= 1.0+0.24*smoothstep(0.55,1,depth/maxf(0.02,travel[i]))
		# Dampen the rebound across a bank and resolve the support along
		# its normal. A steep wall shouldn't kick the bike straight up.
		if berm and closing<0: damping *= 1.18
		var force := stiffness*maxf(0,depth)+damping*closing
		var excess := depth-give-0.012
		if excess>0:
			force += 2700*excess+maxf(0,closing)*30
		force = clampf(force/(1+slope*slope+(ground.z*ground.z*0.45 if berm else 0.0)),0,220)
		var surface: Vector2 = world.tyre_surface(hub) if has_surface else Vector2(1,0.24)
		tyre_grip[i] = surface.x*spec_grip
		rolling_drag += force*surface.y*spec_roll
		bank_force += force*ground.z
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
		if contact[0] and contact[1] and absf(pitch)<0.58 and absf(lift-speed*tan(pitch))<1.8 and skid<0.2:
			# Keep the last rideable spot before a lip or a long slide.
			if safe_position.distance_to(position)>2 and maxf(absf(position.x),absf(position.z))<world.EXTENT-3:
				safe_position = position
				safe_yaw = yaw
		spin = move_toward(spin,0,STEP*5)
		whip = move_toward(whip,0,STEP*1.55)
		air_time = 0
		if contact[1] and not braking:
			# Power-limited pedalling at speed, with a slight cadence pulse.
			var effort := 1.0/(1.0+pow(absf(speed)/4.7,2.2)) if speed*pedal>0 else 1.0
			if pedal<0 and speed<0: effort *= 1.0/(1+pow(speed/3.0,4))
			drive = 4.85*spec_power*pedal*effort*(1+0.09*sin(2*crank))
			if model.spec.get("assist",false) and pedal>0:
				drive += 3.6*(1-smoothstep(5.5,25.0/3.6,speed))
		# Brake traction follows the load on each tyre. The rear unloads
		# under deceleration and can lock after sustained brake input.
		var load_ratio := clampf(front_load/maxf(support,0.1),0,1)
		var load := minf(support,GRAVITY*1.35)
		var lock := pressure.y*smoothstep(1.5,4.5,absf(speed)) if contact[1] else 0.0
		skid = move_toward(skid,lock,STEP*(3.4 if lock>skid else 5.0))
		# Each contact has one friction circle shared by braking, drive
		# and lateral force. An unloaded wheel contributes no traction.
		var capacity := Vector2(load_ratio,1-load_ratio)*load*tyre_grip*1.32
		var brakes := Vector2(pressure.x*1.20*load_ratio,pressure.y*(1-load_ratio)*(0.98-skid*0.34))*load
		brakes = (brakes*spec_stop).min(capacity)
		resistance = brakes.x+brakes.y
		drive = clampf(drive,-capacity.y,capacity.y)
		var front_side := sqrt(maxf(0,capacity.x*capacity.x-brakes.x*brakes.x))
		var rear_side := sqrt(maxf(0,capacity.y*capacity.y-maxf(absf(drive),brakes.y)**2))
		grip_remaining = (front_side+rear_side)/maxf(0.1,load*1.32)
		torque += axle*(drive*0.42-signf(speed)*resistance*0.61+rider.offset.z*27)
		var bank := bank_force/maxf(0.1,support)
		var turn := corner(steering,bank,load_ratio)
		frame_accel = Vector3(-turn*speed,support-GRAVITY,-drive+signf(speed)*resistance)
		dir = dir.rotated(Vector3.UP,turn*STEP)
		right = dir.cross(Vector3.UP)
	else:
		frame_accel = Vector3.ZERO
		air_time += STEP
		# Holding the pedal off a lip should not start a front flip.
		if pedal!=held_at_launch: held_at_launch = 0
		tweak(steering,0 if pedal==held_at_launch else -pedal)
		bar_angle = lerpf(bar_angle,-sin(whip)*0.48,STEP*11)
		lean = move_toward(lean,0,STEP)
	var inertia := maxf(0.24,1.55*axle*axle)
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
		# Slowing a spinning wheel transfers its angular momentum to the frame.
		var wheel_loss := 0.0
		for i in 2:
			wheel_loss += signf(rolling[i])*minf(absf(rolling[i])/STEP,pressure[i]*32)
		torque = inertia*(-0.7-pitch_rate*1.7)-wheel_loss*radius*0.024
	else:
		if rear_brake and contact[1] and not contact[0]:
			torque -= inertia*5.5
		torque -= inertia*pitch_rate*2.4
	pitch_rate = clampf(pitch_rate+STEP*torque/inertia,-4.2,4.2)
	pitch += pitch_rate*STEP
	wheelie = maxf(0,pitch-rear_grade) if contact[1] and not contact[0] else 0.0
	if absf(pitch)>1.46 or (wheelie>1.28 and was_rear and balance):
		crash("Looped out" if pitch>0 else "Over the bars")
		return
	var side_view := 2.45 if absf(spin)>0.12 and not on_ground else clampf(wheelie*2,0,1.7)
	camera_side = move_toward(camera_side,side_view,STEP*5)
	# Hips stay over the contact patch, shoulders follow the turn more
	# slowly than the bike. Look ahead through the corner.
	squat = move_toward(squat,maxf(preload_amount,crouch*0.8),STEP*6.4)
	var relief := rider.offset.x*2.8+sin(whip)*0.33
	counterlean = lerpf(counterlean,relief,STEP*11)
	gaze = lerpf(gaze,steering*0.39*smoothstep(0,4,absf(speed)) if on_ground else -sin(whip)*0.42,STEP*8)
	# Track the line of travel during a slide so the rider can see the
	# rear step out and aim at the exit while countersteering.
	var offset := atan2(slip,maxf(2,speed)) if on_ground and speed>0 else 0.0
	drift_view = move_toward(drift_view,offset,STEP*minf(1.65,9*absf(offset-drift_view)))
	lift += STEP*(support-GRAVITY-(pump_load+preload_amount*3.4 if on_ground else 0.0))
	speed += STEP*(thrust+drive)
	# No speed limiter. The trail gradient, available power, rolling
	# resistance and quadratic air drag determine the eventual speed.
	var drag_area := 0.0062+0.0048*smoothstep(6.0,16.0,absf(speed))
	# Summit Send has its own calibrated run-in resistance and landing zone.
	if summit_run: drag_area = 0.0041
	var drag_force := drag_area*(1.0-0.13*crouch)*speed*speed
	speed = move_toward(speed,0,STEP*(resistance+drag_force+rolling_drag/maxf(0.1,support)))
	if on_ground and absf(speed)<0.01: slip = 0
	var next := position+(dir*speed+Vector3.UP*lift+right*slip)*STEP
	var bound: float = world.EXTENT-1
	var leading := dir*reach*signf(speed)
	if world.has_method("tree_contact") and (world.tree_contact(next+leading,0.22) or world.tree_contact(next,0.21)):
		if absf(speed)>4.2:
			var rock: bool = world.grounds.collision(next+leading,0.22)>=0 or world.grounds.collision(next,0.21)>=0
			crash("Rock strike" if rock else "Tree strike")
			return
		next.x = position.x
		next.z = position.z
		speed = 0
		slip = 0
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
		var drag := pressure.x*0.12 if i==0 else (smoothstep(0,0.92,skid) if downhill else skid)
		if contact[i]:
			rolling[i] = speed*(1-drag)
		else:
			rolling[i] = move_toward(rolling[i],0,STEP*(0.2+32*pressure[i]))
		model.wheel_spin[i].rotation.x -= rolling[i]*STEP/radius*(-1 if fakie else 1)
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
	# Rotating wheels resist rapid roll changes. Start the lean with
	# a short opposite steering input, then steer into the turn.
	gyro = (absf(rolling.x)+absf(rolling.y))*radius*0.042
	# Lean is a response to steering, never a new steering command.
	# When input ends, the simulated bars centre immediately. Visual
	# bars and roll continue to settle independently.
	var counter := (steering-clampf(lean*1.45,-1,1))*smoothstep(2,9,speed) if steering!=0 else 0.0
	var steer_target := steering*(0.54+0.18*trail)-counter*0.17
	if steering!=previous_steering:
		steer_impulse = 0.026 if steering!=0 else 0.0
		previous_steering = steering
	steer_impulse = maxf(0,steer_impulse-STEP)
	if steer_impulse>0 and absf(counter)>0.8: steer_target = -counter*0.025
	if steering==0:
		steer_angle = 0
	else:
		steer_angle = move_toward(steer_angle,steer_target,STEP*4.6/(1+gyro))
	var request := speed*tan(steer_angle)/(2*axle)
	if downhill:
		# Keep short key taps precise without delaying full-lock reversals.
		var changing := steering*steer_input<0
		steer_input = 0.0 if steering==0 else move_toward(steer_input,steering,STEP*(18 if changing else 8.5))
		var angle := lerpf(0.57,0.125,smoothstep(3,18,absf(speed)))
		var command := steer_input*(0.58+0.42*absf(steer_input))
		request = speed*tan(angle*command)/(2*axle)
		turn_preview = lerpf(turn_preview,command*0.12,STEP*7.0)
	request *= spec_turn
	var grip := clampf(9.5*lerpf(tyre_grip.y,tyre_grip.x,front_share)+signf(steer_angle)*bank*8,3,18)
	var limit := minf(2.45,grip/maxf(1,absf(speed)))
	if downhill: limit *= 1.26+0.12*skid
	var turn := clampf(request,-limit,limit)*(1+0.32*trail+0.58*skid)
	if not contact[0]: turn *= 0.32
	var target := atan(2*axle*turn/speed) if absf(speed)>0.4 else steer_angle
	target -= 0.22*counter
	target -= 0.8*atan2(slip,maxf(2,absf(speed)))
	bar_angle = move_toward(bar_angle,clampf(target,-0.59,0.59),STEP*3.8)
	yaw += turn*STEP
	# Resolve the existing velocity in the new frame before applying
	# tyre friction. This carries momentum outward instead of snapping
	# the travel direction to the bars.
	var velocity := Vector2(speed,slip).rotated(turn*STEP)
	var lateral := maxf(0.0,(9.5*grip_remaining+signf(steer_angle)*bank*8)*(1.14+0.35*trail-0.20*skid))
	speed = velocity.x
	if downhill:
		var recovery := 1.36 if steering*velocity.y>0 else 1.85
		lateral *= lerpf(recovery,1.04,skid)
	slip = move_toward(velocity.y,0,STEP*lateral*spec_recovery)
	slip = clampf(slip,-absf(speed)*0.75,absf(speed)*0.75)
	var desired := atan(clampf(turn*speed,-lateral,lateral)/GRAVITY)
	var roll_torque := (desired-lean)*92+counter*14-steer_angle*gyro*32*float(steer_impulse>0)-roll_rate*(15+gyro*8)
	roll_rate += STEP*roll_torque/(1+gyro)
	lean += STEP*roll_rate
	slip -= STEP*rider.offset.x*0.6*minf(1,absf(slip))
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
	var twist := Basis(Vector3.RIGHT,spin)*Basis(Vector3.UP,whip+(PI if fakie else 0.0))*Basis(Vector3.BACK,sin(whip)*0.43)
	model.basis = twist.scaled(Vector3.ONE*model.factor)
	model.position = pivot-twist*pivot+Vector3.UP*((compression.x+compression.y)*0.5)
	# A tilted wheel's vertical radius is shorter. Keep tyres on the trail.
	model.position -= basis.inverse()*Vector3.UP*(radius*(1-cos(lean)))
	var pull := lift_effort*0.66 if on_ground else 0.0
	var fold := clampf(0.5*squat-2.4*rider.offset.y+landing+0.08*pressure.x,0,1.1)
	model.steer(bar_angle+model.bar_spin)
	model.pose(compression.y if fakie else compression.x,compression.x if fakie else compression.y,crank,0,clampf(rider.offset.z*4.1+pull*0.55-0.19*pressure.x,-1,1),
		fold,0,counterlean,gaze,sin(whip),speed)
	var behind := Vector3.BACK.rotated(Vector3.UP,yaw-drift_view+(turn_preview if downhill else 0.0))
	# Look down a steep run rather than at the horizon. Average several
	# metres to avoid snapping the camera over a short feature.
	var descent := clampf((world.elevation(position+behind*4)-world.elevation(position-behind*4))/8,0,0.52)
	var target := position+Vector3.UP*(0.72-descent*1.35)-behind*1.3
	# Lower the sightline as the rider picks up speed. Bring the camera
	# closer to maintain subject size as the peripheral view opens up.
	var rush := smoothstep(1.,10.,absf(speed))
	chase.fov = 72.+rush*10.
	var cam := position+(behind*(3.85-0.66*rush)+Vector3.UP*(2.05-0.41*rush+descent*3.5))*lerpf(0.66,1,model.factor)
	cam += Vector3.RIGHT.rotated(Vector3.UP,yaw-drift_view+(turn_preview if downhill else 0.0))*camera_side*model.factor
	# Lift the chase camera over the feature just ridden.
	for j in range(1,9):
		var t := j/8.0
		var check := (position+Vector3.UP*1.2).lerp(cam,t)
		cam.y += maxf(0,world.elevation(check)+0.35-check.y)/t
	chase.position = cam
	chase.look_at(target)
