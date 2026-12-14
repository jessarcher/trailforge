extends Node3D

const SignText = preload("res://sign_text.gd")
var trail_signs: Array[Node3D] = []
var club
var seats := []
var phase := 0.0
var woods := {}
var lift_a := Vector3.ZERO
var lift_b := Vector3.ZERO
var lift_cam: Camera3D
var travelling := -1.0

func ground(x: float,z: float) -> Vector3:
	var p := Vector3(x,0,z)
	p.y = club.world.elevation(p)
	return p

func box(at: Vector3, dimensions: Vector3, colour: String, parent: Node3D = self) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	if not woods.has(colour):
		var shape := BoxMesh.new()
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(colour)
		shape.material = mat
		woods[colour] = shape
	part.mesh = woods[colour]
	part.scale = dimensions
	part.position = at
	parent.add_child(part)
	return part

func label(at: Vector3, text: String, tint: Color, size := 0.009):
	var tag := Label3D.new()
	tag.position = at
	tag.text = text
	tag.modulate = tint
	tag.pixel_size = size
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tag.outline_size = 8
	tag.visibility_range_end = 39
	add_child(tag)

func lodge(at: Vector3,i: int):
	var paint: String = ["d58744","537f73","a94f39","28746e","56648f","385365","657578","3a6464","ce6242"][i]
	box(at,Vector3(5,1,3.7),"554338")
	box(at+Vector3.UP*1.5,Vector3(4.6,2.8,3.2),paint)
	for z in [-1,1]:
		box(at+Vector3(0,3.1,z*0.97),Vector3(5.5,0.22,2.23),"263b3e").rotation.x = z*0.39
		for x in [-2,2]: box(at+Vector3(x,1.4,z*1.62),Vector3(0.19,3,0.2),"563c30")
		box(at+Vector3(0,1.55,z*1.608),Vector3(3.6,1.08,0.05),"b3e6df")
		for x in [-1,0,1]: box(at+Vector3(x,1.55,z*1.65),Vector3(0.09,1.1,0.07),"fcdfa8")
		box(at+Vector3(0,1,z*1.77),Vector3(4.1,0.13,0.38),"d69e64")
	label(at+Vector3.UP*4.05,club.V.SHOPS[i][0].to_upper(),Color("ffdea2"))

func ground_signs():
	for signpost in trail_signs:
		signpost.position.y = club.world.elevation(signpost.position)

func rebuild():
	if travelling>=0: return
	for child in get_children(): child.queue_free()
	seats.clear()
	trail_signs.clear()
	var map: int = club.map
	var limit: float = club.world.EXTENT
	if map==12:
		for i in 28:
			var h := 6+(i*17)%39
			var at := ground(-91+(i%14)*14,-90 if i<14 else 91)
			box(at+Vector3.UP*h*0.5,Vector3(10,h,9),"485267")
			for j in range(4,h,4): box(at+Vector3.UP*j,Vector3(10.1,1.1,9.1),"eaba89" if i%3==0 else "7896a4")
	for i in 3:
		var key: int = map*3+i
		var route: Dictionary = club.route_for(key)
		if route.is_empty() or (i>0 and club.c.stage==0): continue
		var t: Dictionary = club.line_info(key)
		var a: Vector3 = route.points[0]
		var signpost := Node3D.new()
		signpost.position = ground(a.x+3,a.z-1)
		add_child(signpost)
		trail_signs.append(signpost)
		# End the stake inside the board so the surfaces never coincide.
		box(Vector3.UP*0.70,Vector3(0.13,1.60,0.11),"824d2b",signpost)
		box(Vector3.UP*1.87,Vector3(2.5,0.8,0.13),"163e39",signpost)
		box(Vector3.UP*2.28,Vector3(2.6,0.1,0.21),"e7b162",signpost)
		var details: String = club.V.GRADES[t.grade]+("  •  $%d" % t.price if t.open else "  •  Closed")
		SignText.line_on_board(signpost,Vector3.UP*2.02,0.13,2.26,t.name,Color("fff6df"),0.30)
		SignText.line_on_board(signpost,Vector3.UP*1.69,0.13,2.26,details,club.V.COLOURS[t.grade],0.22)
	var z: float = club.world.park.route.area.end.y
	for i in club.d.sites.get(map,[]):
		var at := ground(-limit+6+(i%4)*6.5, minf(z+6,limit-4)-floori(i/4.0)*6)
		if i==0:
			for n in 3:
				var base := ground(at.x-2+n*2.35,at.z)
				box(base+Vector3.UP*0.56,Vector3(2,0.75,4.2),["ae4933","42667e","d6c89e"][n])
				box(base+Vector3.UP,Vector3(1.85,0.65,2.3),"294059")
				for x in [-1,1]:
					for j in [-1,1]: box(base+Vector3(x,0.32,j*1.3),Vector3(0.25,0.62,0.72),"202328")
		elif i==7: build_lift(z)
		elif i==6:
			for n in 12: box(ground(-12,z-n*4),Vector3(0.55,0.14,3.97),"6f7776")
		else: lodge(at,i)
	if club.site(8):
		var finish: Vector3 = club.world.park.route.points[-1]
		for side in [-1,1]:
			for i in 14:
				var p := ground(finish.x+side*(4+i%2),finish.z+2-i*0.64)
				box(p+Vector3.UP*0.6,Vector3(0.35,1.15,0.25),"2b4048")
				box(p+Vector3.UP*1.22,Vector3(0.46,0.59,0.28),["df7753","72cbac","e7b740","3664ba"][i%4])
				box(p+Vector3.UP*1.67,Vector3.ONE*0.3,"c9976e")

func build_lift(z: float):
	lift_a = ground(20,club.world.park.route.area.position.y)+Vector3.UP*7
	lift_b = ground(20,z)+Vector3.UP*7
	for i in 5:
		var p := lift_a.lerp(lift_b,i/4.0)
		box(p-Vector3.UP*5,Vector3(0.3,10,0.32),"294244")
		box(p,Vector3(4,0.3,0.5),"ffb543")
	for side in [-1,1]:
		var beam := box((lift_a+lift_b)*0.5+Vector3.RIGHT*side*1.7,Vector3(0.06,0.06,lift_a.distance_to(lift_b)),"202e31")
		beam.rotation.x = -atan2(lift_b.y-lift_a.y,lift_b.z-lift_a.z)
		for i in 6:
			var chair := Node3D.new()
			add_child(chair)
			box(Vector3.DOWN,Vector3(0.07,2,0.08),"293b3a",chair)
			box(Vector3.DOWN*2,Vector3(1.65,0.13,0.63),"ce5c38",chair)
			box(Vector3(0,-1.72,-side*0.28),Vector3(1.65,0.54,0.12),"d96c44",chair)
			seats.append(chair)
	lift_cam = Camera3D.new()
	add_child(lift_cam)

func ride_lift():
	if not club.site(7) or club.world.park.active: return
	if refresh_needed(): rebuild()
	travelling = 0
	lift_cam.make_current()

func refresh_needed() -> bool:
	return seats.is_empty() or club.refresh

func animate(dt: float):
	phase += dt
	for i in seats.size():
		var side := -1 if i<6 else 1
		var t := fmod(phase*0.09+i/6.0,1)
		seats[i].position = lift_a.lerp(lift_b,t if side==1 else 1-t)+Vector3.RIGHT*side*1.7
	if travelling>=0:
		travelling += dt/9
		lift_cam.position = lift_a.lerp(lift_b,minf(1,travelling))+Vector3(1.7,-1,0)
		lift_cam.look_at(lift_cam.position+Vector3(-3,-4,-9))
		if travelling>=1:
			travelling = -1
			club.world.park.spawn_at(club.world.park.route.points[0],0)
