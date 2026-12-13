extends CanvasLayer

signal ride_requested(colour: Color)
signal dismount_requested
signal reset_requested

const PROMPTS = [
	"Reset the whole map? All your trails will be lost.",
	"Are you sure sure? Even that one perfect berm?",
	"Just double-checking. Have you told the shovel?",
	"The dirt has requested a second opinion. Still bulldoze it?",
	"Last chance! Return every scoop to its ancestral home?"
]
var reset_stage := 0
var confirmation := VBoxContainer.new()
var question := Label.new()
var confirm_button: Button
var cancel_button: Button
var garage := VBoxContainer.new()
var bike_colour := ColorPickerButton.new()
var spawn_button: Button
var dismount_button: Button
var bike_active := false
signal god_mode_changed(enabled: bool)

var show_fps := CheckButton.new()
var bob := HSlider.new()
var bob_label := Label.new()
var god_mode := false
var secret_button: Button
var puzzle := VBoxContainer.new()
var answer := LineEdit.new()
var hint := Label.new()

const SETTINGS = "user://view.cfg"
var save_enabled := true
var controls := preload("res://controls.gd").new()
var main := VBoxContainer.new()
var settings := VBoxContainer.new()
var slider := HSlider.new()
var readout := Label.new()
var volume := HSlider.new()
var volume_label := Label.new()
var logo := TextureRect.new()
var settings_button: Button
var resume_button: Button
var camera: Camera3D
var tool_node: Node3D
var tool_origin: Vector3

func setup(eye: Camera3D, shovel: Node3D):
	camera = eye
	tool_node = shovel
	tool_origin = shovel.position
	process_mode = Node.PROCESS_MODE_WHEN_PAUSED
	layer = 8
	var shade := ColorRect.new()
	shade.color = Color("081912ad")
	add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel := PanelContainer.new()
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color("102c25")
	bg.set_corner_radius_all(18)
	bg.set_content_margin_all(32)
	panel.add_theme_stylebox_override("panel",bg)
	center.add_child(panel)
	for page in [main,settings]:
		panel.add_child(page)
		page.custom_minimum_size.x = 340
		page.add_theme_constant_override("separation",16)
		if page == main:
			logo.texture = preload("res://branding/logo.png")
			logo.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
			logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			logo.custom_minimum_size.y = 113
			page.add_child(logo)
		var title := Label.new()
		title.text = "PAUSED" if page==main else "SETTINGS"
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER if page == main else HORIZONTAL_ALIGNMENT_LEFT
		title.add_theme_font_size_override("font_size",24)
		title.add_theme_color_override("font_color",Color("ffd781"))
		page.add_child(title)
	resume_button = button(main,"Resume",resume)
	settings_button = button(main,"Settings",open_settings)
	button(main,"Bike garage",open_garage)
	button(main,"Reset map",open_reset)
	button(main,"Quit game",func(): get_tree().quit())
	setup_puzzle(panel)
	setup_trail_menu(panel)
	settings.add_child(readout)
	slider.min_value = 60
	slider.max_value = 100
	slider.step = 1
	slider.custom_minimum_size.y = 32
	settings.add_child(slider)
	slider.value_changed.connect(set_fov)
	var config := ConfigFile.new()
	if FileAccess.file_exists(SETTINGS):
		config.load(SETTINGS)
	slider.value = config.get_value("view","fov",75)
	set_fov(slider.value)
	button(settings,"Reset to 75°",func(): slider.value = 75)
	settings.add_child(bob_label)
	bob.max_value = 100
	bob.step = 1
	bob.custom_minimum_size.y = 32
	settings.add_child(bob)
	bob.value_changed.connect(set_bob_label)
	bob.value = config.get_value("view","bob",55)
	set_bob_label(bob.value)
	settings.add_child(volume_label)
	volume.min_value = 0
	volume.max_value = 100
	volume.step = 1
	volume.custom_minimum_size.y = 32
	settings.add_child(volume)
	volume.value_changed.connect(set_volume)
	volume.value = config.get_value("audio","volume",100)
	set_volume(volume.value)
	show_fps.text = "Show FPS"
	show_fps.button_pressed = config.get_value("view","show_fps",false)
	settings.add_child(show_fps)
	panel.add_child(controls)
	controls.setup(config,close_controls)
	controls.hide()
	button(settings,"Controls",open_controls)
	button(settings,"Back",back)
	settings.hide()
	hide()

func button(page, caption, action) -> Button:
	var b := Button.new()
	b.text = caption
	b.custom_minimum_size.y = 48
	b.add_theme_font_size_override("font_size",20)
	b.pressed.connect(action)
	page.add_child(b)
	return b

func set_volume(value: float):
	volume_label.text = "Master volume     %d%%" % value
	AudioServer.set_bus_mute(0,value==0)
	AudioServer.set_bus_volume_db(0,linear_to_db(maxf(value/100,0.0001)))

func set_fov(value: float):
	camera.fov = value
	readout.text = "Vertical field of view     %d°" % value
	# Keep the shovel in frame at both ends of the slider.
	var factor := tan(deg_to_rad(value/2))/tan(deg_to_rad(37.5))
	tool_node.position = tool_origin*Vector3(factor,factor,1)

func open_settings():
	main.hide()
	settings.show()
	slider.grab_focus()

func open_controls():
	settings.hide()
	controls.show()
	controls.buttons["Forward"].grab_focus()

func close_controls():
	save_settings()
	controls.hide()
	settings.show()
	slider.grab_focus()

func save_settings():
	if not save_enabled: return
	var config := ConfigFile.new()
	config.set_value("view","fov",slider.value)
	config.set_value("view","bob",bob.value)
	config.set_value("view","show_fps",show_fps.button_pressed)
	config.set_value("audio","volume",volume.value)
	controls.store(config)
	config.save(SETTINGS)

func back():
	save_settings()
	settings.hide()
	main.show()
	resume_button.grab_focus()

func open():
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	show()
	resume_button.grab_focus()

func resume():
	hide()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	get_tree().paused = false

func _input(event):
	if controls.listening!="":
		get_viewport().set_input_as_handled()
		controls.bind_event(event)
		return
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		if garage.visible or confirmation.visible:
			close_trail_menu()
		elif puzzle.visible:
			close_puzzle()
		elif controls.visible:
			close_controls()
		elif settings.visible:
			back()
		else:
			resume()

func set_bob_label(value: float):
	bob_label.text = "View bobbing     Off" if value==0 else "View bobbing     %d%%" % value

func setup_puzzle(panel: PanelContainer):
	secret_button = button(main,"A hidden trail…",open_puzzle)
	secret_button.mouse_entered.connect(reveal.bind(true))
	secret_button.mouse_exited.connect(reveal.bind(false))
	reveal(false)
	panel.add_child(puzzle)
	puzzle.custom_minimum_size.x = 360
	puzzle.add_theme_constant_override("separation",16)
	var title := Label.new()
	title.text = "THE HIDDEN TRAIL"
	title.add_theme_font_size_override("font_size",24)
	title.modulate = Color("ffd781")
	puzzle.add_child(title)
	puzzle.add_child(hint)
	answer.placeholder_text = "Enter the trail code"
	answer.custom_minimum_size.y = 44
	answer.text_submitted.connect(check_answer)
	puzzle.add_child(answer)
	button(puzzle,"Unlock",func(): check_answer(answer.text))
	button(puzzle,"Back",close_puzzle)
	puzzle.hide()

func reveal(hovered: bool):
	secret_button.modulate.a = 1.0 if god_mode or hovered else 0.0
	secret_button.focus_mode = Control.FOCUS_ALL if god_mode else Control.FOCUS_NONE

func open_puzzle():
	if god_mode:
		set_god_mode(false)
		return
	main.hide()
	hint.text = "You found a secret! What's the code?"
	puzzle.show()
	answer.grab_focus()

func close_puzzle():
	answer.clear()
	puzzle.hide()
	main.show()
	resume_button.grab_focus()

func check_answer(guess: String):
	# Hey trail detective! This hidden puzzle is here for you to solve.
	# Number the alphabet from A = 1 to Z = 26. Read the trail markers.
	var markers := [7,18,1,16,5,19,18,20,1,19,20,25]
	var phrase := ""
	for marker in markers:
		phrase += String.chr(96+marker)
	if guess!=phrase:
		hint.text = "Try again. Look for the trail markers."
		answer.select_all()
		answer.grab_focus()
		return
	set_god_mode(true)
	close_puzzle()

func set_god_mode(enabled: bool):
	god_mode = enabled
	secret_button.text = "Disable god mode" if enabled else "A hidden trail…"
	reveal(false)
	god_mode_changed.emit(enabled)

func setup_trail_menu(panel: PanelContainer):
	for page in [confirmation,garage]:
		panel.add_child(page)
		page.custom_minimum_size.x = 420
		page.add_theme_constant_override("separation",16)
		page.hide()
		var title := Label.new()
		title.text = "BIKE GARAGE" if page==garage else "RESET MAP"
		title.modulate = Color("ffd781")
		title.add_theme_font_size_override("font_size",24)
		page.add_child(title)
	var caption := Label.new()
	caption.text = "Frame, rims and helmet colour"
	garage.add_child(caption)
	bike_colour.color = Color("ff632c")
	bike_colour.edit_alpha = false
	bike_colour.custom_minimum_size.y = 56
	garage.add_child(bike_colour)
	spawn_button = button(garage,"Spawn and ride",start_ride)
	dismount_button = button(garage,"Back to building",stop_ride)
	button(garage,"Back",close_trail_menu)
	question.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	question.custom_minimum_size = Vector2(420,85)
	question.add_theme_font_size_override("font_size",20)
	confirmation.add_child(question)
	cancel_button = button(confirmation,"Keep my trails",close_trail_menu)
	confirm_button = button(confirmation,"Continue",confirm_reset)

func open_garage():
	main.hide()
	garage.show()
	dismount_button.visible = bike_active
	spawn_button.text = "Apply colour and ride" if bike_active else "Spawn and ride"
	bike_colour.grab_focus()

func close_trail_menu():
	reset_stage = 0
	confirmation.hide()
	garage.hide()
	main.show()
	resume_button.grab_focus()

func start_ride():
	bike_active = true
	ride_requested.emit(bike_colour.color)
	close_trail_menu()
	resume()

func stop_ride():
	bike_active = false
	dismount_requested.emit()
	close_trail_menu()
	resume()

func open_reset():
	main.hide()
	reset_stage = 0
	confirmation.show()
	update_prompt()

func update_prompt():
	question.text = "%d / 5    %s" % [reset_stage+1,PROMPTS[reset_stage]]
	confirm_button.text = "Reset the whole map" if reset_stage==PROMPTS.size()-1 else "Yes, continue"
	cancel_button.grab_focus()

func confirm_reset():
	if not confirmation.visible: return
	reset_stage += 1
	if reset_stage<PROMPTS.size():
		update_prompt()
		return
	bike_active = false
	reset_requested.emit()
	close_trail_menu()
	resume()
