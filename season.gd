extends RefCounted

# The chapter number is also the existing career stage. Old slots enter at
# their next locked reward, keeping their land, contracts and gear.
const MAP := [0,0,1,2]
const VENUE := ["Alpine Clearing","Alpine Clearing","Gumtree Ridge","Gravity Run"]
const NAME := ["Opening Day","After School Jam","Bell Run","Last Chair"]
const RIDER := [0,1,1,2]
const FEATURES := [15,20,22,25]
const STYLES := [2,3,3,3]
const STAMPS := [0,5,5,6]
const BONUS := [150,300,500,800]
const HOST := ["RIVER   /   Trail tester","KAI   /   Trail crew","KAI   /   Race marshal","ZOE   /   Cup champion"]
const STORY := [
	"The lift is up for sale. We’ve got one summer to prove this hill needs a bike park. I’ll ride the first test at learner pace. Build me a line where I can get both wheels off the dirt and land safely.",
	"River’s mates are queueing past the car park. I promised them a jump show after school. Small problem. I promised them YOU would be in it.",
	"The old lift motor is toast. The firies have lent us their cowbells for a fundraiser through the gums. Hit the middle of the gates to make them ring.",
	"We’re one race away from buying the lift for the club. I set the pace. You get the last chair up the mountain. Bring the whole valley home."
]
const ENDING := [
	"River rode the whole thing twice. Their mates bought every opening-day pass. The landowner handed over the keys to the rest of the clearing.",
	"Kai just sent the clip to the local paper. The trail crew at Gumtree Ridge saw it and invited us to put on a fundraiser.",
	"The bell money paid for a new motor. Zoe heard the racket from the next valley. She wants a showdown on Gravity Run.",
	"The club owns the lift! River is teaching the beginners, Kai runs the trail crew and Zoe wants a rematch. The first chair next summer has your name on it."
]
const RULE := [
	"Follow every gate and cross the finish on your wheels.",
	"Land at least 0.35 s of air in one jump. Hold and release Jump to hop.",
	"Pass through the gold centre of at least half the gates. Finish counts too.",
	"Finish within 125% of River’s pro time plus one second. Beat the clock for gold."
]
const GOLD := [
	"Finish without touching the brakes.",
	"Land two jumps of 0.35 s or more, or land a 360° and meet the airtime goal.",
	"Ring every bell, including the finish.",
	"Beat River’s pro time."
]
const TIP := [
	"Build a line of rollers with a Compact kicker. Leave a clear run into the jump and room to land.",
	"Try a roller at speed or release a loaded hop.",
	"Pick a clear line down the ridge. Aim between the two gold flags at each gate.",
	"Start near the top. Leave room to brake and put the finish on a clear slope."
]
const PRIZE := ["Full clearing, timber access and 8 designs","Gumtree Ridge and all 25 designs",
	"Gravity Run and the final race","Sandbox and the club chairlift"]

enum Task { TRAVEL, BUILD, VARIETY, GUEST, CONTRACT, HOST, FREE }
const CENTRE := 1.45

static func requirements(park, chapter: int) -> Array:
	var c = park.world.career
	var map: int = MAP[chapter]
	var route: Dictionary = c.park.routes.get(map,{})
	var guest_ok: bool = route.get("air"+str(RIDER[chapter]),0.0)>0
	var rider := "River"
	var goals := [
		[Task.BUILD,"Finish builds inside the gold outline",route.get("builds",[]).size(),FEATURES[chapter]],
		[Task.VARIETY,"Use different designs in the area",route.get("styles",0),STYLES[chapter]],
		[Task.GUEST,rider+" gets air, lands and finishes",int(guest_ok),1]]
	if STAMPS[chapter]>0:
		goals.append([Task.CONTRACT,"Earn contracts on this map",park.count(map),STAMPS[chapter]])
	return goals

static func task(park, chapter: int) -> Array:
	if chapter>=NAME.size(): return [Task.FREE,"Sandbox   •   Earn all contracts",park.data.stamps.size(),36]
	if park.world.map_id!=MAP[chapter]: return [Task.TRAVEL,"Travel to "+VENUE[chapter],0,1]
	for goal in requirements(park,chapter):
		if goal[2]<goal[3]: return goal
	return [Task.HOST,"Host "+NAME[chapter],0,1]

static func hud(park) -> Array:
	var chapter: int = park.world.career.stage
	var goal := task(park,chapter)
	var title: String = NAME[chapter].to_upper() if chapter<4 else "PARK LEGEND" if goal[2]==36 else "SANDBOX"
	var detail: String = goal[1]
	if goal[0] in [Task.BUILD,Task.VARIETY]:
		var controls = park.world.controls
		var key_hint: String = controls.label("Design")+" Get off" if park.world.bike.visible else controls.label("Drone")+" Build"
		detail = key_hint+"   •   "+("In gold area" if goal[0]==Task.BUILD else "Designs")
	elif goal[0]==Task.GUEST:
		var rider: int = RIDER[chapter]
		var report: String = park.route.get("review"+str(rider),"")
		if "Bad trail" in report: detail = "Bad trail — rebuild"
	var key: String = park.world.controls.label("Park")
	return [title,detail+"    •    "+key+"   Bike park",goal[2],goal[3]]

static func bell_target(gates: int) -> int:
	return ceili(gates*0.5)

static func deadline(route: Dictionary) -> float:
	return route.get("pro",0.0)*1.25+1

static func challenge(park) -> String:
	match park.headliner:
		0: return "Finish on the ground"
		1: return "Air   %.2f / 0.35 s" % park.biggest
		2: return "Bells   %d / %d" % [park.bells,bell_target(park.gates.size())]
		3: return "Target   %.2f s" % deadline(park.route)
	return ""

# 0 is a missed objective, 1 is a win and 2 is a gold performance.
static func medal(park) -> int:
	match park.headliner:
		0: return 2 if not park.braked else 1
		1: return int(park.biggest>=0.35)*(2 if park.jumps>=2 or park.spun else 1)
		2: return 2 if park.bells==park.gates.size() else int(park.bells>=bell_target(park.gates.size()))
		3: return 2 if park.elapsed<park.route.pro else int(park.elapsed<=deadline(park.route))
	return 0

static func bell_sound() -> AudioStreamWAV:
	var clip := AudioStreamWAV.new()
	clip.mix_rate = 22050
	clip.format = AudioStreamWAV.FORMAT_16_BITS
	var bytes := PackedByteArray()
	bytes.resize(clip.mix_rate)
	for i in clip.mix_rate/2:
		var t := float(i)/clip.mix_rate
		var tone := sin(TAU*724*t)+0.42*sin(TAU*1102*t)+0.28*sin(TAU*1861*t)
		bytes.encode_s16(i*2,int(16384*tone*exp(-10*t)*smoothstep(0,0.002,t)))
	clip.data = bytes
	return clip
