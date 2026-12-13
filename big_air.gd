extends "res://ride_course.gd"

const MAP := 4
const START := Vector3(88,0,88)
const DIR := Vector3(-1,0,-1)*0.70710678118
const RIGHT := Vector3(1,0,-1)*0.70710678118
const FINISH := 196.0
const FLAT := 114.0
const RAMP := 126.0
const TAKEOFF_LENGTH := 36.0
const LIP := RAMP+TAKEOFF_LENGTH*0.76
const CATCH := 175.0
const LANDING_LENGTH := 56.0
const RUNOUT := 222.0

func _init():
	start_yaw = PI/4
	finish_distance = FINISH
	sections = [
		[0,"Summit Send","Point straight downhill and coast"],
		[70,"The chute","Stay centred  •  No hop needed"],
		[FLAT,"Run-in","Let the lip do the work"],
		[LIP,"Big air","A / D to spin  •  Aim for the white flags"],
		[CATCH,"Runout","Brake after the finish gate"]]

func line(s: float) -> Vector3:
	return START+DIR*s

func locate(pos: Vector3) -> Vector2:
	return Vector2((pos-START).dot(DIR),pos.dot(RIGHT))

# Integrate a continuously easing grade into the level approach.
static func ground(s: float) -> float:
	s = clampf(s,-12,260)
	var d := maxf(0,FLAT-s)
	var ease := 40.0
	var t := minf(d/ease,1)
	var rise := 0.94*(maxf(0,d-ease)+ease*t*t*t*(1.0-0.5*t))
	# Let the wheels settle on a gentle roll-in before tipping into the chute.
	var entry := clampf((16-s)/16,0,1)
	rise -= 0.72*(16*entry*entry*entry*(1-0.5*entry)+maxf(0,-s))
	var out := maxf(0,s-RUNOUT)
	return rise+0.025*out*out-28

# Progressive resistance in the approach keeps fast runs on the catch.
# Ease in through the transition and taper the target speed up the lip.
func run_in_drag(p: Vector3, speed: float) -> float:
	var s := locate(p).x
	if s<90 or s>=RAMP+28 or absf(p.dot(RIGHT))>7: return 0
	var climb := clampf((s-RAMP)/28,0,1)
	var target := 24-12*climb*climb
	return 3*maxf(0,speed-target)*smoothstep(90,112,s)

func shape(world):
	# Rotate the run across the diagonal to use the full length of the valley.
	var span: int = 2*world.N-1
	var profile := PackedFloat32Array()
	var shoulders := PackedFloat32Array()
	for i in span:
		var x: float = (i-2*world.HALF)*world.STEP
		profile.append(ground((176-x)*0.70710678118))
		var u := x*0.70710678118
		shoulders.append(smoothstep(6,43,absf(u))*(8+2*sin(u*0.31)))
	world.heights.resize(world.N*world.N)
	for row in world.N:
		for col in world.N:
			world.heights[row*world.N+col] = profile[row+col]+shoulders[row-col+2*world.HALF]

func build(world):
	for row in world.N:
		for col in range(maxi(0,row-31),mini(world.N,row+32)):
			world.packed[row*world.N+col] = 1
	# A steep nine-metre takeoff faces a raised landing. Use the same
	# kicker and landing profiles as the construction tools.
	var takeoff := Plan.new(world,line(RAMP+TAKEOFF_LENGTH*0.5),start_yaw,1,8,false,
		Vector3(1,9.0/(8*0.65),TAKEOFF_LENGTH/(9*sqrt(8.0))),0,1.5)
	var landing := Plan.new(world,line(CATCH+LANDING_LENGTH*0.27),start_yaw,5,8,false,
		Vector3(1,12.0/(8*0.92),LANDING_LENGTH/(14*sqrt(8.0))))
	takeoff.finish(world)
	landing.finish(world)
	snapshot(world)

const TEAL := Color("13c7b8")

func gate(world,s: float,title: String):
	var bar := line(s)
	bar.y = world.elevation(bar)+5.2
	for side in [-1,1]:
		var top: Vector3 = bar+RIGHT*side*4
		var base := top
		base.y = world.elevation(top)-0.3
		beam(base,top,0.24,INK)
		beam(base,base+Vector3.UP*1.75,0.35,TEAL)
		beam(top-Vector3.UP*1.45,top-Vector3.UP*0.6,0.28,GOLD)
	beam(bar-RIGHT*4.2,bar+RIGHT*4.2,1.12,INK,0.28)
	beam(bar-RIGHT*4.2+Vector3.UP*0.56,bar+RIGHT*4.2+Vector3.UP*0.56,0.15,TEAL)
	caption(bar-DIR*0.16,-DIR,title)

func decorate(world):
	gate(world,7,"S U M M I T    S E N D")
	gate(world,FINISH,"F I N I S H")
	for side in [-1,1]:
		# Edge rails lead down to the lip. Flags mark the takeoff and catch.
		var prev := Vector3.ZERO
		for station_m in range(4,154,3):
			var post: Vector3 = line(station_m)+RIGHT*side*(3.25+0.4*smoothstep(RAMP,LIP,station_m))
			post.y = world.elevation(post)+0.80
			beam(post-Vector3.UP*1.35,post+Vector3.UP*0.1,0.10,INK)
			if station_m>4:
				beam(prev,post,0.10,GOLD if station_m>=RAMP else TEAL)
				beam(prev-Vector3.UP*0.28,post-Vector3.UP*0.28,0.07,INK)
			prev = post
		for s in [LIP,CATCH]:
			var foot: Vector3 = line(s)+RIGHT*side*4.15
			foot.y = world.elevation(foot)
			var tip := foot+Vector3.UP*3.0
			beam(foot-Vector3.UP*0.45,tip,0.10,INK)
			var stripe := GOLD if s==LIP else WHITE
			beam(tip,tip-Vector3.UP*1.7,0.64,stripe,0.12)
			beam(tip-Vector3.UP*1.15,tip-Vector3.UP*1.26,0.67,INK,0.16)
		# A distance scale beside the landing is visible from the air.
		for distance in range(20,51,5):
			var marker: Vector3 = line(LIP+distance)+RIGHT*side*3.85
			marker.y = world.elevation(marker)+1.0
			beam(marker-Vector3.UP*1.4,marker,0.11,WHITE)
			if distance%10==0:
				beam(marker-RIGHT*0.92,marker+RIGHT*0.92,0.9,INK,0.16)
				caption(marker-DIR*0.09,-DIR,"%d m" % distance)
	finish_signs()
