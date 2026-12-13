extends CanvasLayer

const SETTINGS = "user://view.cfg"
var save_enabled := true
var controls := preload("res://controls.gd").new()
var main := VBoxContainer.new()
var settings := VBoxContainer.new()
var slider := HSlider.new()
var readout := Label.new()
var volume := HSlider.new()
var volume_label := Label.new()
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
		var title := Label.new()
		title.text = "TRAILFORGE   /   PAUSED" if page==main else "SETTINGS"
		title.add_theme_font_size_override("font_size",24)
		title.add_theme_color_override("font_color",Color("ffd781"))
		page.add_child(title)
	resume_button = button(main,"Resume",resume)
	button(main,"Settings",open_settings)
	button(main,"Quit game",func(): get_tree().quit())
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
	settings.add_child(volume_label)
	volume.min_value = 0
	volume.max_value = 100
	volume.step = 1
	volume.custom_minimum_size.y = 32
	settings.add_child(volume)
	volume.value_changed.connect(set_volume)
	volume.value = config.get_value("audio","volume",100)
	set_volume(volume.value)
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
		if controls.visible:
			close_controls()
		elif settings.visible:
			back()
		else:
			resume()
