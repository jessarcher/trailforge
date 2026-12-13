extends SceneTree

func _initialize():
	run.call_deferred()

func run():
	var game = load("res://forest.tscn").instantiate()
	root.add_child(game)
	var start = game.elevation(Vector3.ZERO)
	game.stroke(Vector3.ZERO,-1)
	var ok = game.elevation(Vector3.ZERO)<start and game.dirt>0
	var target = Vector3(3,0,2)
	var base = game.elevation(target)
	game.stroke(target,1)
	var peak = game.elevation(target)
	ok = ok and peak>base and game.dirt==0
	game.stroke(target,0)
	var change := 0.0
	for i in game.heights.size():
		change += game.heights[i]-game.original[i]
	ok = ok and game.elevation(target)<peak and absf(change)<0.001
	print("Soil transfer and smoothing: ",ok)
	quit(0 if ok else 1)
