extends RefCounted

enum Item { SHOVEL, AXE, LIFT, BUCKET }
const NAMES := ["Wooden","Iron","Steel","Titanium","Mythic"]
const TINT := [Color("d99c61"),Color("b8c9c9"),Color("71d4fb"),Color("d1a2ff"),Color("ffcb58")]
const CAPACITY := [3,5,8,10,12]
const STROKE := [0.25,0.20,0.16,0.125,0.09]
const HITS := [3,2,2,1,1]
const SWING := [0.39,0.35,0.27,0.25,0.19]
const LOGS := [4,4,5,5,7]
const PRICES := [[0,200,400,700,1050],[100,175,325,550,850],[450],[1200]]
const FIELDS := ["shovel","axe","lift","bucket"]
const FEE := 30

static func next(data: Dictionary, item: int) -> int:
	if item>=Item.LIFT: return int(data[FIELDS[item]])
	return data[FIELDS[item]]+1

static func price(data: Dictionary, item: int) -> int:
	var tier := next(data,item)
	return PRICES[item][tier] if tier<PRICES[item].size() else 0

static func name_for(item: int, tier: int) -> String:
	if item==Item.LIFT: return "Bike lift"
	if item==Item.BUCKET: return "Power bucket"
	if tier<0: return "No axe"
	return NAMES[tier]+(" shovel" if item==Item.SHOVEL else " axe")

static func stats(item: int, tier: int) -> String:
	if tier<0: return "Buy one to harvest timber"
	if item==Item.SHOVEL: return "%d scoops   •   %.1f strokes/s" % [CAPACITY[tier],1.0/STROKE[tier]]
	return "%d %s   •   %d logs   •   %.1f swings/s" % [HITS[tier],"hit" if HITS[tier]==1 else "hits",LOGS[tier],1.0/SWING[tier]]

static func finish(mat: StandardMaterial3D, tier: int):
	mat.albedo_color = TINT[maxi(0,tier)]
	mat.metallic = 0.0 if tier<=0 else 0.42
	mat.roughness = 0.83 if tier<=0 else 0.38
