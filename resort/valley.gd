extends RefCounted

const NAMES := ["Alpine Clearing","Gumtree Ridge","Gravity Run","Switchback   •   Test track","Summit Send   •   Big air",
	"Redwood Valley","Dust Devil Canyon","Misty Highlands","Pinecrest Resort","Rainforest Ridge","Frostpeak","The Badlands","Skyline City","The Final Summit"]
const BIOMES := [
	# Grade, tree count, cross slope, ground colours, sky, horizon
	[0.13,150,1.7,"384633","83964c","326b90","ffd4a6"],
	[0.19,35,2.2,"a15230","efbc70","336fb0","ffc17a"],
	[0.16,195,1.5,"4b5545","899974","698998","cfdbce"],
	[0.23,126,1.0,"426131","abc661","428acf","ffe9cb"],
	[0.12,258,1.2,"0d3027","46832d","2189a8","f7eabd"],
	[0.26,120,1.1,"839fb5","f9fcfc","405b9e","f7c6ce"],
	[0.34,18,2.7,"744331","df8451","406d9c","ffc058"],
	[0.065,25,0.3,"485560","8f9789","635286","ffb16c"],
	[0.42,170,1.7,"4c5869","b6c0ba","274783","ffd8bf"]]
const DETAILS := ["Towering trees and rolling gullies","Open sandstone freeride","Foggy ridges and wet grass",
	"High speed resort runs","Misty canopy and wet, dark soil","Icy alpine slopes","Steep desert gullies","Urban pump tracks","The championship descent"]
const GRADES := ["Green","Blue","Black","Double black","Pro"]
const COLOURS := [Color("74df95"),Color("75cdff"),Color("cad1de"),Color("c0a2ff"),Color("ff956e")]
const WEATHER := ["Clear","Cloud","Rain","Storm","Snow"]
const SHOPS := [
	["Parking",220,"More arrivals"],["Toilets",280,"Better reviews"],["Trail café",450,"$6 extra per guest"],
	["Bike hire",650,"$10 extra per guest"],["School",800,"Coaching reduces crashes"],["Workshop",950,"Free bike repairs"],
	["Drainage",1100,"Cuts rain damage"],["Chairlift",2200,"Ride the lift and attract more guests"],["Festival",3200,"Fans and double trick prizes"]]
const STAFF := [["Digger",120,8,"Packs outlines with crew dirt"],["Mechanic",200,10,"Services your bike"],["Trail ranger",240,12,"Repairs trail wear"],["Coach",300,13,"More confident guests"],["Manager",400,16,"Promotes ticket sales"]]
const MACHINES := [["Wheelbarrow",180,6,"Collect and unload six scoops"],["Compactor",390,1,"Packs dirt and repairs wear"],["Chainsaw",550,1,"One cut, eight logs"],
	["Mini excavator",850,12,"Excavate 12 scoops"],["Skid steer",1250,18,"Fast loading, 18 scoops"],["Bulldozer",1800,28,"Wide blade, 28 scoops"],
	["Excavator",2600,45,"Heavy bucket, 45 scoops"],["Tip truck",3400,70,"Arrives full, carries 70 scoops"],["Heli delivery",4600,100,"Drops soil on the current outline"]]
const PARTS := ["Frame","Fork","Shock","Wheels","Tyres","Brakes","Drivetrain","Pedals","Bars","Grips","Saddle"]
const EFFECT := ["Easier acceleration","Front travel","Rear travel on full suspension","Lower rolling drag","Corner grip","Stopping power","Pedalling power","Hop impulse","Steering response","Skid control","Pedalling efficiency"]
const CHAPTERS := ["Local diggers","Opening weekend","Heavy equipment","Across the valley","After the storm","The factory team","Freeride festival","World championships"]
const LETTERS := [
	"River   /   Give us a place to ride. I’ll tell my friends when you open the gates.",
	"Kai   /   There’s a queue at the trailhead. Put up a sign and give them a reason to stay.",
	"Sal   /   I’ve got an old wheelbarrow and a crew looking for work. Let’s cut a second line.",
	"Zoe   /   North Peak just opened across the valley. Win riders back with a faster line and a film.",
	"Sal   /   Last night’s storm tore up the trails. Repair the surface before the next race.",
	"Kai   /   Your clip made the team shortlist! Give the sponsors a reason to sign.",
	"River   /   The first festival is ours. I’m on the mic. You’re on the big line.",
	"Zoe   /   One more tour. Build at every stop, then bring the title home at the Summit."]
# Five objectives per chapter. Already achieved milestones count retroactively.
const QUESTS := [
	["Finish builds","built",15],["Win Opening Day","stage",1],["Open a trail in Trails","opened",1],["Sell passes","tickets",3],["Receive visitor reviews","reviews",3],
	["Name a trail","named",1],["Build facilities","shops",2],["Finish timed laps","laps",2],["Sell passes","tickets",15],["Win After School Jam","stage",2],
	["Buy or rent a machine","machines",1],["Hire crew","staff",1],["Build with timber","wood",1],["Open two different trails","opened",2],["Build in two parks","parks",2],
	["Post a riding clip","posts",1],["Reach followers","fans",50],["Beat North Peak’s 3.8 stars on one trail","rated",1],["Sell passes","tickets",35],["Win Bell Run","stage",3],
	["Repair a trail after the storm","storm",1],["Install drainage at a park","drains",1],["Run a promotion","ads",1],["Host visitors at three parks","venues",3],["Build a chairlift","lift",1],
	["Upgrade bike components","parts",3],["Sign a sponsor","sponsors",1],["Land a freestyle trick","tricks",1],["Reach followers","fans",200],["Win Last Chair","stage",4],
	["Build a festival village","festival",1],["Score points in one jump","high",300],["Post five clips","posts",5],["Build in six regions","parks",6],["Sell passes","tickets",100],
	["Open ten trails","opened",10],["Hire five crew","staff",5],["Build in all twelve regions","parks",12],["Finish a timed Summit lap","summit",1],["Host the World Championships","worlds",1]]
static func defaults() -> Dictionary:
	return {"day":1,"time":0.0,"weather":0,"dynamic":true,"wear":true,"trails":{},"slots":{},"alternates":{},
		"sites":{},"crew":[],"equipment":[],"rental":-1,"parts":{},"psi":26,"spring":100,"rebound":100,"damage":0,
		"quest":0,"stats":{},"history":[],"mail":[],"reviews":[],"sponsor":0,"clips":[],"ad":0,"film":false,"payout":0,
		"camera":{},"storm_map":-1,"library":[],"sizes":{},"visits":{},"explored":{},"regions":0,"today":[0,0,0],"rating":0.0}
static func region_open(c, map: int) -> bool:
	return map>=5 and map<NAMES.size() and c.stage>=4 and map<=5+c.club.regions
static func area_index(map: int,stage: int) -> int:
	return (0 if stage==0 else 1) if map==0 else mini(map+1,3)
