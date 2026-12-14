extends SceneTree

var passed := true

func _initialize():
	run.call_deferred()

func check(ok, label: String):
	print(label, "  ",ok)
	if not ok: passed = false

func sign_fits(board: Node3D, width: float, depth: float, text: String) -> bool:
	var sides := 0
	for face in board.get_children():
		if not face is Label3D or face.text!=text: continue
		if face.billboard!=BaseMaterial3D.BILLBOARD_DISABLED or face.double_sided: return false
		if face.basis.z.z*face.position.z<=depth*0.5: return false
		var bounds: Vector2 = face.font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,face.font_size)
		if bounds.x*face.pixel_size>width: return false
		sides |= 1 if face.position.z>0 else 2
	return sides==3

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
	check_grounds(g)
	check_removal(g)
	check_joins(g)
	g.career = load("res://career.gd").new()
	g.career.path = ""
	m.career = g.career
	g.reset_map()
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
	var favourite: Dictionary = r.d.library[1]
	r.blueprints.pin(favourite)
	r.phone.open()
	r.phone.page(10)
	r.blueprints.preview(r.d.library[1].recipe)
	check(g.choosing and g.plan.kind==1 and g.plan.center.z==2,"Preview selected blueprint")
	g.clear_design()
	var cam = root.get_camera_3d()
	r.toggle_open()
	r.trail.name = "W".repeat(19)
	r.tick(0.01)
	r.phone.set_price(21)
	r.tick(0.01)
	var board = r.village.trail_signs[0]
	check(sign_fits(board,2.26,0.13,r.trail.name) and sign_fits(board,2.26,0.13,"Blue  •  $21"),"Both sides, longest name and updated pass price")
	var y: float = board.position.y
	g.stroke(board.position,-1)
	check(board.position.y<y and is_equal_approx(board.position.y,g.elevation(board.position)),"Post follows dug ground")
	g.park.visuals.gate(g,Vector3.ZERO,Vector3(-1,0,-1),"WORLD CHAMPS",true)
	check(sign_fits(g.park.visuals.gates[0],6.1,0.2,"WORLD CHAMPS"),"Finish sign")
	g.park.visuals.clear()
	for i in 1450: r.tick(1.0/60)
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
	check(g.park.route.builds.size()==3 and g.park.route.area.size.x==34,"Return to main")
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
		if i==9:
			check(g.decks.species=="Dark oak" and g.chunks[0].material_override.get_shader_parameter("rainforest"),"Rainforest soil and oak")
			for action in [-1,0,1]:
				g.sound.play_stroke(action)
				check(g.sound.stream==g.sound.mud[action],"Wet soil action "+str(action))
			check(g.sound.mud[-1].data!=g.sound.mud[0].data and g.sound.mud[0].data!=g.sound.mud[1].data,"Distinct wet samples")
			var forecast = r.d.weather
			m.set_god_mode(true)
			for choice in [3,4,5,1]:
				m.weather.select(choice)
				r.tick(0.2)
				check(r.weather.rain.emitting==(choice in [3,4]) and r.weather.snow.emitting==(choice==5) and r.d.weather==forecast,"God weather "+str(choice))
			m.set_god_mode(false)
			r.tick(0.2)
			check(not m.weather.visible and r.weather.active==forecast,"Resume career weather")
		r.built(null,false)
		check(not g.grounds.rocks.is_empty() and g.map_id==i and g.park.route.points.size()>5,"Visit "+r.V.NAMES[i])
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
	var rock_id = g.grounds.rocks.keys()[0]
	g.grounds.strike(rock_id,4)
	g.grounds.mow(Vector3.ZERO,1.0)
	var deck_at := Vector3(18,0,16)
	build_at(g,1,deck_at,0.2,true)
	var deck_height: float = g.elevation(deck_at)
	c.path = "user://test-park-%d.save" % OS.get_process_id()
	c.save(g)
	var loaded = load("res://career.gd").new()
	loaded.path = c.path
	check(loaded.load_game()==13 and loaded.club.clips.size()==1 and loaded.club.crew.size()==5 and loaded.club.library.has(favourite) and favourite.pinned and loaded.club.quest==40,"Persist new regions, clips and crew")
	g.decks.clear()
	g.career = loaded
	m.career = loaded
	loaded.restore(g)
	check(g.grounds.broken.has(rock_id) and not g.grounds.rocks[rock_id].visible and not g.grounds.cut.is_empty(),"Reload cleared terrain from disk")
	check(g.decks.structures.size()==1 and is_equal_approx(g.elevation(deck_at),deck_height),"Rebuild timber from a disk save")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(c.path))
	c.path = ""
	g.free()
	quit(0 if passed else 1)

func press(g, code):
	var key := InputEventKey.new()
	key.keycode = code
	key.pressed = true
	g._input(key)

func build_at(g, kind: int, at: Vector3, angle := 0.0, wood := false):
	var plan = g.JumpPlan.new(g,at,angle,kind,1.0,true)
	g.remember(plan.cells)
	g.plan = plan
	if wood: g.history.back().cost = 0
	plan.finish(g,wood)
	g.rebuild(plan.cells)
	g.record_build()
	g.clear_design()

func dig_passes(g, count: int):
	for i in count:
		if not g.removal.active: return
		g.cooldown = 0
		g.buffered = -1
		g.removal.step(g.removal.point)

func check_removal(g):
	var at := Vector3.ZERO
	var c = g.career
	var r = g.removal
	var ground = g.heights.duplicate()
	build_at(g,0,at)
	var first = g.heights.duplicate()
	var first_mask = g.packed.duplicate()
	build_at(g,3,at,0.2)
	var both = g.heights.duplicate()
	g.eye.position = Vector3(0,g.elevation(at)+1.7,0)
	g.eye.rotation = Vector3(-1.56,0,0)
	press(g,KEY_X)
	check(r.active and r.choices.size()==2 and r.feature_id==c.serial,"X targets newest overlapping feature")
	dig_passes(g,2)
	g.cooldown = 0
	g.buffered = -1
	r.step(Vector3.INF)
	check(r.progress==3,"Keep digging if the shrinking build drops below the shovel ray")
	check(g.heights!=both and r.saved_heights(g.heights)==both,"Dig progress stays out of autosaves")
	press(g,KEY_X)
	check(g.heights==both and not r.active,"X cancels and restores terrain")
	press(g,KEY_X)
	dig_passes(g,8)
	check(g.heights==first and g.packed==first_mask and c.features.size()==1 and c.built==1,"Remove merged berm, keep roller")
	press(g,KEY_Z)
	check(g.heights==both and c.features.size()==2 and c.built==2,"Undo removal including career data")
	press(g,KEY_X)
	var right := InputEventMouseButton.new()
	right.button_index = MOUSE_BUTTON_RIGHT
	right.pressed = true
	g._input(right)
	check(r.active and r.feature_id==c.serial-1,"Select underlying roller")
	dig_passes(g,8)
	var only_berm = g.heights.duplicate()
	r.begin(at)
	dig_passes(g,8)
	check(g.heights==ground and c.features.is_empty() and g.park.route.builds.is_empty(),"Original slope and route restored")
	build_at(g,3,at,0.2)
	check(g.heights==only_berm,"Existing berm unchanged when underlying build removed")
	r.begin(at)
	dig_passes(g,8)
	build_at(g,7,at)
	r.begin(at)
	dig_passes(g,8)
	check(g.heights==ground,"Fill a bomb hole")
	build_at(g,5,at,0.35,true)
	check(g.decks.structures.size()==1 and g.floor_height(r.index_at(at))<g.elevation(at),"Raised deck leaves ground under boards")
	var boards = g.planks.duplicate()
	r.begin(at)
	dig_passes(g,8)
	check(g.decks.structures.is_empty() and g.heights==ground and g.planks.is_empty(),"Remove timber and deck coordinates")
	press(g,KEY_Z)
	check(g.decks.structures.size()==1 and g.planks==boards and g.packed[r.index_at(at)]==2,"Restore deck on undo")
	r.begin(at)
	dig_passes(g,8)
	g.pause_menu.set_god_mode(true)
	build_at(g,1,at)
	r.begin(at)
	dig_passes(g,8)
	check(c.extras.is_empty() and c.features.is_empty() and g.heights==ground,"Remove God Mode build without credit")
	var off_grid := Vector3(0.312,0,0.716)
	build_at(g,18,off_grid,18*0.7217)
	r.begin(off_grid)
	dig_passes(g,8)
	check(g.heights==ground and not g.packed.has(1),"Rotated shark fin leaves no packed edge")
	g.pause_menu.set_god_mode(false)
	var old = g.JumpPlan.new(g,at,0,0)
	old.finish(g)
	r.begin(at)
	dig_passes(g,8)
	check(g.heights==ground and not r.active,"Clear old untracked patch")
	g.reset_map()

func check_joins(g):
	var j = g.drone.joiner
	var c = g.career
	for kind in [3,4]:
		press(g,KEY_B)
		g.drone.select_design(kind)
		var radius: float = g.plan.bend_radius
		g.drone.bend.value = 135
		var sample_at: Vector3 = g.plan.trail_point(0.45,0.85)
		check(g.drone.bend.visible and is_equal_approx(g.plan.sweep,deg_to_rad(135)) and is_equal_approx(g.plan.bend_radius,radius) and g.plan.trail_coords(sample_at-g.plan.center).is_equal_approx(Vector2(0.45,0.85)),"Berm angle changes independently of radius")
		g.drone.bend.value = 90
		g.clear_design()
		build_at(g,kind,Vector3.ZERO,0.37)
		var a = g.removal.shape(g.removal.feature(c.serial))
		var original = g.heights.duplicate()
		press(g,KEY_B)
		press(g,KEY_J)
		j.choose(a.center)
		press(g,KEY_T)
		var b = g.plan
		check(b.extend_from==c.serial and b.merge and a.trail_point(0,1).distance_to(b.trail_point(0,0))<0.001,"Continue "+g.JumpPlan.NAMES[kind]+" with matching tangent")
		press(g,KEY_ENTER)
		g.spare_soil = 10
		for step in g.JumpPlan.PASSES: g.smooth_jump(b.center)
		var joined = g.heights.duplicate()
		var minimum := INF
		for step in range(-10,11):
			var p: Vector3 = a.trail_point(0.55,1+step*0.03) if step<0 else b.trail_point(0.55,step*0.03)
			minimum = minf(minimum,g.elevation(p)-g.elevation(p,g.original))
		check(minimum>0.94 and c.joins.size()==1,"Continuous wall through the apex")
		press(g,KEY_Z)
		var unjoined = g.heights.duplicate()
		check(c.joins.is_empty() and unjoined!=joined,"Undo join keeps both turns")
		press(g,KEY_B)
		press(g,KEY_J)
		j.choose(b.center)
		j.choose(a.center)
		check(g.heights==joined and j.saved_heights(g.heights)==unjoined,"Reverse selection and preview save isolation")
		press(g,KEY_ESCAPE)
		check(g.choosing and g.heights==unjoined,"Back cancels the preview")
		press(g,KEY_J)
		j.choose(a.center)
		j.choose(b.center)
		press(g,KEY_ENTER)
		check(g.heights==joined and c.features.size()==2 and not g.choosing,"Merge finished builds without extra credit")
		g.removal.begin(b.center)
		dig_passes(g,8)
		check(g.heights==original and c.joins.is_empty(),"Removing one turn restores the original taper")
		press(g,KEY_Z)
		check(g.heights==joined and c.joins.size()==1,"Undo removal restores the bank")
		g.reset_map()
	build_at(g,0,Vector3.ZERO)
	var id: int = c.serial
	build_at(g,1,Vector3(0,0,10))
	check(g.Join.make(g,id,c.serial).is_empty(),"Cannot join separated features")
	build_at(g,0,Vector3(0,0,-1.4))
	var patch: Dictionary = g.Join.make(g,id,c.serial)
	check(not patch.is_empty() and not patch.banked,"Blend two overlapping rollers")
	g.reset_map()

func check_grounds(g):
	var tools = g.timber
	var yard = g.grounds
	var menu = g.pause_menu
	var store = g.park
	var item = g.Equipment.Item
	var wallet = store.data
	wallet.credits = 0
	press(g,KEY_3)
	press(g,KEY_4)
	check(not tools.equipped and not store.eligible(item.PICK) and not store.eligible(item.CUTTER),"Locked clearing tools")
	wallet.credits = 9000
	menu.open()
	menu.park_menu.open()
	menu.park_menu.choose_tools(true)
	for tier in 5:
		for tool in [item.CUTTER,item.PICK]:
			var before: int = wallet.credits
			var price: int = g.Equipment.price(wallet,tool)
			menu.park_menu.buy(tool)
			check(tools.tier(tool)==tier and price>0 and wallet.credits==before-price,"Shop tier %d / %d" % [tool,tier])
		if tier==0:
			menu.park_menu.close()
			menu.resume()
			press(g,KEY_3)
			g.eye.position = Vector3(0,g.elevation(Vector3.ZERO)+1.65,0)
			g.eye.rotation = Vector3(-1.5,0,0)
			var before: float = g.elevation(Vector3.ZERO)
			g.buffered = -1
			tools.use_extra(0.5)
			check(tools.extra==item.CUTTER and not yard.cut.is_empty() and g.elevation(Vector3.ZERO)==before,"Mow without digging")
			var id = yard.rocks.keys()[0]
			var rock = yard.rocks[id]
			g.eye.position = rock.position+Vector3(0,1.55,1.8)
			g.eye.look_at(rock.position+Vector3.UP*0.36)
			press(g,KEY_4)
			check(tools.extra==item.PICK and yard.aim()==id,"Pickaxe aim")
			for hit in 5:
				g.buffered = -1
				tools.use_extra(0.5)
				check(rock.visible==(hit<4),"Wooden pickaxe hit "+str(hit+1))
			press(g,KEY_1)
			menu.open()
			menu.park_menu.open()
			menu.park_menu.choose_tools(true)
	check(not store.eligible(item.CUTTER) and not store.eligible(item.PICK),"Max tiers")
	menu.park_menu.close()
	menu.resume()
	g.reset_map()
	check(yard.cut.is_empty() and yard.broken.is_empty() and wallet.pick==4,"Reset restores ground and keeps upgrades")
