extends Node

const Plan = preload("res://jump_plan.gd")
var club
var w:
	get: return club.world

# Saved in the active career only. A plan can be reused even after the
# player has cleared the original terrain.
func remember(recipe: Array):
	var history: Array = club.d.library
	var stamp := recipe.duplicate()
	for old in history:
		if old.recipe[0]==stamp[0] and old.recipe.slice(4)==stamp.slice(4):
			old.recipe = stamp
			old.map = club.map
			history.erase(old)
			history.push_front(old)
			return
	history.push_front({"recipe":stamp,"map":club.map,"pinned":false})
	var extras := 0
	for item in history:
		if not item.pinned: extras += 1
		if extras>12:
			history.erase(item)
			break

func pin(item: Dictionary):
	var count := 0
	for entry in club.d.library:
		if entry.pinned: count += 1
	if not item.pinned and count>=12:
		club.report = "Unpin a design before adding a new favourite."
		return
	item.pinned = not item.pinned
	club.c.dirty = true

func panel(ui):
	ui.heading("My blueprints")
	ui.paragraph("Finish a build to save its settings here. Pin up to 12 favourites. On foot, choose Nearby to place a copy in front of you or Original to revisit the saved spot. Adjust it in the drone before building.")
	if w.bike.visible or w.plan: ui.paragraph("Dismount and finish or cancel the current outline to preview another design.",ui.GOLD)
	for pinned in [true,false]:
		var first := true
		for item in club.d.library:
			if item.pinned!=pinned: continue
			if first:
				ui.paragraph("FAVOURITES" if pinned else "RECENT DESIGNS",ui.MINT)
				first = false
			var recipe: Array = item.recipe
			var line = ui.row(ui.body)
			var name: String = "%s    •    %d%%    •    %s    /    %s" % [Plan.NAMES[recipe[0]],recipe[4],"Timber" if recipe[11] else "Soil",club.V.NAMES[item.map]]
			var title = ui.label(line,name,16)
			title.custom_minimum_size.x = 474
			title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			ui.button(line,"Unpin" if pinned else "Pin",ui.changed.bind(pin.bind(item)),pinned)
			var busy: bool = w.bike.visible or w.plan!=null
			ui.button(line,"Nearby",nearby.bind(recipe)).disabled = busy
			ui.button(line,"Original",preview.bind(recipe)).disabled = busy or item.map!=club.map

func nearby(recipe: Array):
	var copy := recipe.duplicate()
	var p: Vector3 = w.eye.position-Vector3.BACK.rotated(Vector3.UP,w.eye.rotation.y)*5
	copy[1] = p.x
	copy[2] = p.z
	copy[3] = w.eye.rotation.y
	preview(copy)

func preview(recipe: Array):
	if w.plan or w.bike.visible: return
	club.phone.go()
	w.drone.spacing.select(0)
	w.begin_design(Vector3(recipe[1],0,recipe[2]))
	for i in 6: w.drone.knobs[i].set_value_no_signal(recipe[4+i])
	w.drone.bend.set_value_no_signal(recipe[12] if recipe.size()>12 else 90)
	w.drone.pace.select(int(recipe[10]))
	w.drone.wood.set_pressed_no_signal(bool(recipe[11]))
	w.preview(int(recipe[0]),recipe[3])
	w.drone.frame_design()
