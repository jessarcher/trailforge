extends Node3D

const Equipment = preload("res://equipment.gd")
var edge := StandardMaterial3D.new()
var swing_time: float:
	get: return Equipment.SWING[maxi(0,game.axe_tier)]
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
	axe.hide()
	game.add_child(bar)
	bar.add_theme_constant_override("separation",5)
	for text in ["1   Shovel","2   Axe","I   Logs"]:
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
				if felled.has(i): continue
				var d: Vector3 = p-trunks[i].position
				if (planting or d.y<6) and d.x*d.x+d.z*d.z<radius*radius: return i
	return -1

func obstructs(plan) -> bool:
	if game.level()==0 and not game.course: return false
	for i in trunks.size():
		if not felled.has(i) and plan.contains(trunks[i].position): return true
	return false

func equip(use_axe: bool):
	equipped = use_axe and game.axe_tier>=0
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
	for i in 2:
		var active := i==int(equipped)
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
	game.notice = "+%d logs    •    %d in inventory" % [amount,logs]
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
