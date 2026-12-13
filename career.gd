extends RefCounted

const CAPACITY := [3,5,8,8,10]
const DESIGN_COUNT := [5,8,25,25,25]
const MAP_STAGE := [0,2,3]
const TRAIL_GAP := 16.0
const REWARDS := ["","Full Alpine Clearing  •  Axe  •  5 scoops  •  8 designs",
	"Gumtree Ridge  •  8 scoops  •  All designs","Gravity Run  •  All maps",
	"Sandbox  •  10 scoops  •  Faster shovel  •  One-hit axe"]
var stage := 0
var ridden := 0
var built := 0
var serial := 0
var pending := {}
var trails := [[],[],[]]
var finished := [false,false,false]
var path := "user://trailforge-v1.save"
var dirty := false
var toast := ""
var toast_time := 0.0
var first_ride := 0.0
var archived := {}
var park := {"credits":0,"stamps":{},"routes":{},"lift":false,"bucket":false,"power":false}

func available(index: int) -> bool:
	return index>=0 and index<MAP_STAGE.size() and stage>=MAP_STAGE[index]

func unlock(level: int):
	stage = level
	announce(("Sandbox open!    " if stage==4 else "Unlocked    /    ")+REWARDS[stage],6.0)
	dirty = true

func announce(message: String, duration := 2.5):
	toast = message
	toast_time = duration

func complete(map: int, plan) -> int:
	dirty = true
	serial += 1
	if stage<3:
		built += 1
		# Store a compact footprint, independent of the editor's undo stack.
		pending[serial] = {"map":map,"center":plan.center,"forward":plan.forward,"size":plan.size,
			"turn":plan.turn,"radius":plan.bend_radius,"distance":0.0}
		if stage==0 and built==5:
			announce("Five built!    Esc  →  Bike garage  →  Spawn and ride",5)
	elif stage==3 and not finished[map]:
		var point := Vector2(plan.center.x,plan.center.z)
		for feature in trails[map]:
			if feature.point.distance_to(point)<0.6: return serial
		trails[map].append({"id":serial,"point":point})
		if trail_length(map)>=3:
			finished[map] = true
			announce("Trail complete!    %d / 3 maps" % finished.count(true),4.0)
			if finished.count(true)==3: unlock(4)
	return serial

# Any feature can be the middle of the final three-feature line.
func trail_length(map: int) -> int:
	if finished[map]: return 3
	var longest := 0
	for a in trails[map]:
		var count := 1
		for b in trails[map]:
			if b.id!=a.id and b.point.distance_to(a.point)<=TRAIL_GAP: count += 1
			if count>=3: return 3
		longest = maxi(longest,count)
	return longest

func undo(map: int, id: int):
	if pending.erase(id):
		built -= 1
		if built<5: first_ride = 0
	if not finished[map]:
		trails[map] = trails[map].filter(func(f): return f.id!=id)
	dirty = true

func reset_map(map: int):
	for id in pending.keys():
		if pending[id].map==map: undo(map,id)
	trails[map] = []
	dirty = true

func ride(map: int, start: Vector3, end: Vector3):
	if stage>=3: return
	var step := end-start
	step.y = 0
	var length := step.length()
	if length<0.0001: return
	if stage==0 and built>=5:
		first_ride += length
		if first_ride>=1.5: unlock(1)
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
					if stage==1 and ridden>=25: unlock(2)
					elif stage==2 and ridden>=100:
						pending.clear()
						unlock(3)
						return
					break

func goal(map: int) -> Array:
	match stage:
		0:
			if built<5: return ["ALPINE STARTER","Finish %d more %s, then ride" % [5-built,"build" if built==4 else "builds"],built,5]
			return ["FIVE BUILT","Esc  →  Bike garage  •  Pedal to unlock the clearing",5,5]
		1,2:
			var target := 25 if stage==1 else 100
			var next := "Gumtree Ridge" if stage==1 else "Gravity Run"
			return [next.to_upper(),"Build and ride %d more  •  %d waiting here" % [target-ridden,waiting(map)],ridden,target]
		3:
			var hint := "Trail done here  •  Esc  →  Choose map" if finished[map] else "New trail  •  %d / 3 nearby builds (within 16 m)" % trail_length(map)
			return ["FINAL TRAILS",hint,finished.count(true),3]
	return ["SANDBOX","All trails complete  •  Fast shovel and one-hit axe",3,3]

func waiting(map: int) -> int:
	var count := 0
	for f in pending.values():
		if f.map==map: count += 1
	return count

# Only modified tiles are stored. Untouched terrain is regenerated from the
# fixed seed. Avoid serialising editor nodes or any executable objects.
func snapshot(world):
	if world.course: return
	var y := PackedFloat32Array()
	var mask := PackedByteArray()
	var tiles: Array = world.detailed.keys()
	for id in tiles:
		var base: int = (id%world.TILES)*world.TILE+floori(float(id)/world.TILES)*world.TILE*world.N
		for row in world.TILE+1:
			var start: int = base+row*world.N
			y.append_array(world.heights.slice(start,start+world.TILE+1))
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
	finished = data.finished
	trails = data.trails
	archived = data.maps
	park.merge(data.get("park",{}),true)
	return data.map if available(data.map) else 0

func save(world):
	if not dirty or path=="": return
	snapshot(world)
	var file := FileAccess.open_compressed(path+".new",FileAccess.WRITE,FileAccess.COMPRESSION_ZSTD)
	if file:
		file.store_var({"version":1,"stage":stage,"ridden":ridden,"built":built,"serial":serial,
			"pending":pending,"trails":trails,"finished":finished,"map":0 if world.course else world.map_id,"maps":archived,"park":park})
		var ok := file.get_error()==OK
		file.close()
		if ok and DirAccess.rename_absolute(path+".new",path)==OK:
			dirty = false
			return
	announce("Could not save progress. Check available disk space.",6)
