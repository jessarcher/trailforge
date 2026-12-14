extends Node

enum Mode { IDLE, RECORD, RACE, GUEST }
const Season = preload("res://season.gd")
var headliner := -1
var bells := 0
var result_card := {}
var chime := AudioStreamPlayer.new()
const GUESTS := ["Mia   /   Learner","Kai   /   Local","Zoe   /   Pro"]
const PACES := [7.5,11.5,16.5]
const MIN_RUN := 20.0
const LENGTHS := [60,85,110]
const JOBS := [
	["Ribbon cutting","Record a ride of at least 20 m",120],
	["First tracks","Finish a timed lap through every gate",100],
	["Green circle","Mia finishes with no jump over 0.5 s",150],
	["Let it roll","Finish a lap without touching the brakes",130],
	["Local favourite","Kai finishes your trail",140],
	["Wheels up","Land a jump with at least 0.45 s in the air",150],
	["Chase yourself","Beat your best lap by 0.15 s",160],
	["Trail crew","Record a long route",200],
	["Double trouble","Land two jumps of 0.35 s or longer in a lap",210],
	["Pro inspection","Zoe finishes a long route",240],
	["Full circle","Land a 360° or bigger spin in a lap",300],
	["Park Cup","Beat Zoe on a long route after 7 contracts",500]]
const Equipment = preload("res://equipment.gd")
const Ride = preload("res://ride.gd")
var world
var visuals := preload("res://park_visuals.gd").new()
var mode := Mode.IDLE
var trial := {}
var gates := PackedInt32Array()
var gate_index := 0
var elapsed := 0.0
var countdown := 0.0
var distance := 0.0
var last_position := Vector3.ZERO
var jumps := 0
var biggest := 0.0
var spun := false
var braked := false
var guest: Ride
var profile := 0
var target_index := 0
var stuck := 0.0
var hard_corner := 0.0
var fastest_at := 0.0
var highest_speed := 0.0
var split := ""
var show_ghost := true
var message := ""
var cash_earned := 0
var data: Dictionary:
	get: return world.career.park
var route: Dictionary:
	get: return data.routes.get(world.map_id,{})
var long_run: int:
	get: return LENGTHS[world.map_id] if not world.course else 0
var active: bool:
	get: return mode!=Mode.IDLE
var allowed: bool:
	get: return not world.course and not world.pause_menu.god_mode
var bucket: bool:
	get: return allowed and data.bucket and data.power

func setup(game):
	world = game
	add_child(visuals)
	add_child(chime)
	chime.process_mode = Node.PROCESS_MODE_ALWAYS
	chime.volume_db = -11
	chime.stream = Season.bell_sound()
	world.bike.jump_landed.connect(landed)
	world.bike.spin_landed.connect(func(degrees):
		if mode==Mode.RACE and degrees>=360: spun = true)

func has(job: int) -> bool:
	return data.stamps.has(world.map_id*JOBS.size()+job)

func count(map := -1) -> int:
	if map<0: map = world.map_id
	var total := 0
	for i in JOBS.size():
		if data.stamps.has(map*JOBS.size()+i): total += 1
	return total

func rank_title() -> String:
	var n: int = data.stamps.size()
	if n==36: return "Park legend"
	if n>=24: return "World tour"
	if n>=12: return "Race director"
	if n>=5: return "Trail boss"
	return "Trail crew"

func award(job: int):
	if not allowed or has(job): return
	data.stamps[world.map_id*JOBS.size()+job] = true
	var pay: int = JOBS[job][2]
	cash_earned += pay
	data.credits += pay

func eligible(item: int) -> bool:
	if item<0 or item>=Equipment.FIELDS.size() or not allowed or active: return false
	if item==Equipment.Item.AXE and world.career.stage==0: return false
	var cost := Equipment.price(data,item)
	return cost>0 and data.credits>=cost

func buy(item: int):
	if not eligible(item): return
	var cost := Equipment.price(data,item)
	var tier := Equipment.next(data,item)
	data.credits -= cost
	if item>=Equipment.Item.LIFT:
		data[Equipment.FIELDS[item]] = true
		if item==Equipment.Item.BUCKET: data.power = true
	else:
		data[Equipment.FIELDS[item]] = tier
	world.refresh_tools()
	message = "%s    •    Paid $%d    •    $%d left" % [Equipment.name_for(item,tier),cost,data.credits]
	save()

func save():
	world.career.dirty = true
	world.career.save(world)

func landed(result: Vector3):
	if not active: return
	biggest = maxf(biggest,result.z)
	if result.z>=0.35: jumps += 1

func cancel():
	if not active: return
	mode = Mode.IDLE
	headliner = -1
	if guest:
		guest.free()
		guest = null
		if world.pause_menu.bike_active:
			world.bike.show()
			world.bike.chase.make_current()
		else:
			world.worker.show()
			world.view.refresh()
	visuals.clear()
	world.progress.last = []
	trial = {}

func reset_map():
	cancel()
	world.progress.last = []
	result_card = {}
	if not world.course:
		data.routes.erase(world.map_id)
		world.career.dirty = true
	message = ""

func spawn_at(at: Vector3, yaw: float):
	var menu = world.pause_menu
	if not world.bike.visible:
		menu.bike_active = true
		world.start_ride(menu.presets.selected,menu.bike_colours(),menu.rider_choice.selected,menu.size_choice.selected)
		world.view.cancel()
	world.bike.position = at
	world.bike.yaw = yaw
	world.bike.reset_motion(world)
	world.bike.chase.make_current()

func lift():
	if not allowed or active or not data.lift or route.is_empty(): return
	spawn_at(route.points[0],route.yaw)
	world.career.announce("Bike lift    •    Back at the start")

func ready_for(chapter: int) -> bool:
	if not allowed or chapter<0 or chapter>=Season.NAME.size() or chapter>world.career.stage: return false
	return Season.task(self,chapter)[0]==Season.Task.HOST

func begin(which: int, visitor := 0, chapter := -1) -> bool:
	if chapter!=-1 and (which!=Mode.RACE or not ready_for(chapter)): return false
	if not allowed or active or (which!=Mode.RECORD and route.is_empty()): return false
	var bike = world.bike
	var at: Vector3 = bike.position if bike.visible else world.eye.position
	var yaw: float = bike.yaw if bike.visible else world.eye.rotation.y
	if which!=Mode.RECORD:
		at = route.points[0]
		yaw = route.yaw
	if world.tree_contact(at,0.32):
		message = "Clear the tree at the start or move the start gate."
		return false
	if which==Mode.GUEST:
		profile = visitor
		guest = Ride.new()
		add_child(guest)
		guest.mount(world,[1,0,2][profile],[Color.ORANGE,Color.WHITE,Color.BLACK,Color.GOLD,Color.CORAL],1 if profile!=1 else 0)
		guest.position = at
		guest.yaw = yaw
		guest.reset_motion(world)
		guest.jump_landed.connect(landed)
		if bike.visible: bike.hide()
		else:
			world.worker.hide()
			world.shovel.hide()
			world.timber.axe.hide()
	else:
		spawn_at(at,yaw)
	mode = which
	headliner = chapter
	result_card = {}
	bells = 0
	world.career.toast_time = 0
	message = ""
	elapsed = 0
	distance = 0
	jumps = 0
	biggest = 0
	braked = false
	spun = false
	cash_earned = 0
	countdown = 2.0
	stuck = 0
	highest_speed = 0
	hard_corner = 0
	target_index = 0
	split = ""
	gate_index = 0
	last_position = guest.position if mode==Mode.GUEST else bike.position
	trial = {"yaw":yaw,"points":PackedVector3Array(),"times":PackedFloat32Array(),
		"poses":[],"length":0.0,"result":0.0,"gates":PackedInt32Array(),"splits":PackedFloat32Array(),
		"preset":world.pause_menu.presets.selected,"person":bike.model.rider_id,"fit":bike.model.fit}
	if mode!=Mode.GUEST: sample(bike)
	if mode!=Mode.RECORD:
		gates = route.gates
		for i in gates.size():
			var k := gates[i]
			var p: Vector3 = route.points[k]
			var finish := i==gates.size()-1
			var banner: String = Season.NAME[chapter].to_upper() if chapter>=0 else "FINISH"
			visuals.gate(world,p,p-route.points[k-1],banner if finish else str(i+1),finish,chapter)
		visuals.mark(0)
		if mode==Mode.RACE and show_ghost:
			var trace: Dictionary = route.get("best",route)
			visuals.create_ghost(trace.preset,trace.person,trace.fit)
	return true

func sample(bike):
	trial.points.append(bike.position)
	trial.times.append(elapsed)
	trial.poses.append(bike.model.global_transform)
	trial.length = distance
	trial.result = elapsed

static func horizontal(a: Vector3,b: Vector3) -> float:
	return Vector2(a.x-b.x,a.z-b.z).length()

func finish_recording():
	if mode!=Mode.RECORD: return
	if distance<MIN_RUN or horizontal(trial.points[0],world.bike.position)<12 or not world.bike.on_ground:
		world.career.announce("Ride 20 m and finish on the ground, 12 m from the start.",3)
		return
	if horizontal(world.bike.position,trial.points[-1])>0.01: sample(world.bike)
	while trial.points.size()>2 and horizontal(trial.points[-2],trial.points[-1])<0.05:
		trial.points.resize(trial.points.size()-1)
		trial.times.resize(trial.times.size()-1)
		trial.poses.pop_back()
	trial.result = trial.times[-1]
	var segment := 0.0
	for i in range(1,trial.points.size()):
		segment += horizontal(trial.points[i-1],trial.points[i])
		if segment>=12:
			trial.gates.append(i)
			segment = 0
	if segment<7 and not trial.gates.is_empty(): trial.gates.resize(trial.gates.size()-1)
	trial.gates.append(trial.points.size()-1)
	for index in trial.gates: trial.splits.append(trial.times[index])
	data.routes[world.map_id] = trial
	award(0)
	if distance>=long_run: award(7)
	complete("Trail open    •    %d m    •    %d gates    •    %.2f s" % [distance,route.gates.size(),trial.result])

func complete(summary: String):
	if cash_earned>0:
		summary += "    •    +$%d" % cash_earned
		if data.stamps.size()==36: summary = "Park legend!    •    All 36 contracts complete"
	message = summary
	cancel()
	save()
	world.career.announce(message,5)

func finish_lap():
	var previous: float = route.get("best",route).result
	var improved := elapsed<previous
	var cup: bool = count()>=7 and route.has("pro") and elapsed<route.pro and route.length>=long_run
	award(1)
	if not braked: award(3)
	if biggest>=0.45: award(5)
	if previous-elapsed>=0.15: award(6)
	if jumps>=2: award(8)
	if spun: award(10)
	if cup: award(11)
	if improved: route.best = trial
	var result := "New best" if improved else "Finish"
	if cup: result = "Park Cup won!"
	if headliner>=0:
		finish_chapter()
	else:
		complete("%s    %.2f s    •    %+.2f s    •    %d jumps" % [result,elapsed,elapsed-previous,jumps])

# Only a hosted, completed event can award land. Practice laps, contracts
# and replays of earlier chapters can never advance the active chapter.
func finish_chapter():
	var chapter := headliner
	if not ready_for(chapter) or mode!=Mode.RACE or gate_index!=gates.size():
		fail("Event incomplete")
		return
	var medal := Season.medal(self)
	var promoted: bool = medal>0 and chapter==world.career.stage
	if promoted:
		world.career.stage += 1
		cash_earned += Season.BONUS[chapter]
		data.credits += Season.BONUS[chapter]
		world.career.dirty = true
		world.change_access(false)
	data.medals[chapter] = maxi(medal,data.medals[chapter])
	var caption: String = ["Try again","Silver","Gold"][medal]
	result_card = {"chapter":chapter,"medal":medal,"promoted":promoted,"time":elapsed,
		"cash":cash_earned,"stat":Season.challenge(self)}
	if medal>0:
		chime.pitch_scale = 1.45
		chime.play()
	complete("%s   •   %s   •   %.2f s" % [Season.NAME[chapter],caption,elapsed])
	world.pause_menu.open()
	world.pause_menu.park_menu.open()

func guest_report(success: bool, reason := ""):
	var note := reason
	if success:
		note = "Clean run. Ready for a harder line!"
		match profile:
			0:
				if biggest<=0.5:
					route.green = true
					award(2)
					note = "Smooth enough for beginners."
				else: note = "%.2f s in the air! Flatten the lip or add a bypass." % biggest
			1:
				route.local = true
				award(4)
				note = "Hit %d km/h at %d m. Try a jump there." % [highest_speed*3.6,fastest_at] if jumps==0 else "Landed %d jumps. Loved the airtime!" % jumps
			2:
				route.pro = elapsed
				if route.length>=long_run: award(9)
				note = "Race me! Beat %.2f s." % elapsed
	else:
		if "Tree" in reason: note = "Tree in the line. Clear it or reroute."
		elif "landing" in reason or "Nose" in reason: note = "Hard landing. Move the catch or lower the lip."
		elif hard_corner>0.65: note = "Tight turn. Widen the exit or bank it."
		else: note += ". Try a gentler slope or wider approach."
	route["review"+str(profile)] = "%d m  •  %s" % [distance,note]
	complete("%s   •   %d m   •   %s" % [GUESTS[profile].split(" ")[0],distance,note])

# Steer towards a look-ahead point on the player's line. Tyre grip, jumps,
# crashes and braking use the same fixed-step solver as a normal lap.
func drive_guest(dt: float):
	var path: PackedVector3Array = route.points
	while target_index<path.size()-1 and horizontal(guest.position,path[target_index])<2.0:
		target_index += 1
	var target := target_index
	var look := clampf(guest.speed*0.5,3.2,7)
	while target<path.size()-1 and horizontal(guest.position,path[target])<look:
		target += 1
	var ahead := path[target]-guest.position
	var error := wrapf(atan2(-ahead.x,-ahead.z)-guest.yaw,-PI,PI)
	hard_corner = maxf(absf(error),hard_corner-dt)
	var steer := clampf(error*3.4,-1,1) if guest.on_ground and absf(error)>0.015 else 0.0
	var pace: float = PACES[profile]*clampf(1-absf(error),0.4,1)
	var pedal := float(guest.on_ground and guest.speed<pace)
	guest.advance(world,dt,pedal,steer,guest.speed>pace+1.8)
	stuck = stuck+dt if guest.speed<0.6 or horizontal(guest.position,path[target_index])>8 else 0.0

func fail(reason: String):
	if mode==Mode.GUEST: guest_report(false,reason)
	else:
		message = reason+"    •    Try again in Bike park"
		cancel()
		world.career.announce(message,4)

func step(dt: float):
	if not active or countdown>0: return
	var rider = guest if mode==Mode.GUEST else world.bike
	if rider.crashed:
		fail(rider.reason)
		return
	elapsed += dt
	distance += horizontal(rider.position,last_position)
	if absf(rider.speed)>highest_speed:
		highest_speed = absf(rider.speed)
		fastest_at = distance
	if elapsed>180 or stuck>2.5:
		fail("Lost the line")
		return
	if mode!=Mode.GUEST and elapsed-trial.times[-1]>=0.065: sample(rider)
	if mode==Mode.RACE:
		visuals.replay(route.get("best",route),elapsed,rider.position)
	if mode!=Mode.RECORD:
		var index := gates[gate_index]
		var goal: Vector3 = route.points[index]
		# Intersect the gate plane so fast frames and airborne riders count.
		var back := index-1
		while back>0 and horizontal(route.points[back],goal)<0.5: back -= 1
		var forward: Vector3 = goal-route.points[back]
		forward.y = 0
		forward = forward.normalized()
		var old: float = (last_position-goal).dot(forward)
		var now: float = (rider.position-goal).dot(forward)
		var offset := INF
		if old<=0 and now>=0 and now>old:
			offset = horizontal(last_position.lerp(rider.position,-old/(now-old)),goal)
		if offset<=3.2:
			if headliner==2 and offset<=Season.CENTRE:
				bells += 1
				chime.pitch_scale = 1+0.06*(bells%5)
				chime.play()
			if mode==Mode.RACE:
				trial.splits.append(elapsed)
				split = "    %+.2f s" % (elapsed-route.get("best",route).splits[gate_index])
			gate_index += 1
			if gate_index==gates.size():
				if mode==Mode.GUEST: guest_report(true)
				elif not rider.on_ground: fail("Land before the finish gate")
				else:
					if elapsed-trial.times[-1]>0.0001: sample(rider)
					trial.result = elapsed
					finish_lap()
				return
			visuals.mark(gate_index)
		elif horizontal(rider.position,goal)>26:
			fail("Missed gate %d" % (gate_index+1))
			return
	last_position = rider.position

func goal() -> Array:
	var clock := "%.2f s" % elapsed
	if countdown>0: clock = "Ready    %d" % ceili(countdown)
	if mode==Mode.RECORD:
		var target := int(MIN_RUN)
		var stage: int = world.career.stage
		if stage<4 and Season.MAP[stage]==world.map_id: target = Season.LENGTH[stage]
		return ["MARK TRAIL",clock+"    •    "+world.controls.label("Park")+" to finish",int(distance),target]
	if headliner>=0:
		return [Season.NAME[headliner].to_upper(),clock+"    •    "+Season.challenge(self),gate_index,gates.size()]
	var title: String = GUESTS[profile] if mode==Mode.GUEST else "TIME TRIAL"
	return [title,clock+split+"    •    Gates",gate_index,gates.size()]
