extends Node

var world
var follow := Camera3D.new()
var boarding := false
var mounting := false
var elapsed := 0.0
var from: Transform3D
var to: Transform3D
var side: Transform3D
var external := false

func setup(game):
	world = game
	game.add_child(follow)
	game.pause_menu.third_person.toggled.connect(func(_v): refresh())
	refresh()
	if not game.pause_menu.animate: return
	# Match the engine splash until the first world frame is ready.
	var cover := CanvasLayer.new()
	cover.layer = 12
	add_child(cover)
	var bg := ColorRect.new()
	bg.color = Color("f1cb96")
	cover.add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var splash := TextureRect.new()
	splash.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	splash.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	splash.texture = preload("res://branding/splash.png")
	bg.add_child(splash)
	splash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	splash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var fade := cover.create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	fade.tween_interval(0.14)
	fade.tween_property(bg,"modulate:a",0.0,0.72).set_trans(Tween.TRANS_SINE)
	fade.tween_callback(cover.queue_free)

func refresh():
	if world.choosing or world.bike.visible or boarding: return
	external = world.pause_menu.third_person.button_pressed
	world.worker.set_external(external)
	world.shovel.visible = not external and not world.timber.equipped
	world.timber.axe.visible = not external and world.timber.equipped
	if external:
		position_camera()
		follow.make_current()
	else:
		world.eye.make_current()

func position_camera():
	var eye: Camera3D = world.eye
	follow.environment = eye.environment
	follow.fov = eye.fov
	# Maintain a fixed shoulder offset while aiming at the shovel's ray.
	var orbit := Basis.from_euler(Vector3(clampf(eye.rotation.x,-1.18,0.34),eye.rotation.y,0))
	var anchor := eye.position-Vector3.UP*0.18
	var arm := orbit*Vector3(0.65,0.52,2.85)
	var end := anchor
	for i in range(1,15):
		var p := anchor+arm*(i/14.0)
		if not world.noclip and (p.y<world.elevation(p)+0.24 or world.tree_contact(p,0.12)): break
		end = p
	follow.position = end
	follow.look_at(eye.position-eye.basis.z*3.35)
	if world.timber.equipped:
		var aim: Vector3 = eye.position-eye.basis.z*2.5
		if world.timber.target>=0:
			var tree: Vector3 = world.timber.trunks[world.timber.target].position
			aim = eye.position-eye.basis.z*maxf(0.1,(eye.position-tree).dot(eye.basis.z))
		world.timber.reticle.position = follow.unproject_position(aim)-world.timber.reticle.size*0.5

func begin(enter: bool, walking: Transform3D):
	var bike = world.bike
	boarding = true
	mounting = enter
	elapsed = 0
	var forward := Vector3.FORWARD.rotated(Vector3.UP,bike.yaw)
	var left := Vector3.LEFT.rotated(Vector3.UP,bike.yaw)
	var center: Vector3 = bike.position+Vector3.UP*0.45*bike.model.factor
	var offset: Vector3 = center+(left*2.75-forward*1.35+Vector3.UP*0.73)*bike.model.factor
	offset.y = maxf(offset.y,world.elevation(offset)+0.42)
	side = Transform3D(Basis.IDENTITY,offset).looking_at(center,Vector3.UP)
	from = walking if enter else bike.chase.transform
	to = bike.chase.transform if enter else walking
	bike.cancel_hop()
	bike.model.steer(0)
	bike.chase.make_current()
	step(0)

func step(dt: float):
	elapsed += dt
	var t := clampf(elapsed/0.92,0,1)
	var bike = world.bike
	var off := smoothstep(0.10,0.91,1.0-t if mounting else t)
	bike.model.pose(bike.compression.x,bike.compression.y,bike.crank,0,0,0,0,0,0,0,0,off)
	bike.chase.transform = from.interpolate_with(side,smoothstep(0,0.41,t)).interpolate_with(to,smoothstep(0.57,1,t))
	if t>=1:
		boarding = false
		if mounting:
			bike.update_pose(world)
		else:
			world.stop_ride(false)

func cancel():
	boarding = false
