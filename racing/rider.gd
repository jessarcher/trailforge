extends RefCounted

const Shape = preload("shape.gd")
const SHOULDER := Vector3(0,0.99,-0.228)
const NECK := Vector3(0,1.06,-0.296)

# Temporary builder. Everything is attached either to the rider, to a
# moving joint or to a limb whose endpoints are solved in BikeModel.pose.
var b
var width: float
var suit: Material
var sleeve: Material

func material(map: Texture2D, person := -1) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = preload("kit.gdshader")
	m.set_shader_parameter("graphics",map)
	m.set_shader_parameter("dye",b.jersey.albedo_color)
	m.set_shader_parameter("accent",b.trim.albedo_color)
	if person>=0:
		m.set_shader_parameter("pattern_scale",0.5)
		m.set_shader_parameter("pattern_offset",person*0.5)
	b.prints.append(m)
	return m

func build(bike, on_foot := false):
	b = bike
	width = 0.905 if b.rider_id else 1.0
	b.hair.albedo_color = Color("573222" if b.rider_id else "352220")
	b.webbing.albedo_color = Color("10141b")
	b.piping.albedo_color = Color("edefe4")
	b.fabric.albedo_color = Color("29303a")
	b.jersey.roughness = 0.91
	b.lens.shader = preload("lens.gdshader")
	suit = material(preload("jersey.svg"),b.rider_id)
	sleeve = material(preload("sleeve.svg"))
	var hip := Vector3(0,0.69,0.22)
	var back := (SHOULDER-hip).normalized()
	var torso := Shape.loft(b.rider,[
		[-0.058,0.11,0.095],[-0.025,0.152,0.111],[0.005,0.166,0.123],
		[0.023,0.168,0.12],[0.037,0.159,0.116],[0.054,0.166,0.126],
		[0.076,0.154,0.122],[0.101,0.153,0.116],[0.119,0.157,0.117],
		[0.15,0.148,0.11,0.008],[0.193,0.143,0.111,0.013],
		[0.23,0.148,0.117,0.014],[0.29,0.166,0.122,0.013],
		[0.353,0.178,0.131,0.013],[0.401,0.191,0.135,0.009],
		[0.455,0.204,0.13,0.003],[0.497,0.214,0.121],
		[0.54,0.219,0.108],[0.568,0.197,0.097],[0.602,0.112,0.085],
		[0.618,0.077,0.07],[0.625,0.056,0.052]],suit,48,0.0034,0.87)
	torso.transform = Transform3D(Basis(Vector3.RIGHT*width,back,Vector3.RIGHT.cross(back)),hip)
	if not on_foot: b.tube(b.rider,SHOULDER,NECK+Vector3(0,0.062,-0.044),0.073,b.webbing)
	b.tube(b.rider,SHOULDER+back*0.055,SHOULDER+back*0.079,0.084,b.jersey)
	var seat := Shape.loft(b.rider,[
		[-0.119,0.049,0.032],[-0.094,0.14,0.084,0.008],[-0.055,0.176,0.117,0.011],
		[0.005,0.179,0.137],[0.048,0.17,0.124],[0.088,0.147,0.097],[0.112,0.102,0.063]],b.webbing,28,0.002,0.84)
	seat.position = hip
	seat.rotation.x = -0.51
	if on_foot: make_face()
	else: make_helmet()
	for s in [-1,1]:
		make_sleeve(s)
		make_trousers(s)

func make_sleeve(s: int):
	var upper := Shape.loft(b.rider,[
		[-0.71,0.01,0.012],[-0.67,0.044,0.048],[-0.59,0.073,0.074],
		[-0.50,0.085,0.086],[-0.39,0.081,0.082],[-0.28,0.073,0.074],
		[-0.23,0.075,0.077],[-0.18,0.07,0.069],[-0.06,0.07,0.071],
		[0.09,0.069,0.072],[0.19,0.062,0.066],[0.23,0.065,0.068],
		[0.28,0.059,0.059],[0.33,0.064,0.064],[0.39,0.056,0.061],
		[0.475,0.055,0.055],[0.56,0.047,0.047],[0.67,0.012,0.012]],sleeve,24,0.0023)
	var lower := Shape.loft(b.rider,[
		[-0.63,0.022,0.023],[-0.55,0.052,0.05],[-0.45,0.059,0.06],
		[-0.31,0.06,0.059],[-0.24,0.063,0.061],[-0.16,0.058,0.057],
		[-0.08,0.057,0.057],[0.06,0.051,0.05],[0.19,0.043,0.045],
		[0.26,0.044,0.046],[0.29,0.04,0.042],[0.34,0.043,0.044],
		[0.39,0.037,0.038],[0.469,0.036,0.036],[0.5,0.02,0.02]],sleeve,24,0.0016)
	var cuff := b.tube(b.rider,Vector3.ZERO,Vector3.UP,0.039,b.webbing) as MeshInstance3D
	var elbow := Node3D.new()
	b.rider.add_child(elbow)
	b.joints.append(elbow)
	b.oval(elbow,Vector3.ZERO,Vector3(0.11,0.106,0.114)*width,b.webbing)
	var hand := Node3D.new()
	b.rider.add_child(hand)
	b.arms.append_array([upper,lower,cuff,hand])
	b.oval(hand,Vector3(0,0.016,0.012),Vector3(0.098,0.065,0.112),b.webbing)
	b.oval(hand,Vector3(0,0.036,0.009),Vector3(0.086,0.035,0.072),b.jersey)
	for i in 4:
		var x := (i-1.5)*0.021*s
		var tip := Vector3(x,-0.016,-0.029 if i!=0 else -0.045)
		b.tube(hand,Vector3(x,0.025,-0.018),tip,0.011,b.rubber)
		b.tube(hand,tip,Vector3(x,-0.026,0.005),0.01,b.webbing)
		b.oval(hand,Vector3(x,0.036,-0.015),Vector3(0.019,0.014,0.026),b.fabric)
	b.oval(hand,Vector3(-0.039*s,-0.014,0.009),Vector3(0.038,0.044,0.074),b.webbing)
	for i in 2:
		b.box(hand,Vector3(0,0.054,0.004+i*0.013),Vector3(0.033,0.003,0.006),b.piping).rotation.y = 0.29*s

func make_trousers(s: int):
	var thigh := Shape.loft(b.rider,[
		[-0.69,0.024,0.043],[-0.61,0.078,0.094],[-0.5,0.095,0.108],
		[-0.37,0.098,0.11],[-0.21,0.093,0.106],[-0.1,0.091,0.1],
		[-0.01,0.083,0.094],[0.06,0.081,0.093],[0.11,0.085,0.094],
		[0.15,0.08,0.092],[0.25,0.069,0.085],[0.29,0.072,0.084],
		[0.33,0.069,0.08],[0.38,0.073,0.083],[0.46,0.069,0.072],
		[0.55,0.057,0.064],[0.63,0.025,0.025]],b.webbing,24,0.0025)
	var shin := Shape.loft(b.rider,[
		[-0.62,0.031,0.032],[-0.54,0.062,0.071],[-0.43,0.071,0.073],
		[-0.35,0.065,0.069],[-0.26,0.064,0.067],[-0.18,0.067,0.07],
		[-0.07,0.065,0.068],[0.04,0.059,0.064],[0.15,0.051,0.056],
		[0.19,0.054,0.055],[0.23,0.047,0.051],[0.31,0.043,0.048],
		[0.37,0.046,0.049],[0.41,0.039,0.045],[0.49,0.04,0.043]],b.fabric,24,0.002)
	var crank := b.tube(b.rider,Vector3.ZERO,Vector3.UP,0.014,b.rubber) as MeshInstance3D
	b.legs.append_array([thigh,shin,crank])
	# Tapered racing stripes and stretch panel above the knee.
	for i in 3:
		var t := -0.15+i*0.078
		var r := 0.091-i*0.004
		b.tube(thigh,Vector3(0,t,0),Vector3(0,t+0.045,0),r+0.005,b.jersey if i!=1 else b.piping)
	b.tube(shin,Vector3(0,0.239,0),Vector3(0,0.26,0),0.052,b.jersey)
	b.tube(shin,Vector3(0,0.274,0),Vector3(0,0.29,0),0.05,b.piping)
	b.tube(shin,Vector3(0,0.34,0),Vector3(0,0.465,0),0.046,b.webbing)
	var pad := Node3D.new()
	b.rider.add_child(pad)
	b.pads.append(pad)
	var cup := Shape.loft(pad,[
		[-0.12,0.042,0.042],[-0.079,0.065,0.069,-0.005],[-0.022,0.074,0.084,-0.007],
		[0.032,0.075,0.081,-0.006],[0.071,0.063,0.064],[0.098,0.035,0.034]],b.webbing,20,0,0.8)
	cup.rotation.x = 0.15
	for i in 4:
		b.oval(pad,Vector3(0,i*0.013-0.036,-0.092),Vector3(0.071-i*0.006,0.007,0.009),b.fabric)
	var shoe := Node3D.new()
	b.rider.add_child(shoe)
	b.boots.append(shoe)
	# Heel cup, midsole, toe guard and lacing. The ball of the foot sits
	# over the pedal spindle, with the ankle some distance behind it.
	for i in 2:
		var sole := Shape.loft(shoe,[
			[-0.119,0.021,0.009],[-0.103,0.048,0.02],[-0.073,0.057,0.021],
			[-0.008,0.058,0.024],[0.033,0.052,0.021],[0.102,0.047,0.022],
			[0.14,0.039,0.018],[0.151,0.023,0.012]],b.rubber if i==0 else b.piping,16,0,0.57)
		sole.rotation.x = PI/2
		sole.scale.z = 0.42
		sole.position.y = -0.05+i*0.013
	var upper := Shape.loft(shoe,[
		[-0.118,0.012,0.008,0.018],[-0.105,0.045,0.023,0.011],
		[-0.066,0.056,0.03,0.006],[-0.015,0.058,0.034,0.001],[0.044,0.052,0.053,-0.017],
		[0.098,0.046,0.061,-0.023],[0.138,0.042,0.049,-0.017],[0.15,0.031,0.027]],b.webbing,20,0,0.63)
	upper.rotation.x = PI/2
	for i in 5:
		var p := Vector3(0,0.026+i*0.007,-0.045+i*0.017)
		b.tube(shoe,p+Vector3(-0.035,0,-0.006),p+Vector3(0.035,0,0.006),0.0032,b.fabric)
	for i in 3:
		var side := Vector3(s*0.053,-0.019,i*0.018)
		b.tube(shoe,side,side+Vector3(-s*0.005,0.039,0.031),0.005,b.jersey)

func make_helmet():
	b.head = Node3D.new()
	b.rider.add_child(b.head)
	var shell := Node3D.new()
	b.head.add_child(shell)
	shell.position = Vector3(0,1.16,-0.378)
	shell.rotation.x = -0.08
	Shape.loft(shell,[
		[-0.143,0.062,0.079,0.013],[-0.11,0.102,0.108,0.014],
		[-0.064,0.119,0.13,0.013],[0.006,0.126,0.141,0.008],
		[0.078,0.113,0.111],[0.124,0.067,0.08]],b.webbing,32)
	Shape.loft(shell,[
		[-0.09,0.074,0.076,0.055],[-0.056,0.111,0.105,0.043],
		[-0.011,0.126,0.134,0.025],[0.044,0.131,0.151,0.01],
		[0.071,0.125,0.15,0.009],[0.103,0.105,0.128,0.009],
		[0.125,0.083,0.101,0.012],[0.14,0.051,0.062,0.018],
		[0.146,0.012,0.015,0.018],[0.147,0.001,0.001,0.018]],b.helmet,36,0,0.9)
	# Wraparound goggles and a recessed mirrored lens.
	Shape.goggles(shell,b.webbing,true)
	Shape.goggles(shell,b.lens,false)
	b.oval(shell,Vector3(0,-0.071,-0.126),Vector3(0.16,0.081,0.078),b.webbing)
	# Chin intake and floating peak, with a dark underside.
	Shape.loft(shell,[
		[-0.149,0.033,0.046,-0.143],[-0.137,0.078,0.073,-0.128],
		[-0.1,0.101,0.079,-0.128],[-0.082,0.085,0.058,-0.146],
		[-0.07,0.026,0.042,-0.154]],b.helmet,24,0,0.76)
	for i in 2:
		var peak := Shape.loft(shell,[
			[-0.132,0.066,0.003],[-0.116,0.12,0.006],[0.012,0.146,0.011],
			[0.073,0.139,0.013],[0.093,0.107,0.005]],b.webbing if i==0 else b.helmet,24,0,0.61)
		peak.rotation.x = 1.67
		peak.position = Vector3(0,0.074+0.008*i,-0.133)
	for s in [-1,1]:
		Shape.panel(shell,s,[[0.105,0.063,0.104],[0.036,0.087,0.134],[-0.107,0.057,0.132],[-0.054,-0.044,0.128],[-0.184,-0.079,0.101],[-0.165,-0.138,0.079],[-0.017,-0.111,0.116],[0.101,-0.058,0.105]],b.helmet)
		Shape.panel(shell,s,[[0.111,0.034,0.105],[-0.089,0.039,0.139],[-0.121,-0.012,0.129],[0.112,-0.015,0.108]],b.webbing)
		Shape.panel(shell,s,[[0.072,0.073,0.132],[-0.015,0.075,0.135],[-0.09,0.041,0.14],[0.033,0.051,0.138]],b.jersey)
		Shape.panel(shell,s,[[-0.018,-0.038,0.136],[-0.067,-0.086,0.129],[-0.155,-0.105,0.108],[-0.042,-0.105,0.126],[0.041,-0.057,0.129]],b.webbing)
		Shape.panel(shell,s,[[0.023,0.047,0.144],[-0.076,0.09,0.139],[-0.224,0.092,0.122],[-0.104,0.06,0.14]],b.helmet)
		b.tube(shell,Vector3(s*0.137,0.055,-0.033),Vector3(s*0.145,0.055,-0.033),0.013,b.alloy)
		b.tube(shell,Vector3(s*0.145,0.055,-0.033),Vector3(s*0.146,0.055,-0.033),0.007,b.rubber)
		for k in 3:
			var slot := Vector3(s*(0.018+k*0.024),-0.105,-0.207+k*0.004)
			b.box(shell,slot,Vector3(0.015,0.036,0.009),b.webbing).rotation.z = -0.27*s
			var inlet := b.box(shell,Vector3(s*(0.029+k*0.03),0.047,0.157-k*0.013),Vector3(0.016,0.043,0.014),b.webbing) as Node3D
			inlet.rotation = Vector3(-0.36,0.31*s,-0.32*s)
			b.box(shell,Vector3(s*(0.134+k*0.002),0.011,-0.03-k*0.018),Vector3(0.01,0.022,0.009),b.piping).rotation.x = 0.56
		for k in 2:
			var vent := Vector3(s*(0.046+k*0.041),0.137-k*0.026,-0.018)
			b.oval(shell,vent,Vector3(0.021,0.02,0.119),b.rubber)
			b.tube(shell,vent+Vector3(s*0.01,0.0,-0.042),vent+Vector3(s*0.014,-0.004,0.081),0.005,b.jersey)
		b.tube(shell,Vector3(0,-0.016,0.152),Vector3(s*0.12,0.002,0.102),0.023,b.webbing)
		b.tube(shell,Vector3(0,-0.012,0.172),Vector3(s*0.117,0,0.12),0.006,b.jersey)
	if b.river:
		# Close-cropped hair below the rear edge of the full-face shell.
		b.hair.albedo_color = Color("50382a")
		Shape.loft(shell,[[-0.141,0.053,0.035,0.062],[-0.127,0.072,0.044,0.077],
			[-0.093,0.092,0.054,0.090],[-0.061,0.094,0.043,0.100]],b.hair,32)
	Shape.batch(shell)
	make_hair_tail(shell)

func make_hair_tail(shell: Node3D):
	if b.rider_id:
		b.braid = Node3D.new()
		shell.add_child(b.braid)
		b.braid.position = Vector3(0,-0.043,0.113)
		for i in 5:
			var strand := Shape.loft(b.braid,[
				[0,0.023,0.02],[0.041,0.018,0.016,0.007],[0.075,0.025,0.021,-0.015],
				[0.124,0.022,0.019,-0.005],[0.17,0.019,0.016,0.011],
				[0.258+0.008*i,0.003,0.003,0.048]],b.hair,10,0.001)
			strand.rotation.x = 1.92
			strand.rotation.y = 0.27+0.077*i
			strand.position.x = 0.009*(2-i)
		b.tube(b.braid,Vector3(0,-0.004,0.02),Vector3(0,-0.011,0.039),0.037,b.jersey)

# In the walking pose the neck and face move independently of the bent torso.
func make_face():
	b.head = Node3D.new()
	b.add_child(b.head)
	var skin := StandardMaterial3D.new()
	skin.albedo_color = Color("bc805a")
	skin.roughness = 0.78
	var lip := StandardMaterial3D.new()
	lip.albedo_color = Color("884938")
	var face: Node3D = b.head
	Shape.loft(face,[
		[-0.114,0.008,0.01,-0.061],[-0.106,0.036,0.046,-0.043],
		[-0.083,0.061,0.073,-0.016],[-0.051,0.074,0.085,-0.005],
		[-0.019,0.08,0.096],[0.003,0.079,0.094,0.002],[0.023,0.08,0.099,0.002],
		[0.066,0.078,0.086,0.002],[0.097,0.056,0.068],[0.115,0.007,0.012]],skin,36,0,0.86)
	Shape.loft(face,[[-0.044,0.007,0.009,-0.09],[-0.035,0.014,0.015,-0.096],
		[-0.026,0.011,0.014,-0.098],[0.016,0.008,0.009,-0.091]],skin)
	b.oval(face,Vector3(0,-0.062,-0.091),Vector3(0.049,0.006,0.006),lip)
	for s in [-1,1]:
		b.oval(face,Vector3(0.079*s,-0.02,0.005),Vector3(0.026,0.059,0.033),skin)
		b.oval(face,Vector3(0.088*s,-0.019,0.004),Vector3(0.009,0.031,0.016),lip)
		var eye := Vector3(0.032*s,-0.001,-0.086)
		b.oval(face,eye,Vector3(0.031,0.012,0.011),b.piping)
		b.oval(face,eye+Vector3.FORWARD*0.004,Vector3(0.012,0.012,0.007),b.hair)
		b.tube(face,Vector3(s*0.016,0.013,-0.095),Vector3(s*0.044,0.019,-0.086),0.004,b.hair)
		b.tube(face,Vector3(s*0.044,0.019,-0.086),Vector3(s*0.056,0.014,-0.078),0.003,b.hair)
		b.oval(face,Vector3(0.075*s,0.02,-0.026),Vector3(0.019,0.084,0.051),b.hair)
	b.oval(face,Vector3(0,0.014,0.055),Vector3(0.171,0.203,0.133),b.hair)
	Shape.loft(face,[[0.046,0.083,0.099,0.003],[0.067,0.086,0.103,0.004],
		[0.102,0.067,0.084,0.012],[0.122,0.043,0.061,0.015],[0.132,0.001,0.001,0.015]],b.hair,32,0.002)
	if not b.rider_id:
		for i in 7:
			var pt := Vector3((i-3)*0.016,0.069,-0.061)
			b.tube(face,pt,pt+Vector3(0.016,0.041-absf(i-3)*0.005,0.028),0.026,b.hair)
	Shape.batch(face)
	make_hair_tail(face)
	if b.braid:
		b.braid.position = Vector3(0,0.012,0.099)
		b.braid.rotation.x = 0.82
