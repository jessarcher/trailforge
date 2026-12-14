extends Node3D

const V = preload("res://resort/valley.gd")
const Ride = preload("res://ride.gd")
const PEOPLE := ["Kit","Ravi","Willow","Noah","Frankie","Pip","Lou","Asha","Elliot","Ben","Jules","Theo"]
const BAD := ["The corners killed my speed.","That line needs a jump.","Couldn’t stay on the bike.","Try a different feature next.","A few trees would improve the view.","The sign got the difficulty wrong.","Time for a maintenance lap!"]
const GOOD := ["So much flow! One more lap.","That hang time!","Clean all the way down.","Loved the mix of features.","The view from the start is unreal.","Exactly the ride I came for.","That surface feels brand new."]
const AXES := ["Flow","Air","Safety","Variety","Scenery","Grade","Surface"]
var world
var c:
	get: return world.career
var d: Dictionary:
	get: return c.club
var map: int:
	get: return world.map_id
var slot: int:
	get: return d.slots.get(map,0)
var id: int:
	get: return map*3+slot
var trail: Dictionary:
	get: return line_info(id)
var phone := preload("res://resort/phone.gd").new()
var weather := preload("res://scenery/weather.gd").new()
var village := preload("res://resort/village.gd").new()
var yard := preload("res://resort/yard.gd").new()
var media := preload("res://resort/media.gd").new()
var blueprints := preload("res://resort/blueprints.gd").new()
var people: Array = []
var next := 2.0
var refresh := true
var last_map := -1
var last_stage := -1
var last_route := {}
var report := ""
var atmosphere := 0.0
var wear_drag := 0.0
var surfaces := []
var wet := 0.0

func setup(game):
	world = game
	phone.club = self
	game.pause_menu.surface.add_child(phone)
	phone.hide()
	for part in [village,yard,media,blueprints,weather]:
		part.club = self
		add_child(part)
	last_map = map
	last_stage = c.stage
	media.setup()
	world.bike.jump_landed.connect(media.landed)

func line_info(key: int) -> Dictionary:
	if not d.trails.has(key):
		d.trails[key] = {"name":["Home run","West side","East side"][key%3],"grade":1,"price":18,
			"open":false,"rides":0,"stars":0.0,"wear":0.0,"axes":[],"crashes":0,"visits":0,"named":false}
	return d.trails[key]

func site(i: int) -> bool:
	return i in d.sites.get(map,[])

func worker(i: int) -> bool:
	return d.crew.has(i)

func gain(key: String, n := 1):
	d.stats[key] = d.stats.get(key,0)+n
	c.dirty = true

func stat(key: String) -> int:
	match key:
		"stage": return c.stage
		"built": return c.built
		"staff": return d.crew.size()
		"parts": return d.parts.size()
		"parks": return d.explored.size()
		"venues": return d.visits.size()
		"opened":
			var number := 0
			for t in d.trails.values():
				if t.visits>0 or t.open: number += 1
			return number
	return d.stats.get(key,0)

func note(text: String):
	report = text
	d.mail.push_front("Day %d    /    %s" % [d.day,text])
	d.mail.resize(mini(20,d.mail.size()))
	c.dirty = true

func pay(cost: int) -> bool:
	if world.pause_menu.god_mode: return true
	if c.park.credits<cost:
		report = "Need $%d more. Ride your new builds, open a trail or finish contracts." % [cost-c.park.credits]
		return false
	c.park.credits -= cost
	d.today[2] += cost
	c.dirty = true
	return true

func earn(amount: int):
	c.park.credits += amount
	d.today[1] += amount
	c.dirty = true

func quest():
	if d.quest>=V.QUESTS.size() or not world.park.allowed or not d.stats.get("started",false): return
	var goal: Array = V.QUESTS[d.quest]
	if stat(goal[1])<goal[2]: return
	d.quest += 1
	var bonus: int = 60+20*d.quest
	earn(bonus)
	var text := "Tour %d/40    •    %s    +$%d" % [d.quest,goal[0],bonus]
	if d.quest==20:
		d.storm_map = map
		trail.wear = 0.92
		d.weather = 3
		text = "Storm damage on "+trail.name+". Open Tab → Trails to repair it."
	if d.quest==40: text = "World champions! The club has taken the title. Keep your parks running."
	note(text)
	if not world.park.active: c.announce(text,4)

func choose(index: int):
	if index==slot or world.park.active: return
	if index>0 and c.stage==0:
		report = "Win Opening Day to open the rest of the mountain."
		return
	d.alternates[id] = world.park.route
	d.slots[map] = index
	c.park.routes[map] = d.alternates.get(id,{})
	d.alternates.erase(id)
	world.park.prepare_area()
	refresh = true
	c.dirty = true

func toggle_open():
	if not trail.open and world.park.route.builds.size()<2:
		report = "Finish two spaced builds inside the gold area before selling tickets."
		return
	trail.open = not trail.open
	d.stats.started = true
	note(trail.name+(" is open! Watch the first riders arrive." if trail.open else " is closed for work."))
	next = 1
	refresh = true

func facility(i: int):
	if c.stage==0:
		report = "Win Opening Day to unlock the village site."
		return
	if site(i) or not pay(V.SHOPS[i][1]): return
	if not d.sites.has(map): d.sites[map] = []
	d.sites[map].append(i)
	gain("shops")
	if i>=6: gain(["drains","lift","festival"][i-6])
	note(V.SHOPS[i][0]+" built near the gates.")
	refresh = true

func hire(i: int):
	if worker(i) or not pay(V.STAFF[i][1]): return
	d.crew.append(i)
	note(V.STAFF[i][0]+" joined the team. Wages come from pass sales.")
	refresh = true

func repair():
	if not pay(ceili(trail.wear*70)): return
	trail.wear = 0
	if d.storm_map==map:
		gain("storm")
		d.storm_map = -1
		d.weather = 1
	note("Repairs complete on "+trail.name)

func built(plan, wood: bool):
	if not world.park.allowed: return
	if wood: gain("wood")
	if plan: blueprints.remember(plan.recipe)
	d.explored[map] = true
	if map>=5:
		var old: int = d.regions
		while d.regions<8 and d.explored.has(5+d.regions): d.regions += 1
		if d.regions>old: c.announce("Destination unlocked    •    "+V.NAMES[5+d.regions],5)
	refresh = true

func finals() -> bool:
	return map==13 and d.quest==39 and site(8) and world.park.route.get("styles",0)>=3

func lap():
	if not world.park.allowed: return
	gain("laps")
	if map==13:
		gain("summit")
		if finals() and world.park.headliner<0:
			gain("worlds")
			earn(5000)

func clear_visitors():
	for v in people: v.bike.queue_free()
	people.clear()

func route_for(key: int) -> Dictionary:
	return world.park.route if key==id else d.alternates.get(key,{})

func arrival():
	var open := []
	for i in 3:
		var key := map*3+i
		if not d.trails.has(key) or not d.trails[key].open: continue
		if route_for(key).get("builds",[]).size()>=2: open.append(key)
	if open.is_empty(): return
	var key: int = open[stat("tickets")%open.size()]
	var route := route_for(key)
	var t := line_info(key)
	var seconds: float = 8.0+0.24*t.price-0.85*t.stars
	next = maxf(2.6,seconds-(1.5 if site(0) else 0)-(2 if site(7) else 0)-(1 if worker(4) else 0)-(3 if d.ad>0 else 0))
	if d.dynamic and d.weather>=2: next *= 1.22
	var count := stat("tickets")
	var level: int = clampi(t.grade+[0,1,-1,0][count%4],0,4)
	var rider := Ride.new()
	add_child(rider)
	var cam := get_viewport().get_camera_3d()
	var tint := Color.from_hsv(fmod(0.58+0.381966*count,1),0.81,0.94)
	rider.mount(world,[1,0,2][level%3],[tint,Color.WHITE,Color("17202a"),Color("f9dc92"),tint],count%2)
	if cam: cam.make_current()
	rider.position = route.points[0]
	rider.position.y = world.elevation(rider.position)
	rider.yaw = route.yaw
	rider.reset_motion(world)
	var v := {"bike":rider,"key":key,"name":PEOPLE[count%PEOPLE.size()],"pace":7.4+level*2.2,"level":level,
		"index":0,"time":0.0,"slow":0.0,"air":0.0,"route":route,"distance":0.0}
	rider.jump_landed.connect(func(f): v.air = maxf(v.air,f.z))
	people.append(v)
	t.visits += 1
	d.visits[map] = true
	d.today[0] += 1
	gain("tickets")
	var fare: int = t.price+(6 if site(2) else 0)+(10 if site(3) else 0)
	earn(fare)
	for member in d.crew:
		var wage: int = mini(fare,V.STAFF[member][2])
		fare -= wage
		pay(wage)
	if d.ad>0: d.ad -= 1

func review(v, success: bool):
	var t := line_info(v.key)
	var coverage := clampf(v.distance/maxf(0.1,v.route.length),0,1)
	var smooth := clampf(1-v.slow/maxf(0.2,v.time),0,1)
	var fun := clampf(1-absf(v.air-0.22*v.level),0.1,1)
	var difficulty := clampf(1-absf(t.grade-v.level)*0.23-absf(t.grade-v.air*3)*0.11,0,1)
	var scenery := clampf(0.52+0.055*d.sites.get(map,[]).size()-0.25*world.timber.felled.size()/maxf(1,world.timber.trunks.size()),0.1,1)
	var values := [smooth*coverage,fun,float(success),minf(1,v.route.styles/4.0),scenery,difficulty,1-t.wear]
	var total := 0.0
	for n in values: total += n
	var stars := clampf(1.0+total*4/7-(0 if success else 1.45)-maxf(0,t.price-24)*0.033+(0.18 if site(1) else 0),1,5)
	t.stars = (t.stars*t.rides+stars)/(t.rides+1)
	t.rides += 1
	if not success: t.crashes += 1
	if t.axes.is_empty(): t.axes = values
	else:
		for i in 7: t.axes[i] = lerpf(t.axes[i],values[i],0.2)
	if d.wear:
		var damage := (0.023 if d.dynamic and d.weather>=2 and not site(6) else 0.009)
		t.wear = clampf(t.wear+damage-(0.02 if worker(2) else 0),0,1)
	var remark: String = GOOD[values.find(values.max())] if stars>4 else BAD[values.find(values.min())]
	if not success: remark = "Stopped at %d m. " % v.distance+("Check the trees." if "Tree" in v.bike.reason else "Check the turn or landing.")
	elif t.price>36: remark = "Bit steep for a day pass."
	elif v.air>0.7 and v.level<2: remark = "That jump was huge for a beginner!"
	d.reviews.push_front("%.1f / 5    %s on %s    •    %s" % [stars,v.name,t.name,remark])
	d.reviews.resize(mini(30,d.reviews.size()))
	gain("reviews")
	if t.stars>=3.8: gain("rated")
	if stars>=4: gain("fans",2)
	v.bike.queue_free()
	people.erase(v)

func simulate(v, dt: float):
	var rider = v.bike
	var path: PackedVector3Array = v.route.points
	while v.index<path.size()-1 and rider.position.distance_to(Vector3(path[v.index].x,rider.position.y,path[v.index].z))<1.8:
		v.index += 1
	var look := mini(path.size()-1,v.index+int(clampf(rider.speed*0.65,3,10)))
	var ahead := path[look]-Vector3(rider.position.x,0,rider.position.z)
	var error := wrapf(atan2(-ahead.x,-ahead.z)-rider.yaw,-PI,PI)
	var target: float = v.pace*clampf(1-absf(error),0.4,1)*(0.92 if site(4) or worker(3) else 1.0)
	var before: Vector3 = rider.position
	var steer := clampf(error*3.4,-1,1) if rider.on_ground and absf(error)>0.015 else 0.0
	rider.advance(world,dt,float(rider.on_ground and rider.speed<target),steer,rider.speed>target+1.6)
	v.time += dt
	v.distance += before.distance_to(rider.position)
	if rider.speed<4: v.slow += dt
	if rider.crashed or v.time>60 or ahead.length()>10: review(v,false)
	elif rider.position.z<=path[-1].z+0.3: review(v,true)

func new_day():
	d.history.push_front(d.today)
	d.history.resize(mini(7,d.history.size()))
	d.day += 1
	d.time = 0
	d.today = [0,0,0]
	d.rental = -1
	if d.dynamic:
		d.weather = [0,1,2,0,3,1,4][(d.day-1)%7]
		if d.weather==3 and d.wear and not site(6): trail.wear = minf(1,trail.wear+0.22)
	if worker(1): d.damage = 0
	note("Day %d   /   %s. Check your trail reports." % [d.day,V.WEATHER[d.weather]])

func tick(dt: float):
	weather.tick(dt)
	if world.course or world.pause_menu.god_mode:
		media.tick(dt)
		if not people.is_empty(): clear_visitors()
		last_map = -1
		village.hide()
		wet = 0
		wear_drag = 0
		return
	if last_map!=map or last_stage!=c.stage or not is_same(last_route,world.park.route):
		clear_visitors()
		last_map = map
		last_stage = c.stage
		atmosphere = 0
		last_route = world.park.route
		refresh = true
	if refresh:
		village.show()
		village.rebuild()
		refresh = false
	village.animate(dt)
	media.tick(dt)
	yard.tick(dt)
	if not d.stats.get("started",false): return
	quest()
	d.time += dt
	if d.time>=480: new_day()
	atmosphere -= dt
	if atmosphere<=0:
		atmosphere = 0.4
		wet = [0,0,0.12,0.21,0.25][d.weather] if d.dynamic else 0.0
		surfaces.clear()
		wear_drag = 0.0
		if d.wear:
			for index in 3:
				var key := map*3+index
				var route := route_for(key)
				if not route.has("area") or not d.trails.has(key): continue
				var value: float = d.trails[key].wear
				if value>0:
					wear_drag = maxf(wear_drag,value)
					surfaces.append([route.area,value])
		c.dirty = true
	if world.park.active or world.choosing or world.removal.active or media.replaying: return
	next -= dt
	if next<=0 and people.size()<3:
		next = 3
		arrival()
	for v in people.duplicate(): simulate(v,minf(dt,0.08))
