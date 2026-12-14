extends RefCounted

const Join = preload("res://trail_join.gd")
const Plan = preload("res://jump_plan.gd")
var game
var ui
var open := Button.new()
var panel := PanelContainer.new()
var prompt := Label.new()
var first_label := Label.new()
var second_label := Label.new()
var extend := Button.new()
var confirm := Button.new()
var reset := Button.new()
var active := false
var first := -1
var patch := {}
var before := PackedFloat32Array()

func action(stack: Node, button: Button, title: String, callback: Callable):
	button.text = title
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size.y = 40
	button.pressed.connect(callback)
	stack.add_child(button)

func setup(drone):
	ui = drone
	game = drone.game
	action(ui,open,"Merge builds   [J]",begin)
	open.custom_minimum_size.x = 212
	open.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	open.position = Vector2(ui.get_viewport().get_visible_rect().size.x-232,16)
	for button in [open,confirm,extend]:
		for state in ["normal","hover","pressed"]:
			var style := StyleBoxFlat.new()
			style.bg_color = Color("ffcf77") if state=="normal" else Color("ffe4af")
			style.set_corner_radius_all(8)
			button.add_theme_stylebox_override(state,style)
			button.add_theme_color_override("font_color" if state=="normal" else "font_"+state+"_color",Color("102923"))
	open.tooltip_text = "Join two finished dirt builds or extend a berm."
	ui.add_child(panel)
	panel.position = Vector2(16,16)
	panel.custom_minimum_size.x = 296
	ui.card(panel)
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation",10)
	panel.add_child(stack)
	var title := Label.new()
	title.text = "MERGE BUILDS"
	title.modulate = Color("ffda91")
	title.add_theme_font_size_override("font_size",20)
	stack.add_child(title)
	for label in [first_label,second_label,prompt]:
		label.custom_minimum_size.x = 264
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		stack.add_child(label)
	first_label.modulate = Color("71e7f3")
	second_label.modulate = Color("ffd477")
	action(stack,extend,"Continue berm   [T]",continue_berm)
	action(stack,confirm,"Merge   [Enter]",commit)
	action(stack,reset,"Choose again",restart)
	action(stack,Button.new(),"Back to designs   [Esc]",back)
	panel.hide()

func begin():
	ui.finish_turn()
	ui.release_pointer()
	ui.more.hide()
	active = true
	for node in [ui.panel,ui.pace,ui.examples,open]: node.hide()
	panel.show()
	ui.ghost.clear_surfaces()
	ui.lattice.clear_surfaces()
	ui.info.modulate = Color.WHITE
	ui.info.text = "MERGE    /    Click two finished dirt builds that touch or overlap.\nWASD   Fly     Space / Ctrl   Up / down     Right drag   Look     Wheel   Zoom\nClick a berm and press T to line up another berm."
	restart()

func restart():
	rollback()
	first = -1
	first_label.text = "1    Choose a dirt build"
	second_label.text = "2    Choose its neighbour"
	prompt.text = "Click the first build on the ground. For overlapping builds, click the part that sticks out."
	game.wire.clear_surfaces()
	extend.hide()
	confirm.hide()
	reset.hide()
	panel.size = Vector2(296,0)
	panel.set_deferred("size",Vector2(296,0))

func choose(point: Vector3):
	if not patch.is_empty(): return
	var ids: Array = game.removal.candidates(point)
	var selected := -1
	for id in ids:
		if id<0 or id==first: continue
		var f: Dictionary = game.removal.feature(id)
		if f.has("recipe") and not f.recipe[11]:
			selected = id
			break
	if selected<0:
		prompt.text = "Pick a different dirt build." if first in ids and first>=0 else "Choose finished dirt. Timber, built-in tracks and old untracked patches can't be merged."
		return
	var plan: Plan = game.removal.shape(game.removal.feature(selected))
	if first<0:
		first = selected
		first_label.text = "1    "+Plan.NAMES[plan.kind]
		prompt.text = "Click a touching build to preview the join."
		extend.visible = plan.turn!=0 and plan.kind<game.career.DESIGN_COUNT[game.level()]
		if extend.visible: prompt.text += " Or continue this berm with a matching outline at its exit."
		reset.show()
		draw()
		return
	if Join.linked(game,first,selected):
		prompt.text = "Already merged. Pick another neighbour."
		return
	patch = Join.make(game,first,selected)
	if patch.is_empty():
		prompt.text = "No shared dirt to shape. Choose a build that touches the first one."
		return
	before.resize(patch.cells.size())
	for j in patch.cells.size(): before[j] = game.heights[patch.cells[j]]
	Join.apply(game,patch,true)
	draw()
	second_label.text = "2    "+Plan.NAMES[plan.kind]
	prompt.text = "Previewing a continuous bank." if patch.banked else "Previewing a smooth join."
	prompt.text += " Fly around to check it. Merge to keep it or choose again."
	extend.hide()
	confirm.show()

func draw():
	game.wire.clear_surfaces()
	ui.lattice.clear_surfaces()
	for id in [first,patch.get("b",-1)]:
		if id<0: continue
		var plan: Plan = game.removal.shape(game.removal.feature(id))
		var mesh: ImmediateMesh = game.wire if id==first else ui.lattice
		game.ink_guide.albedo_color = Color("71e7f3")
		mesh.surface_begin(Mesh.PRIMITIVE_LINES)
		for side in [-1,1]:
			for segment in 56:
				for j in [segment,segment+1]:
					var p := plan.trail_point(side,j/56.0)
					p.y = game.elevation(p)+0.045
					mesh.surface_add_vertex(p)
		if patch.is_empty():
			for u in [-0.28,0.28]:
				for p in [plan.trail_point(u,0.67),plan.trail_point(0,0.83)]:
					p.y = game.elevation(p)+0.06
					mesh.surface_add_vertex(p)
		mesh.surface_end()

func saved_heights(terrain: PackedFloat32Array) -> PackedFloat32Array:
	if patch.is_empty(): return terrain
	var result := terrain.duplicate()
	for j in patch.cells.size(): result[patch.cells[j]] = before[j]
	return result

func rollback():
	if patch.is_empty(): return
	for j in patch.cells.size(): game.heights[patch.cells[j]] = before[j]
	game.rebuild(patch.cells,true)
	patch = {}
	before.clear()

func close():
	rollback()
	active = false
	panel.hide()
	open.show()
	ui.panel.show()
	first = -1

func back():
	close()
	game.preview(game.plan.kind,game.heading)

func commit():
	if patch.is_empty(): return
	var chosen := patch
	rollback()
	game.clear_design()
	Join.apply(game,chosen)
	game.notice = "Merged    •    "+game.controls.label("Undo")+"   Undo"
	game.notice_time = 3

func continue_berm():
	if first<0 or not extend.visible: return
	var base: Plan = game.removal.shape(game.removal.feature(first))
	var angle: float = base.recipe[3]-base.turn*base.sweep
	var offset := base.trail_point(0,0)-base.center
	game.anchor = base.trail_point(0,1)-offset.rotated(Vector3.UP,-base.turn*base.sweep)
	close()
	for i in 6: ui.knobs[i].set_value_no_signal(base.recipe[4+i])
	ui.bend.set_value_no_signal(roundi(rad_to_deg(base.sweep)))
	ui.spacing.select(0)
	ui.wood.set_pressed_no_signal(false)
	game.merge_button.set_pressed_no_signal(true)
	game.preview(base.kind,angle)
	ui.frame_design()

func key(code: Key):
	match code:
		KEY_ESCAPE, KEY_X, KEY_J: back()
		KEY_ENTER, KEY_KP_ENTER: commit()
		KEY_T: continue_berm()
