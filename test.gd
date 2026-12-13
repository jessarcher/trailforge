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
	quit(0 if ok else 1)
