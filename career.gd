extends RefCounted

const Equipment = preload("res://equipment.gd")
const DESIGN_COUNT := [6,8,25,25,25]
const MAP_STAGE := [0,2,3]
const Valley = preload("res://resort/valley.gd")
var club := Valley.defaults()
var stage := 0
var ridden := 0
var built := 0
var serial := 0
const Check = preload("res://trail_check.gd")
var pending := {}
var features := {}
# God Mode builds can be removed without counting towards the season.
var extras := {}
var joins := []
var local_rides := [0,0,0]
var path := "user://trailforge-v1.save"
var dirty := false
var toast := ""
var toast_time := 0.0
var archived := {}
var park := {"credits":0,"stamps":{},"routes":{},"lift":false,"bucket":false,"power":false,
	"sizes":[100,100,100,100],"shovel":0,"axe":-1,"cutter":-1,"pick":-1,"grounds":{},"medals":[0,0,0,0],"intro":false}

func available(index: int) -> bool:
	return (index>=0 and index<MAP_STAGE.size() and stage>=MAP_STAGE[index]) or Valley.region_open(self,index)

func announce(message: String, duration := 2.5):
	toast = message
	toast_time = duration

func complete(map: int, plan, sandbox := false) -> int:
	dirty = true
	serial += 1
	var feature := {"map":map,"kind":plan.kind,"center":plan.center,"box":Check.footprint(plan),
		"recipe":plan.recipe.duplicate(),"merge":plan.merge}
	if plan.recipe[11]: feature.framed = true
	if sandbox:
		extras[serial] = feature
		return serial
	built += 1
	# Store a compact footprint, independent of the editor's undo stack.
	pending[serial] = {"map":map,"center":plan.center,"forward":plan.forward,"size":plan.size,
		"turn":plan.turn,"radius":plan.bend_radius,"distance":0.0}
	features[serial] = feature
	Check.survey(self,map)
	return serial

func undo(map: int, id: int):
	if extras.has(id) and extras[id].map==map:
		extras.erase(id)
		dirty = true
		return
	if features.has(id) and features[id].map==map:
		features.erase(id)
		Check.survey(self,map)
		dirty = true
	if pending.has(id) and pending[id].map==map:
		pending.erase(id)
		built -= 1
		dirty = true

func clear_extras(map: int):
	joins = joins.filter(func(p): return p.map!=map)
	for id in extras.keys():
		if extras[id].map==map: extras.erase(id)

func reset_map(map: int):
	park.grounds.erase(map)
	clear_extras(map)
	for slot in 3:
		club.alternates.erase(map*3+slot)
		if club.trails.has(map*3+slot): club.trails[map*3+slot].open = false
	park.routes.erase(map)
	for id in features.keys():
		if features[id].map==map: features.erase(id)
	for id in pending.keys():
		if pending[id].map==map: undo(map,id)
	dirty = true

func ride(map: int, start: Vector3, end: Vector3):
	var fee := 0
	var step := end-start
	step.y = 0
	var length := step.length()
	if length<0.0001: return
	# Sample the travelled line, including small features between frames.
	var samples := ceili(length/0.14)
	for id in pending.keys():
		var f: Dictionary = pending[id]
		if f.map!=map: continue
		var delta: Vector3 = start-f.center
		delta.y = 0
		if delta.length()>f.size.x+f.size.z+length: continue
		for j in samples:
			var d := delta+step*((j+0.5)/samples)
			var uv := preload("res://jump_plan.gd").coordinates(d,f.forward,f.size,f.turn,f.radius)
			if absf(uv.x)<=1 and uv.y>=0 and uv.y<=1:
				f.distance += length/samples
				if f.distance>=minf(0.45,f.size.z*0.28):
					pending.erase(id)
					ridden += 1
					dirty = true
					if map<3: local_rides[map] += 1
					fee += Equipment.FEE
					break
	if fee>0:
		park.credits += fee
		announce("First ride    •    +$%d    •    $%d in the tool shop" % [fee,park.credits])

# Only modified tiles are stored. Untouched terrain is regenerated from the
# fixed seed. Avoid serialising editor nodes or any executable objects.
func snapshot(world):
	if world.course: return
	var y := PackedFloat32Array()
	var mask := PackedByteArray()
	var tiles: Array = world.detailed.keys()
	var terrain: PackedFloat32Array = world.removal.saved_heights(world.heights)
	terrain = world.drone.joiner.saved_heights(terrain)
	for id in tiles:
		var base: int = (id%world.TILES)*world.TILE+floori(float(id)/world.TILES)*world.TILE*world.N
		for row in world.TILE+1:
			var start: int = base+row*world.N
			y.append_array(terrain.slice(start,start+world.TILE+1))
			mask.append_array(world.packed.slice(start,start+world.TILE+1))
	archived[world.map_id] = {"tiles":tiles,"y":y,"mask":mask,"logs":world.timber.logs,
		"felled":world.timber.felled.duplicate(),"boards":world.planks.duplicate(),
		"loose":world.loose.duplicate(),"scoops":world.scoops.duplicate(),"spare":world.spare_soil}

func restore(world):
	if not archived.has(world.map_id): return
	var saved: Dictionary = archived[world.map_id]
	var j := 0
	for id in saved.tiles:
		var base: int = (id%world.TILES)*world.TILE+floori(float(id)/world.TILES)*world.TILE*world.N
		for offset in world.dense_samples:
			world.heights[base+offset] = saved.y[j]
			world.packed[base+offset] = saved.mask[j]
			j += 1
	world.timber.logs = saved.logs
	world.timber.plant(saved.felled)
	world.loose = saved.loose.duplicate()
	world.planks = saved.boards.duplicate()
	world.scoops.assign(saved.scoops)
	world.spare_soil = saved.spare
	world.refresh_tiles(saved.tiles)

# Heights and masks are stored in 8 m tiles. Only tile IDs, cell keys
# and saved joins need moving when we add terrain around the old centre.
static func reindex(index: int, old_width: int, new_width: int) -> int:
	var shift := floori((new_width-old_width)*0.5)
	return (floori(float(index)/old_width)+shift)*new_width+index%old_width+shift

func expand_grid(old_tiles: int, new_tiles: int):
	if old_tiles==new_tiles: return
	var old_n := old_tiles*64+1
	var new_n := new_tiles*64+1
	for saved in archived.values():
		for j in saved.tiles.size():
			saved.tiles[j] = reindex(saved.tiles[j],old_tiles,new_tiles)
		for key in ["boards","loose"]:
			var moved := {}
			for i in saved[key]: moved[reindex(i,old_n,new_n)] = saved[key][i]
			saved[key] = moved
	for patch in joins:
		for j in patch.cells.size():
			patch.cells[j] = reindex(patch.cells[j],old_n,new_n)

func load_game() -> int:
	if path=="" or not FileAccess.file_exists(path): return 0
	var file := FileAccess.open_compressed(path,FileAccess.READ,FileAccess.COMPRESSION_ZSTD)
	if file==null: return 0
	var data = file.get_var(false)
	if not data is Dictionary or data.get("version")!=1: return 0
	stage = clampi(data.stage,0,4)
	built = data.built
	ridden = data.ridden
	serial = data.serial
	pending = data.pending
	features = data.get("features",{})
	extras = data.get("extras",{})
	joins = data.get("joins",[])
	# Slots from the original career only tracked the total. Credit rides
	# where the venue is known, and any completed legacy final trails.
	local_rides = data.get("local_rides",[ridden if stage<=1 else 0,0,0])
	if not data.has("local_rides"):
		for i in 3:
			if data.get("finished",[false,false,false])[i]: local_rides[i] = maxi(3,local_rides[i])
	archived = data.maps
	expand_grid(data.get("tiles_per_side",24),32)
	var saved: Dictionary = data.get("park",{})
	park.merge(saved,true)
	club.merge(data.get("club",{}),true)
	if not saved.has("sizes"):
		park.legacy_routes = park.routes
		park.routes = {}
	for map in Valley.NAMES.size():
		if available(map): Check.survey(self,map)
	# Grandfather equipment from careers where land unlocked the tools.
	if not saved.has("shovel"):
		park.shovel = [0,1,2,2,3][stage]
		park.axe = [-1,0,0,0,3][stage]
	return data.map if available(data.map) else 0

func save(world):
	if not dirty or path=="": return
	snapshot(world)
	var file := FileAccess.open_compressed(path+".new",FileAccess.WRITE,FileAccess.COMPRESSION_ZSTD)
	if file:
		file.store_var({"version":1,"tiles_per_side":world.TILES,"stage":stage,"ridden":ridden,"built":built,"serial":serial,
			"club":club,"extras":extras,"joins":joins,"pending":pending,"features":features,"local_rides":local_rides,"map":0 if world.course else world.map_id,"maps":archived,"park":park})
		var ok := file.get_error()==OK
		file.close()
		if ok and DirAccess.rename_absolute(path+".new",path)==OK:
			dirty = false
			return
	announce("Could not save progress. Check available disk space.",6)
