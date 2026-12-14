extends RefCounted

const Plan = preload("res://jump_plan.gd")

# Only join banks that flow in the same direction. Across an S-turn
# the bank needs to change sides, so keep the two tapers and fair the seam.
static func outlet(p: Plan) -> Vector3:
	return p.forward.rotated(Vector3.UP,-p.turn*p.sweep*0.5)

static func continues(a: Plan, b: Plan) -> bool:
	if a.turn==0 or a.turn!=b.turn: return false
	var exit := a.trail_point(0,1)
	var entry := b.trail_point(0,0)
	var limit := minf(minf(a.size.x,b.size.x),minf(a.size.z,b.size.z)*0.47)
	if exit.distance_to(entry)>limit: return false
	var direction := outlet(a)
	return direction.dot(b.forward.rotated(Vector3.UP,b.turn*b.sweep*0.5))>0.42 and absf((entry-exit).dot(direction.cross(Vector3.UP)))<limit*0.50

# Offer M even if a clean end-to-end join falls between grid vertices.
static func preceding(w, plan: Plan) -> int:
	if plan.turn==0 or plan.touches_wood: return -1
	var entry := plan.trail_point(0,0)
	var best := -1
	var limit: float = plan.size.x if plan.overlaps else w.STEP*0.25
	for source in [w.career.features,w.career.extras]:
		for id in source:
			var f: Dictionary = source[id]
			if f.map!=w.map_id or f.kind!=plan.kind or not f.has("recipe") or f.recipe[11]: continue
			if not f.box.grow(limit+w.STEP).has_point(Vector2(entry.x,entry.z)): continue
			var a: Plan = w.removal.shape(f)
			var gap := a.trail_point(0,1).distance_to(entry)
			if gap<limit and continues(a,plan):
				best = id
				limit = gap
	return best

static func bank_height(p: Plan, uv: Vector2, end: bool) -> float:
	var t := clampf(uv.y,0,1)
	t -= p.bias*t*(1-t)
	return p.bank(uv.x)*p.bank_fade(t if end else 1-t)

# Select cells shared by the two surfaces or directly across a grid edge.
# Bounding boxes alone include empty ground inside the curve of a berm.
static func contact(w, a: Plan, b: Plan, bounds: Rect2) -> Dictionary:
	var result := {}
	var lo := Vector2i((bounds.position/w.STEP).floor())
	var hi := Vector2i((bounds.end/w.STEP).ceil())
	for z in range(maxi(lo.y,1-w.HALF),mini(hi.y+1,w.HALF)):
		for x in range(maxi(lo.x,1-w.HALF),mini(hi.x+1,w.HALF)):
			var i: int = (z+w.HALF)*w.N+x+w.HALF
			if w.packed[i] not in [1,Plan.BANK_SURFACE]: continue
			var p: Vector3 = w.removal.position_of(i)
			if not a.contains(p): continue
			if b.contains(p): result[i] = 0
			else:
				for j in [i-1,i+1,i-w.N,i+w.N]:
					if w.packed[j] in [1,Plan.BANK_SURFACE] and b.contains(w.removal.position_of(j)):
						result[i] = 0
						result[j] = 0
	return result

static func make(w, first: int, second: int) -> Dictionary:
	var fa: Dictionary = w.removal.feature(first)
	var fb: Dictionary = w.removal.feature(second)
	var a: Plan = w.removal.shape(fa)
	var b: Plan = w.removal.shape(fb)
	if not a or not b or a.recipe[11] or b.recipe[11]: return {}
	if continues(b,a):
		var swap := a
		a = b
		b = swap
	var banked := continues(a,b)
	var bounds: Rect2 = fa.box.grow(w.STEP).intersection(fb.box.grow(w.STEP))
	if not bounds.has_area(): return {}
	var distance := contact(w,a,b,bounds)
	if distance.is_empty(): return {}
	var radius := clampi(ceili(minf(a.size.x,b.size.x)*0.32/w.STEP),4,12)
	if banked: radius = ceili(maxf(a.size.z,b.size.z)*0.55/w.STEP)
	var around := bounds.grow(radius*w.STEP)
	var others := []
	for source in [w.career.features,w.career.extras]:
		for id in source:
			var f: Dictionary = source[id]
			if id==first or id==second or f.map!=w.map_id or not around.intersects(f.box): continue
			others.append([f.box,w.removal.shape(f)])
	var offsets := [-1,1,-w.N,w.N]
	var frontier := distance.keys()
	# Constrain the brush to this pair. The rest of a connected trail,
	# nearby timber and unbuilt ground never enter the edit.
	for step in range(1,radius+1):
		var next := []
		for i in frontier:
			for delta in offsets:
				var j: int = i+delta
				if distance.has(j) or w.packed[j] not in [1,Plan.BANK_SURFACE]: continue
				var p: Vector3 = w.removal.position_of(j)
				if a.contains(p) or b.contains(p):
					distance[j] = step
					next.append(j)
		frontier = next
		if frontier.is_empty(): break
	var axis := (outlet(a)+b.forward.rotated(Vector3.UP,b.turn*b.sweep*0.5)).normalized()
	var middle := (a.trail_point(0,1)+b.trail_point(0,0))*0.5
	var span := minf(a.size.z,b.size.z)*0.31
	var weights := {}
	var field := {}
	for i in distance:
		var p: Vector3 = w.removal.position_of(i)
		var blocked := false
		for item in others:
			if item[0].has_point(Vector2(p.x,p.z)) and (not item[1] or item[1].contains(p)):
				blocked = true
				break
		if blocked: continue
		var amount := 1-smoothstep(0.0,radius,distance[i])
		var h: float = w.heights[i]
		if banked:
			# Continue the cross-section through both faded ends. Blending
			# across the tangent also handles different widths and heights.
			var u := a.trail_coords(p-a.center)
			var v := b.trail_coords(p-b.center)
			var along := (p-middle).dot(axis)
			var mix := smoothstep(-span,span,along)
			# Interpolate the lateral coordinate first so misaligned
			# crests travel sideways as a single ridge.
			var lateral := lerpf(u.x,v.x,mix)
			u.x = lateral
			v.x = lateral
			var wall := lerpf(bank_height(a,u,true),bank_height(b,v,false),mix)
			# Ease exposed corners back into the slope where a wide
			# bank joins a narrower one. Keep the dirt inside the pair.
			var width := lerpf(a.size.x,b.size.x,mix)
			var rise := lerpf(a.size.y,b.size.y,mix)
			for d in offsets:
				if not w.packed[i+d]:
					wall = minf(wall,rise*minf(1,2.5*w.STEP/width))
					break
			var join_a := smoothstep(0.44,0.59,u.y) if a.contains(p) else 0.0
			var join_b := 1-smoothstep(0.41,0.56,v.y) if b.contains(p) else 0.0
			amount = maxf(join_a,join_b)
			h = lerpf(h,w.original[i]+wall,amount)
		if amount>0:
			weights[i] = amount
			field[i] = h
	# A few Jacobi passes round intersecting ridges without blunting the
	# distant takeoff. Leave the continuous bank profile almost untouched.
	var aligned := banked and absf((a.trail_point(0,1)-b.trail_point(0,0)).dot(axis.cross(Vector3.UP)))<0.08*minf(a.size.x,b.size.x)
	for pass_index in (3 if aligned else (8 if banked else 14)):
		var next := {}
		for i in field:
			var sum := 0.0
			for d in offsets:
				var j: int = i+d
				sum += field.get(j,w.heights[j])
			next[i] = lerpf(field[i],sum*0.25,weights[i]*(0.32 if aligned else 0.78))
		field = next
	var cells := PackedInt32Array()
	var y := PackedFloat32Array()
	for i in field:
		if absf(field[i]-w.heights[i])<0.00005: continue
		cells.append(i)
		y.append(field[i])
	if cells.is_empty(): return {}
	return {"a":first,"b":second,"map":w.map_id,"cells":cells,"y":y,"banked":banked}

static func apply(w, patch: Dictionary, preview := false):
	if not preview:
		w.remember(patch.cells)
		var last: Dictionary = w.history.back()
		last.plan = null
		last.passes = 0
		last.joint = patch
		w.career.joins.append(patch)
	for j in patch.cells.size():
		var i: int = patch.cells[j]
		w.heights[i] = patch.y[j]
		if not preview: w.loose.erase(i)
	w.rebuild(patch.cells,preview)
	if not preview and w.plan==null: w.career.save(w)

static func linked(w, a: int, b: int) -> bool:
	for patch in w.career.joins:
		if (patch.a==a and patch.b==b) or (patch.a==b and patch.b==a): return true
	return false
