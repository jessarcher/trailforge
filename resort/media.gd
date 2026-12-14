extends Node3D

const TRICKS := ["","Barspin","No-hander","Superman","Can-can","Tailwhip"]
var club
var frames := []
var replaying := false
var clock := 0.0
var phase := 0.0
var active := 0
var completed := []
var crashed := false
var replay: Node3D
var lens := Camera3D.new()
var clip := {}
var old_camera: Camera3D
var points := 0
var combo := 0
var combo_time := 0.0
var best := 0
var b:
	get: return club.world.bike

func setup():
	add_child(lens)
	lens.fov = 58

func tune():
	var d: Dictionary = club.d
	var p: Dictionary = d.parts
	b.downhill = club.world.pause_menu.downhill.button_pressed
	b.spec_power = (1+0.05*p.get(0,0)+0.09*p.get(6,0)+0.025*p.get(10,0))*(1-d.damage*0.003)
	b.spec_grip = 1+0.06*p.get(4,0)+(26-d.psi)*0.007
	b.spec_roll = 1-0.10*p.get(3,0)+(26-d.psi)*0.015+d.damage*0.006
	b.spec_stop = 1+0.1*p.get(5,0)
	b.spec_hop = 1+0.04*p.get(7,0)
	b.spec_spring = d.spring/100.0
	b.spec_return = d.rebound/100.0
	b.spec_turn = 1+0.06*p.get(8,0)
	b.spec_recovery = 1+0.06*p.get(9,0)
	b.travel = Vector2(b.model.spec.fork*(1+0.06*p.get(1,0)),b.model.spec.shock*(1+0.06*p.get(2,0)))

func stunt(i: int):
	if b.on_ground or b.crashed or active!=0 or i in completed: return
	active = i
	phase = 0

func reset_trick():
	active = 0
	b.model.stunt = 0
	b.model.bar_spin = 0
	b.model.extension = 0
	b.model.frame.rotation.y = 0

func landed(f: Vector3):
	if not b.visible: return
	var value := int(f.z*175+minf(f.y,18)*32)
	if b.trick_time>1.69 and b.trick!="": value += 290
	if completed.size()>0:
		var words := PackedStringArray()
		for n in completed: words.append(TRICKS[n])
		if b.trick_time>1.69: words.append(b.trick)
		b.trick = " + ".join(words)
		b.trick_time = 2.2
		value += completed.size()*240
		if club.world.park.allowed: club.gain("tricks")
	completed.clear()
	if f.z<0.18: return
	combo = mini(5,combo+1) if combo_time>0 else 1
	combo_time = 5
	points = value*combo
	best = maxi(best,points)
	if not club.world.park.allowed: return
	if club.d.stats.get("started",false):
		club.d.stats.high = maxi(club.stat("high"),points)
		if points>=300: club.earn(mini(100,points/20)*(2 if club.site(8) else 1))
	if club.d.film and frames.size()>4: capture()

func capture():
	club.d.clips.push_front({"frames":frames.duplicate(),"points":points,"title":b.trick if b.trick_time>0 else "Trail run","map":club.map,"posted":false,
		"bike":club.world.pause_menu.presets.selected,"person":b.model.rider_id,"size":b.model.fit,"paint":club.world.pause_menu.bike_colours()})
	club.d.clips.resize(mini(5,club.d.clips.size()))
	club.note("Saved a replay in Studio • %d points" % points)
	frames.clear()

func post(i: int):
	var item: Dictionary = club.d.clips[i]
	if item.posted: return
	item.posted = true
	var fans := clampi(12+int(item.points/6),12,500)
	club.gain("posts")
	club.gain("fans",fans)
	var fee: int = fans*(1+club.d.sponsor)
	club.earn(fee)
	club.note("Posted to the local feed    +%d fans    +$%d" % [fans,fee])

func play_clip(i: int):
	clip = club.d.clips[i]
	old_camera = get_viewport().get_camera_3d()
	replay = preload("res://bike_model.gd").new()
	add_child(replay)
	replay.configure(clip.bike,clip.paint,clip.person,clip.size)
	replaying = true
	clock = 0
	lens.make_current()
	b.model.hide()
	club.world.shovel.hide()
	club.world.worker.hide()

func stop_clip():
	replaying = false
	if replay: replay.queue_free()
	if old_camera: old_camera.make_current()
	b.model.show()
	club.world.worker.visible = not b.visible
	club.world.view.refresh()
	reset_trick()

func movie(dt: float):
	clock += dt*20
	var j := int(clock)
	if j>=clip.frames.size()-1:
		stop_clip()
		return
	var a: Array = clip.frames[j]
	var other: Array = clip.frames[j+1]
	replay.global_transform = a[0].interpolate_with(other[0],clock-j)
	replay.stunt = a[2]
	replay.extension = a[3]
	replay.frame.rotation.y = a[5]
	replay.steer(a[4])
	replay.pose(0,0,a[1],0)
	var target: Vector3 = replay.position+Vector3.UP*0.45
	var at: Vector3 = club.d.camera.get(club.map,target+Vector3(3.3,1.7,2.7))
	if at.distance_to(target)>24: at = target+Vector3(3.3,1.7,2.7)
	lens.position = at
	lens.look_at(target)

func tick(dt: float):
	if replaying:
		movie(dt)
		return
	if not b.visible:
		frames.clear()
		completed.clear()
		if active: reset_trick()
		return
	tune()
	combo_time -= dt
	if b.crashed:
		if not crashed and club.world.park.allowed:
			club.d.damage = mini(100,club.d.damage+9)
			club.c.dirty = true
			combo_time = 0
			completed.clear()
			reset_trick()
		crashed = true
		return
	crashed = false
	if active:
		if b.on_ground:
			reset_trick()
		else:
			phase = minf(1,phase+dt/(0.62 if active==5 else 0.4))
			b.model.stunt = active
			b.model.extension = sin(phase*PI)
			if active==1: b.model.bar_spin = TAU*smoothstep(0,1,phase)
			if active==5: b.model.frame.rotation.y = TAU*smoothstep(0,1,phase)
			if phase>=1:
				completed.append(active)
				reset_trick()
	if club.d.film and club.world.park.allowed:
		clock += dt
		if clock>=0.05:
			clock = fmod(clock,0.05)
			frames.append([b.model.global_transform,b.crank,b.model.stunt,b.model.extension,b.model.bar_spin,b.model.frame.rotation.y])
			if frames.size()>160: frames.pop_front()
