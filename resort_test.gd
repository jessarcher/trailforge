extends SceneTree

var passed := true

func _initialize():
	run.call_deferred()

func check(ok, label: String):
	print(label, "  ",ok)
	if not ok: passed = false

func run():
	var g = load("res://forest.tscn").instantiate()
	g.career.path = ""
	var m = g.pause_menu
	m.settings_path = "user://park-test-%d.cfg" % OS.get_process_id()
	m.save_enabled = false
	m.animate = false
	g.jumps.path = ""
	root.add_child(g)
	g.set_process(false)
	g._process(0)
	var r = g.resort
	var c = g.career
	var b = g.bike
	r.phone.open()
	for i in 11: r.phone.page(i)
	r.phone.close()
	check(not paused and not r.phone.visible,"Phone")
	for idx in 3:
		var plan = g.JumpPlan.new(g,Vector3(0,0,9-idx*7),0,1 if idx==1 else 0,0.75,false,Vector3(1,0.65,1),0,1,g.JumpPlan.Pace.COMPACT)
		plan.finish(g)
		g.rebuild(plan.cells)
		c.complete(0,plan)
		r.built(plan,false)
	check(r.d.library.size()==2,"Remember unique builds")
	r.blueprints.pin(r.d.library[1])
	r.phone.open()
	r.phone.page(10)
	r.blueprints.preview(r.d.library[1].recipe)
	check(g.choosing and g.plan.kind==1 and g.plan.center.z==2,"Preview selected blueprint")
	g.clear_design()
	var cam = root.get_camera_3d()
	r.toggle_open()
	for i in 530: r.tick(1.0/60)
	print(r.d.reviews)
	check(r.stat("reviews")>0 and r.stat("tickets")>0 and c.park.credits>0 and cam==root.get_camera_3d(),"Pass, ride, review and camera")
	r.toggle_open()
	r.clear_visitors()
	c.stage = 4
	c.park.credits = 100000
	g.change_access(false)
	r.choose(1)
	check(g.park.route.builds.is_empty(),"Independent plot")
	g.park.resize_area(125)
	r.choose(0)
	check(g.park.route.builds.size()==3 and g.park.route.area.size.x==18,"Return to main")
	r.d.quest = 19
	r.quest()
	r.tick(0.5)
	check(r.d.quest==20 and r.d.storm_map==0 and r.wet>0 and r.wear_drag>0.9,"Storm chapter")
	r.repair()
	r.tick(0.5)
	check(r.d.quest==21 and r.wet==0 and r.wear_drag==0,"Trail repair")
	for i in 9: r.facility(i)
	for i in 5: r.hire(i)
	r.tick(0.01)
	for i in r.phone.TIMBER.size():
		r.phone.open()
		r.phone.timber_recipe(i)
		check(g.choosing and g.drone.wood.button_pressed,"Wood preview "+str(i))
		g.clear_design()
	for i in [0,1,3,4,5,6,7]:
		r.yard.purchase(i,true)
		r.yard.use(i)
		r.yard.drive(0.1)
		r.yard.leave()
	r.new_day()
	check(r.d.rental==-1 and r.stat("staff")==5 and r.village.seats.size()==12,"Equipment, staff, facilities")
	r.village.ride_lift()
	for i in 100: r.tick(0.1)
	check(b.visible and b.chase.current,"Return lift")
	var turns := []
	for use_downhill in [false,true]:
		m.downhill.button_pressed = use_downhill
		b.reset_motion(g)
		r.media.tune()
		b.speed = 14
		b.yaw = 0
		for i in 15: b.corner(1,0,0.5)
		turns.append(b.yaw)
		for i in 80: b.corner(0,0,0.5)
		var old = b.yaw
		for i in 80: b.corner(0,0,0.5)
		check(old==b.yaw,"Straight after release")
	print("Turn angle classic and downhill ",turns)
	check(turns[1]>turns[0],"Downhill steering")
	r.d.film = true
	b.on_ground = false
	r.media.stunt(2)
	for i in 40: r.media.tick(0.02)
	check(r.stat("tricks")==0,"No early score")
	r.media.landed(Vector3(8,1,0.8))
	check(r.stat("tricks")==1 and r.d.clips.size()==1,"Trick and clip")
	r.media.play_clip(0)
	for i in 60: r.media.tick(0.02)
	check(not r.media.replaying and b.chase.current,"Replay camera")
	r.media.post(0)
	r.media.post(0)
	check(r.stat("posts")==1,"No duplicate post")
	g.stop_ride(false)
	for i in range(5,14):
		g.switch_map(i)
		g._process(0.02)
		r.built(null,false)
		check(g.map_id==i and g.park.route.points.size()>5,"Visit "+r.V.NAMES[i])
	r.d.quest = 39
	r.facility(8)
	check(not r.finals(),"Final requires varied trail")
	for i in 3:
		var feature = g.JumpPlan.new(g,Vector3(0,0,55-i*20),0,i,0.75)
		feature.finish(g)
		g.rebuild(feature.cells)
		c.complete(13,feature)
	check(r.finals(),"Final ready")
	g.park.prepare_area()
	r.lap()
	r.quest()
	check(r.d.quest==40,"Championship reward")
	c.path = "user://test-park-%d.save" % OS.get_process_id()
	c.save(g)
	var loaded = load("res://career.gd").new()
	loaded.path = c.path
	check(loaded.load_game()==13 and loaded.club.clips.size()==1 and loaded.club.crew.size()==5 and loaded.club.library[1].pinned and loaded.club.quest==40,"Persist new regions, clips and crew")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(c.path))
	c.path = ""
	g.free()
	quit(0 if passed else 1)
