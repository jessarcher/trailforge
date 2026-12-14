extends Node3D

var club
var w:
	get: return club.world
var vehicle := -1
var speed := 0.0
var wait := 0.0
var arm: Node3D
var truck: Node3D
var cab := Camera3D.new()
var load_size := 1
var operator_model: Node3D
var assignment
var work := 0.0
var machine: bool:
	get: return vehicle>=0 and vehicle!=2

func _ready():
	add_child(cab)

func purchase(i: int, rent: bool):
	if i in club.d.equipment or club.d.rental==i: return
	var price: int = club.V.MACHINES[i][1]
	if not club.pay(ceili(price*0.12) if rent else price): return
	if rent: club.d.rental = i
	else: club.d.equipment.append(i)
	club.gain("machines")
	club.note(club.V.MACHINES[i][0]+(" rented until morning." if rent else " added to your shed."))

func use(i: int):
	if machine: leave()
	if i==2:
		vehicle = -1 if vehicle==2 else 2
		w.timber.equip(vehicle==2)
		return
	if i==8:
		if not w.plan:
			club.report = "Place a dirt outline first."
			return
		if not club.pay(35): return
		w.spare_soil += minf(14,maxf(0,w.plan.remaining(w.heights)-w.spare_soil))
		w.show_guide()
		club.note("Air drop delivered. Pack the outline with "+w.controls.label("Design")+".")
		return
	vehicle = i
	w.timber.equip(false)
	truck = Node3D.new()
	add_child(truck)
	truck.position = w.eye.position
	truck.rotation.y = w.eye.rotation.y
	truck.position.y = w.elevation(truck.position)
	var box: Callable = club.village.box
	var paint := "edae2e" if i!=7 else "d65c3d"
	var ink := "24383a"
	var size := 0.63 if i==0 else (0.84 if i in [1,3,4] else 1.15)
	truck.scale = Vector3.ONE*size
	if i==0:
		for side in [-1,1]:
			box.call(Vector3(0.39*side,0.71,0.56),Vector3(0.08,0.08,1.88),"8c613b",truck)
		box.call(Vector3(0,0.66,-0.27),Vector3(1.08,0.45,1.15),paint,truck)
	else:
		box.call(Vector3(0,0.65,0),Vector3(1.74,0.64,2.6),paint,truck)
		box.call(Vector3(0,1.55,0.11),Vector3(1.38,1.35,1.35),"365b60",truck)
		for x in [-0.7,0.7]:
			for z in [-0.63,0.85]:
				box.call(Vector3(x,1.55,z),Vector3(0.09,1.4,0.1),ink,truck)
			box.call(Vector3(x,1,-1.32),Vector3(0.32,0.26,0.08),"fff2b9",truck)
		box.call(Vector3(0,2.25,0.1),Vector3(1.7,0.18,1.6),paint,truck)
		box.call(Vector3(0,2.41,0.1),Vector3(0.35,0.18,0.3),"ff7133",truck)
	for x in ([0] if i==0 else [-0.88,0.88]):
		for z in ([-0.6] if i==0 else [-0.85,0.85]):
			var wheel = w.cylinder(truck,Vector3(x,0.43,z),0.46,0.46,0.39,"23262a")
			wheel.rotation.z = PI/2
			var hub = w.cylinder(truck,Vector3(x*1.03,0.43,z),0.26,0.26,0.42,paint)
			hub.rotation.z = PI/2
	arm = Node3D.new()
	truck.add_child(arm)
	arm.position = Vector3(0,0.86,-1.1)
	if i in [3,6]:
		box.call(Vector3(0,0.65,-0.62),Vector3(0.29,0.32,2.5),paint,arm).rotation.x = 0.68
		box.call(Vector3(0,0.44,-1.95),Vector3(0.26,2.53,0.29),paint,arm).rotation.x = 0.28
		box.call(Vector3(0,-0.59,-2.4),Vector3(1.14,0.59,0.94),ink,arm)
	elif i==1:
		w.cylinder(arm,Vector3(0,-0.36,-0.65),0.5,0.5,2.08,"5a6766").rotation.z = PI/2
	elif i==7:
		box.call(Vector3(0,0.34,2.89),Vector3(1.86,1.05,1.85),paint,arm)
		if w.scoops.is_empty() and club.pay(25): w.scoops.append(9.8)
	elif i!=0:
		box.call(Vector3(0,-0.43,-0.63),Vector3(2.34,0.92,0.36),ink,arm)
		box.call(Vector3(0,-0.76,-0.97),Vector3(2.34,0.15,0.75),paint,arm)
	w.shovel.hide()
	w.worker.hide()
	cab.make_current()
	speed = 0
	wait = 0

func leave():
	if is_instance_valid(truck): truck.queue_free()
	truck = null
	vehicle = -1
	speed = 0
	w.eye.make_current()
	w.worker.show()
	w.view.refresh()
	w.update_pile()

func drive(dt: float):
	var controls = w.controls
	var steer := int(controls.held("Left"))-int(controls.held("Right"))
	var throttle := int(controls.held("Forward"))-int(controls.held("Back"))
	speed = move_toward(speed,throttle*(6 if vehicle in [4,7] else 3.8),dt*8)
	truck.rotation.y += steer*dt*1.5
	var at: Vector3 = truck.position-truck.basis.z.normalized()*dt*speed
	if not w.tree_contact(at,0.82) and maxf(absf(at.x),absf(at.z))<w.EXTENT-2: truck.position = at
	truck.position.y = w.elevation(truck.position)
	w.eye.position = truck.position+Vector3.UP*1.64
	w.feet = truck.position.y
	w.eye.rotation = Vector3(-0.38,truck.rotation.y,0)
	var target: Vector3 = truck.position-truck.basis.z*3.35
	target.y = w.elevation(target)
	cab.position = truck.position+truck.basis.z*5.5+Vector3.UP*4.1
	cab.look_at(target+Vector3.UP*0.3)
	w.marker.clear_surfaces()
	w.marker.surface_begin(Mesh.PRIMITIVE_LINE_STRIP)
	for j in 41:
		var p := target+Vector3(cos(TAU*j/40),0,sin(TAU*j/40))*1.0
		p.y = w.elevation(p)+0.08
		w.marker.surface_add_vertex(p)
	w.marker.surface_end()
	wait = maxf(0,wait-dt)
	arm.rotation.x = sin(wait*PI/0.69)*0.57
	var dig: bool = controls.held("Dig")
	var dump: bool = controls.held("Deposit")
	if wait==0 and (dig or dump):
		wait = 0.69
		if vehicle==1:
			if w.plan and w.plan.contains(target):
				for j in 4:
					if not w.smooth_jump(target): break
			else:
				w.stroke(target,0)
				club.trail.wear = maxf(0,club.trail.wear-0.12)
		else:
			var old: float = w.radius
			load_size = club.V.MACHINES[vehicle][2]
			w.radius = sqrt(load_size)*1.12
			w.stroke(target,-1 if dig else 1)
			w.radius = old
			load_size = 1
	w.hud.text = "%s    •    %.1f m³ onboard" % [club.V.MACHINES[vehicle][0],w.scoops.reduce(func(a,v):return a+v,0.0)]
	w.hints.text = "WASD    Drive     •     "+("Hold dig to pack" if vehicle==1 else "Hold dig to load    •    Deposit to unload")+"     •     E    Exit"
	w.hints.show()

func assign():
	if assignment or not w.plan or not club.worker(0): return
	if not club.pay(28): return
	assignment = w.plan
	work = 0
	operator_model = Node3D.new()
	add_child(operator_model)
	operator_model.position = assignment.center+Vector3.RIGHT*(assignment.size.x*0.5+0.6)
	operator_model.position.y = w.elevation(operator_model.position)
	var box: Callable = club.village.box
	box.call(Vector3(0,1.13,0),Vector3(0.43,0.72,0.32),"f79034",operator_model)
	for s in [-1,1]:
		box.call(Vector3(0.13*s,0.4,0),Vector3(0.17,0.8,0.22),"364455",operator_model)
	box.call(Vector3(0,1.58,0),Vector3(0.29,0.28,0.26),"bc8153",operator_model)
	box.call(Vector3(0,1.75,0),Vector3(0.39,0.18,0.4),"f6c24c",operator_model)
	box.call(Vector3(-0.45,0.76,0),Vector3(0.08,1.5,0.08),"905f34",operator_model).rotation.z = -0.42
	club.note("Digger assigned. Leave the outline in place while they work.")

func tick(dt: float):
	if vehicle>=0 and not (club.d.rental==vehicle or vehicle in club.d.equipment):
		if machine: leave()
		else: vehicle = -1
	if not assignment: return
	if w.plan!=assignment:
		assignment = null
		operator_model.queue_free()
		return
	if w.bike.visible or w.park.active: return
	work += dt
	operator_model.rotation.z = sin(work*5)*0.17
	if work>=0.85:
		work = 0
		w.spare_soil += maxf(0,w.plan.remaining(w.heights)-w.spare_soil)
		w.smooth_jump(w.plan.center)
