extends SceneTree

func _initialize():
	run.call_deferred()

func run():
	var game = load("res://forest.tscn").instantiate()
	root.add_child(game)
	var start = game.elevation(Vector3.ZERO)
	game.stroke(Vector3.ZERO,-1)
	var ok = game.elevation(Vector3.ZERO)<start and game.scoops.size()==1 and game.pile.visible
	var target = Vector3(3,0,2)
	var base = game.elevation(target)
	game.stroke(target,1)
	var peak = game.elevation(target)
	ok = ok and peak>base and game.scoops.is_empty() and not game.pile.visible
	game.stroke(target,0)
	var change := 0.0
	for i in game.heights.size():
		change += game.heights[i]-game.original[i]
	ok = ok and game.elevation(target)<peak and absf(change)<0.001
	print("Soil transfer and smoothing: ",ok)
	var old_height := 0.0
	for radius in [0.5,1.0,1.5]:
		game.radius = radius
		game.stroke(Vector3.ZERO,-1)
		ok = ok and game.pile.scale.z>old_height
		old_height = game.pile.scale.z
	var full = game.heights.duplicate()
	var count = game.history.size()
	ok = ok and game.scoops.size()==3 and not game.stroke(Vector3.ZERO,-1)
	ok = ok and game.heights==full and game.history.size()==count
	game.stroke(target,1)
	ok = ok and game.scoops.size()==2 and game.pile.scale.z<old_height
	var undo := InputEventKey.new()
	undo.keycode = KEY_Z
	undo.pressed = true
	game._input(undo)
	ok = ok and game.scoops.size()==3 and game.heights==full
	for i in 3:
		game.stroke(target,1)
	ok = ok and not game.pile.visible and not game.stroke(target,1)
	change = 0.0
	for i in game.heights.size():
		change += game.heights[i]-game.original[i]
	ok = ok and absf(change)<0.001
	print("Three scoops, overflow, undo and deposit: ",ok)
	for kind in 3:
		var required := 0.0
		for tier in 3:
			var result = check_design(game,kind,tier)
			var design = game.JumpPlan.new(game,Vector3.ZERO,0,kind,tier)
			print("Jump ",kind," size ",tier," (",snappedf(design.required,0.01)," m³): ",result)
			ok = ok and result and design.required>required
			required = design.required
	var controls := check_controls(game)
	print("Movement, radius, pause and FOV: ",controls)
	ok = ok and controls
	quit(0 if ok else 1)

func key(game, code):
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = true
	game._input(event)

func check_design(game, kind: int, tier: int) -> bool:
	game.clear_design()
	game.wait_release = false
	game.heights = game.original.duplicate()
	game.radius = 1.0
	var supply := Vector3(-6,0,0)
	var point := Vector3(2,0,1)
	game.design_action(point,0.6)
	if game.choosing: return false
	game.stroke(supply,-1)
	game.stroke(point,1)
	game.design_action(point,0.3)
	if game.choosing: return false
	game.design_action(point,0.3)
	if not game.choosing: return false
	key(game,KEY_1+kind)
	for i in 3: key(game,KEY_S)
	for i in tier: key(game,KEY_W)
	key(game,KEY_D)
	key(game,KEY_ENTER)
	var plan = game.plan
	if game.choosing or plan.kind!=kind or plan.tier!=tier or game.wire.get_surface_count()!=1: return false
	if game.smooth_jump(point): return false
	for j in 160:
		if plan.remaining(game.heights)<=0.00001: break
		game.stroke(supply+Vector3(0,0,j%8),-1)
		game.stroke(point,1)
	if plan.remaining(game.heights)>0.00001 or game.smooth_jump(supply): return false
	for i in 7:
		if not game.smooth_jump(point) or not game.plan: return false
	if not game.smooth_jump(point) or game.plan or game.wire.get_surface_count()!=0: return false
	for i in plan.cells.size():
		if not is_equal_approx(game.heights[plan.cells[i]],plan.target[i]): return false
	var change := 0.0
	for i in game.heights.size():
		change += game.heights[i]-game.original[i]
	if absf(change)>0.001: return false
	key(game,KEY_Z)
	if game.passes!=7 or game.plan!=plan: return false
	key(game,KEY_X)
	return game.plan==null and not game.guide.visible

func check_controls(game) -> bool:
	var wheel := InputEventMouseButton.new()
	wheel.pressed = true
	wheel.button_index = MOUSE_BUTTON_WHEEL_DOWN
	for i in 20:
		game._input(wheel)
	var ok: bool = game.radius==0.25
	var start: float = game.eye.position.y
	key(game,KEY_SPACE)
	game.move_player(0.1,false)
	var v: float = game.vertical_speed
	key(game,KEY_SPACE)
	ok = ok and game.eye.position.y>start and not game.grounded and game.vertical_speed==v
	for i in 90: game.move_player(1.0/60,false)
	ok = ok and game.grounded and is_equal_approx(start,game.eye.position.y)
	game.move_player(0.2,true)
	ok = ok and game.eye.position.y<start-0.5
	game.move_player(0.2,false)
	ok = ok and is_equal_approx(start,game.eye.position.y)
	key(game,KEY_ESCAPE)
	var menu = game.pause_menu
	ok = ok and paused and menu.visible and not game.can_process() and menu.can_process()
	menu.main.get_child(2).pressed.emit()
	var previous: float = menu.slider.value
	menu.slider.value = 92
	ok = ok and menu.settings.visible and game.eye.fov==92
	menu.slider.value = previous
	menu.back()
	menu.resume_button.pressed.emit()
	return ok and not paused and not menu.visible and game.can_process()
