extends RefCounted

const SPACING := 1.25
const START := [72.0,86.0,106.0,122.0]
const LENGTH := [116.0,164.0,184.0,196.0]
const WIDTH := [28.0,34.0,40.0,42.0]
const MIN_LENGTH := [90,128,150,160]

static func boundary(chapter: int, percent: int) -> Rect2:
	var width: float = WIDTH[chapter]*percent/100
	var length := maxf(MIN_LENGTH[chapter],roundf(LENGTH[chapter]*percent/100))
	return Rect2(-width/2,START[chapter]-length,width,length)

# Bounds include both shoulders, including the outside arc of a berm.
static func footprint(plan) -> Rect2:
	var box := Rect2(Vector2(plan.center.x,plan.center.z),Vector2.ZERO)
	var segments := 32 if plan.turn!=0 else 1
	for i in segments+1:
		for side in [-1,1]:
			var point: Vector3 = plan.trail_point(side,float(i)/segments)
			box = box.expand(Vector2(point.x,point.z))
	return box

static func clear_tests(route: Dictionary):
	for key in ["pro","review0","review1","review2","air0","air1","air2"]:
		route.erase(key)

static func crowded(features: Dictionary, ids: Array, z: float) -> bool:
	for id in ids:
		if absf(features[id].center.z-z)<SPACING: return true
	return false

static func percent(career, map: int, chapter: int) -> int:
	var slot: int = career.club.slots.get(map,0)
	if slot==0 and map<3: return career.park.sizes[chapter]
	return career.club.sizes.get(3*map+slot,100)

static func survey(career, map: int):
	var chapter: int = career.Valley.area_index(map,career.stage)
	var slot: int = career.club.slots.get(map,0)
	var area := boundary(chapter,percent(career,map,chapter))
	area.position.x += [0,-43,43][slot]
	career.park.routes[map] = route_for(career,map,area,career.park.routes.get(map,{}))
	# An edit can land in a different plot from the one currently selected.
	for i in 3:
		var key := map*3+i
		if i==slot or not career.club.alternates.has(key): continue
		var other: Dictionary = career.club.alternates[key]
		var plot := boundary(chapter,career.club.sizes.get(key,100))
		plot.position.x += [0,-43,43][i]
		career.club.alternates[key] = route_for(career,map,plot,other)

static func route_for(career, map: int, area: Rect2, previous: Dictionary) -> Dictionary:
	var ids := []
	var styles := {}
	# Newest wins if a feature has been rebuilt on the same spot.
	var keys: Array = career.features.keys()
	keys.reverse()
	for id in keys:
		var f: Dictionary = career.features[id]
		if f.map!=map or not area.encloses(f.box): continue
		if crowded(career.features,ids,f.center.z): continue
		ids.append(id)
		styles[f.kind] = true
	ids.sort_custom(func(a,b): return career.features[a].center.z>career.features[b].center.z)
	if previous.get("area")==area and previous.builds==ids: return previous
	var anchors := [Vector3(area.get_center().x,0,area.end.y)]
	for id in ids: anchors.append(career.features[id].center)
	anchors.append(Vector3(area.get_center().x,0,area.position.y))
	# Smooth lateral transitions, with enough samples to steer at speed.
	var points := PackedVector3Array([anchors[0]])
	var gates := PackedInt32Array()
	var length := 0.0
	var last_gate := 0.0
	for j in range(1,anchors.size()):
		var a: Vector3 = anchors[j-1]
		var b: Vector3 = anchors[j]
		var n := maxi(1,ceili(a.distance_to(b)*2))
		for i in range(1,n+1):
			var t := float(i)/n
			var point := Vector3(lerpf(a.x,b.x,smoothstep(0,1,t)),0,lerpf(a.z,b.z,t))
			length += points[-1].distance_to(point)
			points.append(point)
			if length-last_gate>=12:
				gates.append(points.size()-1)
				last_gate = length
	if length-last_gate<7 and not gates.is_empty(): gates.resize(gates.size()-1)
	gates.append(points.size()-1)
	return {"area":area,"builds":ids,"styles":styles.size(),
		"points":points,"length":length,"gates":gates,"yaw":0.0}
