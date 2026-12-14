extends RefCounted

const Plan = preload("res://jump_plan.gd")
const STROKES := 8
var game
var active := false
var wait_release := false
var choices := []
var selected := 0
var feature_id := -1
var title := ""
var progress := 0
var cells := PackedInt32Array()
var before := PackedFloat32Array()
var target := PackedFloat32Array()
var masks := PackedByteArray()
var edge := PackedInt32Array()
var point := Vector3.ZERO
var affected := []

func index_at(p: Vector3) -> int:
	return (roundi(p.z/game.STEP)+game.HALF)*game.N+roundi(p.x/game.STEP)+game.HALF

func position_of(i: int) -> Vector3:
	return Vector3((i%game.N-game.HALF)*game.STEP,0,(floori(float(i)/game.N)-game.HALF)*game.STEP)

func feature(id: int) -> Dictionary:
	var c = game.career
	return c.features[id] if c.features.has(id) else c.extras[id]

# Recreate only the analytic shape. The normal constructor also scans the
# entire grid and would bake the feature being removed into the result.
func shape(f: Dictionary) -> Plan:
	if not f.has("recipe"): return null
	var a: Array = f.recipe
	var plan := Plan.new(game,f.center,a[3],a[0],a[4]/100.0,f.get("merge",false),
		Vector3(a[5],a[6],a[7])/100.0,a[8]/100.0,a[9]/100.0,a[10],true,a[12] if a.size()>12 else -1)
	plan.recipe[11] = a[11]
	return plan

func candidates(p: Vector3) -> Array:
	var ids := []
	if not p.is_finite(): return ids
	var i := index_at(p)
	if not game.packed[i]: return ids
	var at := position_of(i)
	for source in [game.career.features,game.career.extras]:
		for id in source:
			var f: Dictionary = source[id]
			if f.map!=game.map_id or not f.box.grow(game.STEP).has_point(Vector2(at.x,at.z)): continue
			var plan := shape(f)
			if not plan or plan.contains(at): ids.append(id)
	ids.sort()
	ids.reverse()
	# Old God Mode saves have only a compacted surface. Never treat a
	# built-in test course as an editable legacy patch.
	if ids.is_empty() and not game.course: ids.append(-1)
	return ids

func begin(at: Vector3):
	choices = candidates(at)
	if choices.is_empty():
		game.notice = "Aim at a finished build with the shovel."
		game.notice_time = 2
		return
	point = at
	selected = 0
	game.buffered = 0
	game.hold = 0
	wait_release = game.controls.held("Dig")
	prepare()

func prepare():
	feature_id = choices[selected]
	title = Plan.NAMES[feature(feature_id).kind] if feature_id>=0 else "Connected legacy patch"
	var shape_to_remove := shape(feature(feature_id)) if feature_id>=0 else null
	var nearby := {}
	var protected := []
	var bounds: Rect2 = feature(feature_id).box.grow(game.STEP) if feature_id>=0 else Rect2()
	affected.clear()
	for patch in game.career.joins:
		if patch.map==game.map_id and feature_id in [patch.a,patch.b]:
			affected.append(patch)
			var partner: int = patch.a if patch.b==feature_id else patch.b
			bounds = bounds.merge(feature(partner).box.grow(game.STEP))
	for source in [game.career.features,game.career.extras]:
		for id in source:
			var other: Dictionary = source[id]
			if id==feature_id or other.map!=game.map_id: continue
			if feature_id>=0 and not bounds.intersects(other.box): continue
			# Old saves without a recipe only know the bounding box.
			if not shape_to_remove or not other.has("recipe"):
				protected.append(other.box.grow(game.STEP*0.5))
			else:
				nearby[id] = shape(other)
	nearby.sort()
	var region := {}
	if feature_id<0:
		region = legacy_patch(protected)
	else:
		var lo := Vector2i((bounds.position/game.STEP).floor())
		var hi := Vector2i((bounds.end/game.STEP).ceil())
		for z in range(maxi(lo.y,1-game.HALF),mini(hi.y+1,game.HALF)):
			for x in range(maxi(lo.x,1-game.HALF),mini(hi.x+1,game.HALF)):
				var i: int = (z+game.HALF)*game.N+x+game.HALF
				if not game.packed[i]: continue
				var p := position_of(i)
				if shape_to_remove and not shape_to_remove.contains(p): continue
				if not shape_to_remove and not feature(feature_id).box.grow(0.001).has_point(Vector2(p.x,p.z)): continue
				if outside_boxes(p,protected): region[i] = true
	# A continuous bank changes both ends. Restore the surviving end's
	# original taper even where it lies outside the removed piece.
	for patch in affected:
		for i in patch.cells: region[i] = true
	if region.is_empty():
		clear()
		game.notice = "Shared ground protected. Aim at a separate section."
		game.notice_time = 3
		return
	cells = PackedInt32Array(region.keys())
	edge.clear()
	before.resize(cells.size())
	masks.resize(cells.size())
	target.resize(cells.size())
	var offsets := [-1,1,-game.N,game.N]
	for j in cells.size():
		var i := cells[j]
		before[j] = game.heights[i]
		var base: float = game.original[i]
		var height: float = game.course.built_heights[i] if game.course else base
		var mask: int = game.course.surface[i] if game.course else 0
		var p := position_of(i)
		# Replay the remaining intersecting shapes in their build order.
		for id in nearby:
			var other: Plan = nearby[id]
			if not other.contains(p): continue
			var h := other.deck_height(game,p) if feature(id).get("framed",false) else other.surface(base,p-other.center)
			if mask: h = other.joined_height(h,height,base)
			if other.recipe[11] and not other.grade_run: h = maxf(h,height)
			height = h
			mask = 2 if other.recipe[11] else (Plan.BANK_SURFACE if other.turn!=0 and not other.old_bank else 1)
		target[j] = height
		masks[j] = mask
		for side in 4:
			if not region.has(i+offsets[side]): edge.append(i*4+side)
	# Keep other joins, including one underneath a removed crossing.
	if not game.career.joins.is_empty():
		for j in cells.size(): region[cells[j]] = j
		for patch in game.career.joins:
			if patch.map!=game.map_id or feature_id in [patch.a,patch.b]: continue
			for k in patch.cells.size():
				var i: int = patch.cells[k]
				if region.has(i) and masks[region[i]] in [1,Plan.BANK_SURFACE]:
					target[region[i]] = patch.y[k]
	active = true
	progress = 0
	draw()

func outside_boxes(p: Vector3, boxes: Array) -> bool:
	for box in boxes:
		if box.has_point(Vector2(p.x,p.z)): return false
	return true

func legacy_patch(protected: Array) -> Dictionary:
	var start := index_at(point)
	var kind: int = game.packed[start]
	var pending := [start]
	var region := {}
	while not pending.is_empty():
		var i: int = pending.pop_back()
		if region.has(i) or game.packed[i]!=kind: continue
		if not outside_boxes(position_of(i),protected): continue
		region[i] = true
		for n in [i-1,i+1,i-game.N,i+game.N]:
			if n>=0 and n<game.packed.size() and not region.has(n): pending.append(n)
	return region

func draw():
	game.wire.clear_surfaces()
	game.wire.surface_begin(Mesh.PRIMITIVE_LINES)
	game.ink_guide.albedo_color = Color("ff994e")
	for segment in edge:
		var p := position_of(segment>>2)
		var side := segment%4
		var out: Vector3 = [Vector3.LEFT,Vector3.RIGHT,Vector3.FORWARD,Vector3.BACK][side]*game.STEP*0.5
		for sign_x in [-1,1]:
			var v: Vector3 = p+out+out.cross(Vector3.UP)*sign_x
			v.y = game.elevation(v)+0.06
			game.wire.surface_add_vertex(v)
	game.wire.surface_end()

func describe():
	var keys = game.controls
	var action := "Dig out" if progress<5 else "Level ground"
	var tip := "Hold %s to dig and level" % keys.label("Dig")
	if feature_id<0: tip += " the whole connected patch"
	if choices.size()>1 and progress==0: tip += "    •    %s   Next build" % keys.label("Deposit")
	if wait_release: tip = "Release %s, then hold it to start." % keys.label("Dig")
	game.guide.text = "REMOVE    /    %s    •    %s    %d%%\n%s\n%s   Cancel and restore" % [title,action,roundi(100.0*progress/STROKES),tip,keys.label("Cancel plan")]
	game.guide.show()

func step(at: Vector3):
	if wait_release or game.cooldown>0: return
	if not game.controls.held("Dig") and game.buffered!=-1: return
	if at.is_finite() and cells.has(index_at(at)):
		point = at
	elif progress>0 and Vector2(game.eye.position.x-point.x,game.eye.position.z-point.z).length()<=6:
		# The surface can drop below the shovel ray as the build shrinks.
		at = point
		at.y = game.elevation(point)
	else:
		return
	game.buffered = 0
	progress += 1
	game.cooldown = game.stroke_time
	game.swing_mode = -1 if progress<=5 else 0
	game.sound.play_stroke(-1)
	game.tools.scatter(at,-1)
	if progress==STROKES:
		finish()
		return
	for j in cells.size():
		game.heights[cells[j]] = lerpf(before[j],target[j],float(progress)/STROKES)
	game.rebuild(cells,true)
	draw()

# A half-removed outline is a preview. Autosaves keep the complete build.
func saved_heights(terrain: PackedFloat32Array) -> PackedFloat32Array:
	if not active or progress==0: return terrain
	var result := terrain.duplicate()
	for j in cells.size(): result[cells[j]] = before[j]
	return result

func clear():
	active = false
	progress = 0
	game.buffered = 0
	wait_release = game.controls.held("Dig")
	game.wire.clear_surfaces()
	game.guide.hide()
	cells = PackedInt32Array()
	before = PackedFloat32Array()
	target = PackedFloat32Array()
	masks = PackedByteArray()
	edge.clear()

func cancel():
	if not active: return
	if progress:
		for j in cells.size(): game.heights[cells[j]] = before[j]
		game.rebuild(cells,true)
	clear()

func finish():
	var c = game.career
	game.remember(cells)
	var last: Dictionary = game.history.back()
	last.y = before
	last.removed = feature_id
	last.deck = {}
	last.joins = affected.duplicate()
	for patch in affected: c.joins.erase(patch)
	if feature_id>=0:
		last.record = feature(feature_id)
		last.sandbox = c.extras.has(feature_id)
		if c.pending.has(feature_id): last.unridden = c.pending[feature_id]
		c.undo(game.map_id,feature_id)
	for j in cells.size():
		var i := cells[j]
		if game.planks.has(i) and masks[j]!=2:
			last.deck[i] = game.planks[i]
			game.planks.erase(i)
		game.loose.erase(i)
		game.heights[i] = target[j]
		game.packed[i] = masks[j]
		if masks[j]==2 and game.course and game.course.deck.has(i): game.planks[i] = game.course.deck[i]
	game.rebuild(cells)
	game.decks.sync(game)
	clear()
	game.notice = "%s removed    •    %s   Undo" % [title,game.controls.label("Undo")]
	game.notice_time = 3
	c.save(game)

func restore(last: Dictionary):
	var c = game.career
	c.dirty = true
	game.planks.merge(last.deck,true)
	c.joins.append_array(last.joins)
	if last.removed<0: return
	var source: Dictionary = c.extras if last.sandbox else c.features
	source[last.removed] = last.record
	source.sort()
	if last.has("unridden"):
		c.pending[last.removed] = last.unridden
		c.built += 1
	if not game.course: game.park.prepare_area()
