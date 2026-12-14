extends Node3D

const Equipment = preload("res://equipment.gd")
var edge := StandardMaterial3D.new()
var swing_time: float:
	get:
		if extra==Equipment.Item.CUTTER: return Equipment.CUT_TIME[maxi(0,tier(extra))]
		if extra==Equipment.Item.PICK: return Equipment.SWING[maxi(0,tier(extra))]
		return Equipment.SWING[maxi(0,game.axe_tier)]
var trunks: Array[MeshInstance3D] = []
var hits := {}
var felled := {}
var bins := {}
var game
var logs := 0
var target := -1
var axe := Node3D.new()
var bar := HBoxContainer.new()
var slots: Array[Label] = []
var reticle := Label.new()
var equipped := false
var swing := 0.0
var extra := -1
var blade := Node3D.new()
var pick := Node3D.new()
var cutter := Node3D.new()
var rotor := Node3D.new()
var finish := StandardMaterial3D.new()

func setup(world):
	game = world
	game.eye.add_child(axe)
	axe.position = Vector3(0.39,-0.34,-0.65)
	axe.rotation = Vector3(-0.66,0.25,-0.34)
	game.cylinder(axe,Vector3(0,-0.05,0),0.024,0.021,0.78,"975938")
	game.cylinder(axe,Vector3(0,-0.32,0),0.029,0.027,0.21,"263738")
	game.cylinder(axe,Vector3(0,0.263,0),0.046,0.046,0.108,"37434a")
	game.cylinder(axe,Vector3(0,0.184,0),0.026,0.029,0.045,"d78736")
	var head := MeshInstance3D.new()
	var mesh := PrismMesh.new()
	mesh.size = Vector3(0.084,0.22,0.148)
	head.mesh = mesh
	head.rotation.z = -PI/2
	head.rotation.y = -0.57
	head.position = Vector3(-0.047,0.264,0)
	head.material_override = edge
	axe.add_child(head)
	axe.add_child(blade)
	for child in axe.get_children():
		if child!=blade: child.reparent(blade,false)
	setup_extra()
	axe.hide()
	game.add_child(bar)
	bar.add_theme_constant_override("separation",5)
	for text in ["1   Shovel","2   Axe","I   Logs","3   Cutter","4   Pickaxe"]:
		var slot := Label.new()
		var bg := StyleBoxFlat.new()
		bg.set_corner_radius_all(7)
		bg.set_content_margin_all(9)
		bg.bg_color = Color("142b26ec")
		slot.add_theme_stylebox_override("normal",bg)
		slot.text = text
		slot.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		slot.custom_minimum_size.x = 104
		slots.append(slot)
		bar.add_child(slot)
	bar.move_child(slots[2],4)
	game.add_child(reticle)
	reticle.add_theme_font_size_override("font_size",24)
	reticle.add_theme_constant_override("outline_size",5)
	reticle.text = "+"
	reticle.hide()
	plant({})

func plant(removed: Dictionary):
	for tree in trunks: tree.free()
	trunks.clear()
	hits.clear()
	bins.clear()
	# Generate the same spacing even if trees have already been cut.
	felled = {}
	swing = 0
	target = -1
	var rng := RandomNumberGenerator.new()
	rng.seed = 7221+game.map_id
	# Preserve the seeded positions and felled-tree IDs from smaller maps.
	var spawn := Vector3(0,0,86 if game.map_id==2 or game.map_id>=5 else 9)
	if game.course: spawn = game.spawn_point()
	var count: int = game.Valley.BIOMES[game.map_id-5][1] if game.map_id>=5 else [72,215,325,470,370][game.map_id]
	var extra := 0 if game.course else roundi(count*0.72)
	for i in count+extra:
		var pos := Vector3.ZERO
		for attempt in 50:
			var border: float = 92 if i<count else game.FULL_EXTENT-4
			pos = Vector3(rng.randf_range(-border,border),0,rng.randf_range(-border,border))
			if i>=count and maxf(absf(pos.x),absf(pos.z))<96: continue
			if game.course and absf(game.course.locate(pos).y)<6.8: continue
			if game.map_id==0 and maxf(absf(pos.x),absf(pos.z))<50: continue
			if pos.distance_to(spawn)<8 or nearby(pos,3.8,true)>=0: continue
			break
		# A reachable first tree beside the trailhead on every map.
		if not game.course and i==0: pos = spawn+Vector3(27 if game.map_id==0 else 2.2,0,-2.0)
		if not game.course and i==1: pos = spawn+Vector3(-27 if game.map_id==0 else -4,0,-3)
		if game.course and absf(game.course.locate(pos).y)<6.8: continue
		if i==count: pos = game.spawn_point()+Vector3(4 if game.map_id==0 else 2.2,0,-2)
		var tree := MeshInstance3D.new()
		tree.mesh = game.woodland.variants[i%6]
		tree.rotation.y = rng.randf_range(0,TAU)
		tree.scale = Vector3.ONE*rng.randf_range(0.78,1.25)
		if game.map_id==5: tree.scale.y *= 2.3
		pos.y = game.elevation(pos)-0.12
		tree.position = pos
		add_child(tree)
		trunks.append(tree)
		tree.visible = game.level()>0 or game.course!=null
		var cell := bin_at(pos)
		if not bins.has(cell): bins[cell] = []
		bins[cell].append(trunks.size()-1)
	# Move obstructions only after the seeded run. Moving them during
	# generation would change all later tree IDs in existing saves.
	if not game.course:
		bins.clear()
		var start: Vector3 = game.spawn_point()
		for i in trunks.size():
			var pos: Vector3 = trunks[i].position
			pos.y = 0
			if i!=count and pos.distance_to(start)<5: pos.x += 9
			if game.map_id==0 and absf(pos.x)<3: pos.x = 24+absf(pos.x)
			pos.y = game.elevation(pos)-0.12
			trunks[i].position = pos
			var key := bin_at(pos)
			if not bins.has(key): bins[key] = []
			bins[key].append(i)
	felled = removed
	for i in felled: trunks[i].hide()
	game.grounds.reset()

func bin_at(p: Vector3) -> Vector2i:
	return Vector2i(floori(p.x/6),floori(p.z/6))

func nearby(p: Vector3, radius: float, planting := false) -> int:
	if not planting and game.level()==0 and not game.course: return -1
	var cell := bin_at(p)
	for z in range(cell.y-1,cell.y+2):
		for x in range(cell.x-1,cell.x+2):
			var key := Vector2i(x,z)
			if not bins.has(key): continue
			for i in bins[key]:
				if not planting and felled.has(i): continue
				var d: Vector3 = p-trunks[i].position
				if (planting or d.y<6) and d.x*d.x+d.z*d.z<radius*radius: return i
	return -1

func obstructs(plan) -> bool:
	if game.level()==0 and not game.course: return false
	for i in trunks.size():
		if not felled.has(i) and plan.contains(trunks[i].position): return true
	return false

func equip(use_axe: bool, tool := -1):
	extra = tool
	swing = 0
	target = -1
	axe.rotation = Vector3(-0.66,0.25,-0.34)
	blade.visible = extra<0
	pick.visible = extra==Equipment.Item.PICK
	cutter.visible = extra==Equipment.Item.CUTTER
	equipped = extra>=0 or (use_axe and game.axe_tier>=0)
	refresh_equipment()
	game.shovel.visible = not equipped and not game.bike.visible and not game.choosing
	axe.visible = equipped and not game.bike.visible and not game.choosing
	game.buffered = 0
	game.hold = 0
	reticle.visible = equipped and not game.bike.visible and not game.choosing
	if game.view.world: game.view.refresh()

func update_bar(visible_hud: bool, size: Vector2):
	slots[0].text = "1   Power bucket" if game.park.bucket else "1   "+Equipment.name_for(0,game.shovel_tier)
	slots[1].visible = game.axe_tier>=0
	slots[1].text = "2   Chainsaw" if game.resort.yard.vehicle==2 else "2   "+Equipment.name_for(1,game.axe_tier)
	slots[2].visible = game.level()>0
	bar.visible = visible_hud and not game.bike.visible and not game.choosing
	bar.position = Vector2((size.x-bar.size.x)/2,size.y-113)
	slots[2].text = "I   Logs   ∞" if game.pause_menu.god_mode else "I   Logs   %d" % logs
	for item in [Equipment.Item.CUTTER,Equipment.Item.PICK]:
		var slot: Label = slots[item-1]
		slot.visible = tier(item)>=0
		slot.text = str(item-1)+"   "+Equipment.name_for(item,tier(item))
	var selected := extra-1 if extra>=0 else int(equipped)
	for i in [0,1,3,4]:
		var active: bool = i==selected
		slots[i].get_theme_stylebox("normal").bg_color = Color("ffcd7f") if active else Color("142b26ec")
		slots[i].add_theme_color_override("font_color",Color("142b26") if active else Color.WHITE)
	reticle.position = (size-reticle.size)/2

func aim() -> int:
	var eye: Camera3D = game.eye
	for step in range(1,34):
		var p := eye.position-eye.basis.z*step*0.1
		if p.y<game.elevation(p)-0.05: break
		var tree := nearby(p,0.4)
		if tree>=0: return tree
	return -1

func use_axe(dt: float):
	target = aim()
	swing = maxf(0,swing-dt)
	var arc := sin(PI*swing/swing_time)
	axe.rotation.x = -0.66-arc
	axe.rotation.z = -0.34+arc*0.73
	reticle.modulate = Color("ffc361") if target>=0 else Color.WHITE
	game.hud.text = "AXE    /    ∞ logs" if game.pause_menu.god_mode else "AXE    /    %d logs" % logs
	game.hints.text = "Aim at a trunk    •    Hold %s to chop    •    1   Shovel    •    I   Inventory" % game.controls.label("Dig")
	game.alerts.visible = game.notice_time>0 or target>=0
	var needed: int = 1 if game.resort.yard.vehicle==2 else Equipment.HITS[game.axe_tier]
	game.alerts.text = game.notice if game.notice_time>0 else ("Chop    •    One hit" if needed==1 else "Chop    %d / %d" % [hits.get(target,0),needed])
	if swing>0 or not (game.buffered==-1 or game.controls.held("Dig")): return
	game.buffered = 0
	swing = swing_time
	if target>=0: chop(target)

func chop(i: int):
	if game.axe_tier<0 or i<0 or felled.has(i): return
	hits[i] = 10 if game.resort.yard.vehicle==2 else hits.get(i,0)+1
	var tree := trunks[i]
	var away: Vector3 = tree.position-game.eye.position
	away.y = 0
	away = away.normalized()
	game.sound.play_chop(hits[i]>=Equipment.HITS[game.axe_tier])
	game.tools.scatter(tree.position+Vector3.UP-away*0.24,-1)
	if hits[i]<Equipment.HITS[game.axe_tier]: return
	game.career.dirty = true
	felled[i] = true
	var amount: int = 8 if game.resort.yard.vehicle==2 else Equipment.LOGS[game.axe_tier]
	logs += amount
	game.notice = "+%d %s logs    •    %d in inventory" % [amount,game.decks.species,logs]
	game.notice_time = 2.3
	var rest := tree.basis
	var axis := Vector3.UP.cross(away).normalized()
	var tip := tree.position+away*8
	var angle := PI/2-atan2(game.elevation(tip)-tree.position.y,8)
	var fall := tree.create_tween()
	var tilt := func(a): tree.basis = Basis(axis,a)*rest
	fall.tween_method(tilt,0.0,angle,1.2).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	fall.tween_method(tilt,angle,angle-0.075,0.12)
	fall.tween_method(tilt,angle-0.075,angle,0.15)
	fall.tween_interval(0.55)
	fall.tween_property(tree,"scale",Vector3.ONE*0.01,0.32)
	fall.tween_callback(tree.hide)

func tier(item: int) -> int:
	return 4 if game.pause_menu.god_mode else game.career.park[Equipment.FIELDS[item]]

func select_extra(item: int):
	if tier(item)<0:
		game.career.announce("%s   Bike park   /   Shop   /   Grass cutter & Pickaxe" % game.controls.label("Park"))
		return
	equip(false,item)

func refresh_equipment():
	if not equipped: return
	if (extra<0 and game.axe_tier<0) or (extra>=0 and tier(extra)<0):
		equip(false)
	elif extra>=0: Equipment.finish(finish,tier(extra))

func setup_extra():
	axe.add_child(pick)
	axe.add_child(cutter)
	pick.hide()
	cutter.hide()
	game.cylinder(pick,Vector3(0,-0.025,0),0.021,0.018,0.82,"945832")
	game.cylinder(pick,Vector3(0,-0.30,0),0.025,0.025,0.19,"20282b")
	game.cylinder(pick,Vector3(0,0.30,0),0.042,0.044,0.094,"222c33")
	for side in [-1,1]:
		var tip: MeshInstance3D = game.cylinder(pick,Vector3(side*0.113,0.282,0),0.04,0.004 if side<0 else 0.019,0.226,"ffffff")
		tip.material_override = finish
		tip.rotation.z = -side*1.79
	cutter.add_child(rotor)
	game.cylinder(cutter,Vector3(0,0.135,0),0.019,0.015,1.10,"9ea7ae")
	game.cylinder(cutter,Vector3(0,0.068,0),0.028,0.028,0.20,"223234")
	game.cylinder(cutter,Vector3(0,0.44,0),0.027,0.027,0.04,"df8b27")
	rotor.position.y = 0.68
	rotor.rotation.x = 1.24
	game.cylinder(rotor,Vector3.ZERO,0.114,0.099,0.04,"212e2c")
	game.cylinder(rotor,Vector3.UP*0.026,0.084,0.068,0.028,"ffffff").material_override = finish
	for index in 3:
		var line: MeshInstance3D = game.cylinder(rotor,Vector3.DOWN*0.021,0.006,0.006,0.48,"ffbf3f")
		line.rotation.z = PI/2
		line.rotation.y = index*PI/3

func use_extra(dt: float):
	var lawn := extra==Equipment.Item.CUTTER
	var power := tier(extra)
	var spot: Vector3 = game.shovel_target() if lawn else Vector3.INF
	var grounds = game.grounds
	grounds.aimed = -1 if lawn else grounds.aim()
	var id: int = grounds.aimed
	var valid := spot.is_finite() if lawn else id>=0
	swing = maxf(0,swing-dt)
	var arc := sin(PI*swing/swing_time)
	if lawn:
		axe.rotation = Vector3(-1.80,0.21+arc*0.74,-0.08)
		rotor.rotation.y += dt*(49 if swing>0 else 0)
		if valid:
			game.marker.surface_begin(Mesh.PRIMITIVE_LINE_STRIP)
			for i in 49:
				var p: Vector3 = spot+Vector3.RIGHT.rotated(Vector3.UP,i*TAU/48)*Equipment.CUT_RADIUS[power]
				p.y = game.elevation(p)+0.045
				game.marker.surface_add_vertex(p)
			game.marker.surface_end()
	else:
		axe.rotation = Vector3(-0.66-arc*1.3,0.25,-0.34+arc*0.73)
	reticle.modulate = Color("9fffb4") if valid else Color.WHITE
	game.hud.text = Equipment.name_for(extra,power).to_upper()+"     /     "+Equipment.stats(extra,power)
	var task := "sweep across grass" if lawn else "break a rock"
	game.hints.text = "Hold %s to %s     •     1   Shovel     •     I   Inventory" % [game.controls.label("Dig"),task]
	game.alerts.visible = game.notice_time>0 or id>=0
	game.alerts.text = game.notice if game.notice_time>0 else "%s     •     %d / %d hits" % [grounds.mineral,grounds.damage.get(id,0),Equipment.ROCK_HITS[power]]
	if swing>0 or not (game.buffered==-1 or game.controls.held("Dig")): return
	game.buffered = 0
	swing = swing_time
	if lawn and valid: grounds.mow(spot,Equipment.CUT_RADIUS[power])
	elif id>=0: grounds.strike(id,power)
