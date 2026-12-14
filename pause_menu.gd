extends CanvasLayer

signal ride_requested(index: int, colours: Array, person: int, fit: int)
signal dismount_requested
signal reset_requested
signal map_requested(index: int)
const MAPS = preload("res://resort/valley.gd").NAMES
const DESCRIPTIONS := ["A gentle grade and open room to shape your own lines.",
	"Sunlit Aussie bush, pale gums and dry, rolling hills.",
	"A steep forest descent. Dodge the trunks or clear a line.",
	"Ride the test line. R restarts. Edits reset when you leave.",
	"Steep chute, flat run-in and a giant gap. R restarts."]
const RESOLUTIONS := [Vector2i.ZERO,Vector2i(1024,768),Vector2i(1280,720),Vector2i(1280,960),
	Vector2i(1440,900),Vector2i(1440,1080),Vector2i(1600,900),Vector2i(1920,1080),Vector2i(2560,1440),Vector2i(3840,2160)]
var resolution := HSlider.new()
var resolution_text := Label.new()
var downhill := CheckBox.new()
var hud_mode := OptionButton.new()
var maps := VBoxContainer.new()
var descriptions: Array[Label] = []
var bag := VBoxContainer.new()
var contents := Label.new()
var current_map := 0
var map_buttons: Array[Button] = []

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
const BikeModel = preload("res://bike_model.gd")
var presets := OptionButton.new()
var rider_choice := OptionButton.new()
var size_choice := OptionButton.new()
var rider_sizes := [1,0]
var pickers: Array[ColorPickerButton] = []
var bike_info := Label.new()
var preview := preload("res://garage_preview.gd").new()
var spawn_button: Button
var dismount_button: Button
var bike_active := false
signal god_mode_changed(enabled: bool)

var window_mode := OptionButton.new()
var windowed_size := Vector2i(1280,720)
var maximized := false
var show_fps := CheckButton.new()
var third_person := CheckButton.new()
var career
var animate := true
var surface := Control.new()
var fade: Tween
var changing := false
var bob := HSlider.new()
var bob_label := Label.new()
var god_mode := false
var secret_button: Button
var weather := OptionButton.new()
var god_toggle := CheckButton.new()
var god_unlocked := false
var puzzle := VBoxContainer.new()
var answer := LineEdit.new()
var hint := Label.new()

var settings_path := "user://view.cfg"
var save_enabled := true
var controls := preload("res://controls.gd").new()
var main := VBoxContainer.new()
var saves := preload("res://save_slots.gd").new()
var park_menu := preload("res://park_menu.gd").new()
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
	add_child(surface)
	surface.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var shade := ColorRect.new()
	shade.color = Color("081912ad")
	surface.add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	surface.add_child(center)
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
			logo.custom_minimum_size.y = 62
			main.add_theme_constant_override("separation",5)
			page.add_child(logo)
		var title := Label.new()
		title.text = "PAUSED" if page==main else "SETTINGS"
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER if page == main else HORIZONTAL_ALIGNMENT_LEFT
		title.add_theme_font_size_override("font_size",24)
		title.add_theme_color_override("font_color",Color("ffd781"))
		page.add_child(title)
	resume_button = button(main,"Resume",resume)
	var files := HBoxContainer.new()
	main.add_child(files)
	files.add_theme_constant_override("separation",8)
	var save := Button.new()
	files.add_child(save)
	save.text = "Save game"
	save.add_theme_font_size_override("font_size",18)
	save.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var browse := button(files,"Saves",saves.open)
	browse.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.add_child(saves)
	saves.setup(self,save)
	saves.hide()
	settings_button = button(main,"Settings",open_settings)
	panel.add_child(park_menu)
	park_menu.hide()
	var club := button(main,"Bike park   /   Season",park_menu.open)
	club.modulate = Color("99ffdc")
	main.move_child(club,3)
	button(main,"Park phone    [Tab]",func(): get_parent().resort.phone.open()).modulate = Color("ffd084")
	button(main,"Bike garage",open_garage)
	button(main,"Choose map",open_maps)
	setup_maps(panel)
	button(main,"Reset map",open_reset)
	button(main,"Quit game",func(): get_tree().quit())
	setup_puzzle(panel)
	setup_trail_menu(panel)
	settings.add_theme_constant_override("separation",7)
	var row := HBoxContainer.new()
	settings.add_child(row)
	var label := Label.new()
	label.text = "Window mode"
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(label)
	window_mode.add_item("Fullscreen",Window.MODE_FULLSCREEN)
	window_mode.add_item("Windowed",Window.MODE_WINDOWED)
	window_mode.custom_minimum_size = Vector2(160,40)
	row.add_child(window_mode)
	settings.add_child(readout)
	slider.min_value = 60
	slider.max_value = 100
	slider.step = 1
	slider.custom_minimum_size.y = 32
	settings.add_child(slider)
	slider.value_changed.connect(set_fov)
	var config := ConfigFile.new()
	if FileAccess.file_exists(settings_path):
		config.load(settings_path)
	weather.select(clampi(config.get_value("view","weather",0),0,5))
	saves.read(config)
	set_unlock(saves.unlocked[saves.active])
	rider_choice.select(clampi(config.get_value("rider","model",0),0,1))
	for i in 2:
		rider_sizes[i] = clampi(config.get_value("rider","size_%d" % i,rider_sizes[i]),0,2)
	update_fit()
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
	var checks := HBoxContainer.new()
	settings.add_child(checks)
	checks.add_child(show_fps)
	third_person.text = "Third-person walking"
	third_person.button_pressed = config.get_value("view","third_person",false)
	checks.add_child(third_person)
	downhill.text = "Downhill handling"
	downhill.tooltip_text = "Faster turn-in, progressive steering and drift recovery. Untick for Classic."
	downhill.button_pressed = config.get_value("rider","downhill",true)
	checks.add_child(downhill)
	panel.add_child(controls)
	controls.setup(config,close_controls)
	settings.add_child(resolution_text)
	resolution.max_value = RESOLUTIONS.size()-1
	resolution.step = 1
	resolution.tick_count = RESOLUTIONS.size()
	resolution.custom_minimum_size.y = 28
	resolution.value = config.get_value("display","resolution",0)
	settings.add_child(resolution)
	for item in ["HUD    /    Full","HUD    /    Speed + objective","HUD    /    Objective only"]:
		hud_mode.add_item(item)
	hud_mode.select(clampi(config.get_value("view","hud_mode",0),0,2))
	hud_mode.tooltip_text = "The career objective stays visible outside God Mode."
	hud_mode.custom_minimum_size.y = 38
	settings.add_child(hud_mode)
	restore_display(config)
	resolution.value_changed.connect(set_resolution)
	get_window().size_changed.connect(apply_resolution)
	set_resolution(resolution.value,false)
	window_mode.item_selected.connect(change_window_mode)
	controls.hide()
	button(settings,"Controls",open_controls)
	button(settings,"Back",back)
	settings.hide()
	hide()

func set_resolution(value: float, resize := true):
	var size: Vector2i = RESOLUTIONS[int(value)]
	resolution_text.text = "3D resolution     Native" if size==Vector2i.ZERO else "3D resolution     %d × %d" % [size.x,size.y]
	if resize and size!=Vector2i.ZERO and window_mode.get_selected_id()==Window.MODE_WINDOWED:
		windowed_size = size
		maximized = false
		if DisplayServer.get_name()!="headless" and not get_window().is_embedded(): restore_window()
	apply_resolution()

func apply_resolution():
	var win := get_window()
	var target: Vector2i = RESOLUTIONS[int(resolution.value)]
	var native := target==Vector2i.ZERO
	var ratio := float(win.size.x)/maxi(1,win.size.y) if native else float(target.x)/target.y
	# Render to the selected aspect ratio, retaining sharp, native text.
	var logical := Vector2i(maxi(1280,roundi(720*ratio)),maxi(720,roundi(1280/ratio)))
	if win.content_scale_size!=logical:
		win.content_scale_size = logical
	var width := minf(win.size.x,win.size.y*ratio)
	win.scaling_3d_scale = 1.0 if native else clampf(target.x/maxf(width,1),0.25,2.0)

func setup_maps(panel):
	for page in [maps,bag]:
		panel.add_child(page)
		page.hide()
		page.add_theme_constant_override("separation",10)
		page.custom_minimum_size.x = 480
		var title := Label.new()
		title.text = "CHOOSE MAP" if page==maps else "INVENTORY"
		title.modulate = Color("ffd781")
		title.add_theme_font_size_override("font_size",23)
		page.add_child(title)
	for i in DESCRIPTIONS.size():
		map_buttons.append(button(maps,MAPS[i],visit.bind(i)))
		var description := Label.new()
		description.text = DESCRIPTIONS[i]
		maps.add_child(description)
		descriptions.append(description)
	var note := Label.new()
	note.text = "More destinations in Tab → Regions. Bonus course edits reset."
	note.modulate = Color("a4d9bd")
	maps.add_child(note)
	button(maps,"Back",close_trail_menu)
	contents.add_theme_font_size_override("font_size",19)
	bag.add_child(contents)
	button(bag,"Close inventory    [I]",close_inventory)

func open_maps():
	main.hide()
	maps.show()
	for i in DESCRIPTIONS.size():
		var hidden: bool = i>=career.MAP_STAGE.size() and not god_mode
		map_buttons[i].visible = not hidden
		descriptions[i].visible = not hidden
		if hidden: continue
		var locked: bool = not god_mode and not career.available(i)
		map_buttons[i].disabled = locked
		var hint := "    •    Return to start" if i==current_map else ""
		if locked: hint = "    •    Win "+park_menu.park.Season.NAME[i]
		elif i<career.MAP_STAGE.size() and not god_mode:
			if career.stage==0: hint = "    •    Starter clearing"
			elif career.stage<4 and park_menu.park.Season.MAP[career.stage]==i: hint = "    •    Current event"
		map_buttons[i].text = MAPS[i]+hint
	map_buttons[current_map if current_map<map_buttons.size() else 0].grab_focus()

func visit(index: int):
	if not god_mode and not career.available(index): return
	current_map = index
	map_requested.emit(index)
	close_trail_menu()
	resume()

func inventory(logs: int, scoops: int):
	open()
	main.hide()
	bag.show()
	var species: String = get_parent().decks.species
	var tools := "1   Shovel     •     2   Axe\nChop trees for logs. Choose the local timber in the drone." if career.park.axe>=0 or god_mode else "1   Shovel     •     Buy a wooden axe in Bike park / Shop after Opening Day."
	if god_mode:
		contents.text = "%s\n\nUnlimited %s logs and dirt    •    One-hit axe\n3   Grass cutter     •     4   Pickaxe\n\n1   Shovel     •     2   Axe     •     B   All designs" % [MAPS[current_map],species]
		return
	tools += "\n3   Grass cutter     •     4   Pickaxe     /     Shop"
	var capacity := str(get_parent().scoop_limit)
	contents.text = "%s\n\n%s logs       %d     •     Shovel       %d / %s\n\n%s" % [MAPS[current_map],species,logs,scoops,capacity,tools]

func close_inventory():
	bag.hide()
	main.show()
	resume()

func restore_display(config: ConfigFile):
	var saved = config.get_value("display","size",windowed_size)
	if saved is Vector2i and saved.x>0 and saved.y>0:
		windowed_size = saved
	maximized = config.get_value("display","maximized",false)
	window_mode.select(0 if config.get_value("display","fullscreen",true) else 1)
	if DisplayServer.get_name()=="headless" or get_window().is_embedded(): return
	if window_mode.get_selected_id()==Window.MODE_WINDOWED:
		restore_window()
	get_window().size_changed.connect(remember_window)

func remember_window():
	if window_mode.get_selected_id()!=Window.MODE_WINDOWED: return
	var win := get_window()
	if win.mode==Window.MODE_MAXIMIZED:
		maximized = true
	elif win.mode==Window.MODE_WINDOWED and win.size.x>0 and win.size.y>0:
		maximized = false
		windowed_size = win.size

func restore_window():
	var win := get_window()
	var area := DisplayServer.screen_get_usable_rect(win.current_screen)
	# Keep the title bar reachable if the monitor or resolution changed.
	var available := (area.size-Vector2i(24,64)).max(Vector2i.ONE)
	var size := windowed_size.min(available)
	var restore_max := maximized
	win.mode = Window.MODE_WINDOWED
	win.size = size
	win.position = area.position+(area.size-size)/2
	if restore_max: win.mode = Window.MODE_MAXIMIZED

func change_window_mode(index: int):
	window_mode.select(index)
	if DisplayServer.get_name()!="headless" and not get_window().is_embedded():
		if window_mode.get_selected_id()==Window.MODE_FULLSCREEN:
			get_window().mode = Window.MODE_FULLSCREEN
		else:
			restore_window()
	save_settings()

func _exit_tree():
	# Resizes can happen outside Settings, including just before Alt+F4.
	if window_mode.item_count>0:
		save_settings()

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
	page_fade(main,settings,slider)

func open_controls():
	settings.hide()
	controls.show()
	controls.buttons["Forward"].grab_focus()

func close_controls():
	save_settings()
	controls.hide()
	settings.show()
	slider.grab_focus()

func save_settings(update_unlock := true) -> Error:
	if not save_enabled: return ERR_UNAVAILABLE
	var config := ConfigFile.new()
	config.set_value("rider","downhill",downhill.button_pressed)
	config.set_value("rider","model",rider_choice.selected)
	for i in 2:
		config.set_value("rider","size_%d" % i,rider_sizes[i])
	config.set_value("display","fullscreen",window_mode.get_selected_id()==Window.MODE_FULLSCREEN)
	config.set_value("display","size",windowed_size)
	config.set_value("display","maximized",maximized)
	config.set_value("display","resolution",int(resolution.value))
	config.set_value("view","hud_mode",hud_mode.selected)
	config.set_value("view","weather",weather.selected)
	config.set_value("view","fov",slider.value)
	config.set_value("view","bob",bob.value)
	config.set_value("view","third_person",third_person.button_pressed)
	config.set_value("view","show_fps",show_fps.button_pressed)
	config.set_value("audio","volume",volume.value)
	controls.store(config)
	if update_unlock: saves.unlocked[saves.active] = god_unlocked
	saves.store(config)
	var error := config.save(settings_path+".new")
	if error!=OK: return error
	return DirAccess.rename_absolute(settings_path+".new",settings_path)

func back():
	save_settings()
	page_fade(settings,main,resume_button)

func page_fade(outgoing: Control, incoming: Control, focus: Control):
	if changing: return
	changing = true
	if animate:
		var tween := create_tween()
		tween.tween_property(outgoing,"modulate:a",0.0,0.09)
		await tween.finished
	outgoing.hide()
	outgoing.modulate.a = 1
	incoming.show()
	focus.grab_focus()
	if animate:
		incoming.modulate.a = 0
		create_tween().tween_property(incoming,"modulate:a",1.0,0.14)
	changing = false

func fade_menu(opening: bool):
	if fade: fade.kill()
	if not animate:
		visible = opening
		return
	fade = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	if opening:
		if not visible: surface.modulate.a = 0
		show()
	fade.tween_property(surface,"modulate:a",1.0 if opening else 0.0,0.16).set_trans(Tween.TRANS_SINE)
	if not opening: fade.tween_callback(hide)

func open():
	saves.button.text = "Save game   •   %d" % (saves.active+1)
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	fade_menu(true)
	resume_button.grab_focus()

func resume():
	fade_menu(false)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	get_tree().paused = false

func _input(event):
	if get_parent().resort.phone.visible:
		if event.is_action_pressed("ui_cancel") and get_parent().resort.phone.tab>=0:
			get_viewport().set_input_as_handled()
			get_parent().resort.phone.page(-1)
			return
		if event.is_action_pressed("ui_cancel") or (event is InputEventKey and event.pressed and event.keycode==KEY_TAB):
			get_viewport().set_input_as_handled()
			get_parent().resort.phone.close()
		return
	if changing:
		get_viewport().set_input_as_handled()
		return
	if bag.visible and (event.is_action_pressed("ui_cancel") or event is InputEventKey and event.pressed and not event.echo and event.keycode==KEY_I):
		get_viewport().set_input_as_handled()
		close_inventory()
		return
	if controls.listening!="":
		get_viewport().set_input_as_handled()
		controls.bind_event(event)
		return
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		if saves.visible:
			saves.close()
		elif park_menu.visible:
			park_menu.close()
		elif garage.visible or confirmation.visible or maps.visible:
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
	god_toggle.text = "God Mode"
	god_toggle.toggled.connect(set_god_mode)
	var row := HBoxContainer.new()
	main.add_child(row)
	row.add_child(god_toggle)
	weather.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for preset in ["Auto","Off","Cloud","Rain","Storm","Snow"]:
		weather.add_item("Weather   /   "+preset)
	weather.tooltip_text = "Auto follows the park forecast. Off holds clear daylight. Your career forecast stays unchanged."
	weather.hide()
	row.add_child(weather)
	weather.item_selected.connect(func(_i): save_settings())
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
	secret_button.modulate.a = 1.0 if hovered else 0.0
	secret_button.focus_mode = Control.FOCUS_NONE

func open_puzzle():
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
	set_unlock(true)
	save_settings()
	set_god_mode(true)
	close_puzzle()

# Remember discovery on this device, never enable cheats on launch.
func set_unlock(unlocked: bool):
	god_unlocked = unlocked
	secret_button.visible = not unlocked
	god_toggle.visible = unlocked

func set_god_mode(enabled: bool):
	god_mode = enabled
	weather.visible = enabled
	hud_mode.set_item_text(1,"HUD    /    Speed only" if enabled else "HUD    /    Speed + objective")
	hud_mode.set_item_text(2,"HUD    /    Hidden" if enabled else "HUD    /    Objective only")
	god_toggle.set_pressed_no_signal(enabled)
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
	setup_garage()
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation",10)
	garage.add_child(actions)
	var back := button(actions,"Back",close_trail_menu)
	dismount_button = button(actions,"Back to building",stop_ride)
	spawn_button = button(actions,"Spawn and ride",start_ride)
	for action in [back,dismount_button,spawn_button]:
		action.size_flags_horizontal = Control.SIZE_EXPAND_FILL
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
	spawn_button.text = "Apply and ride" if bike_active else "Spawn and ride"
	presets.grab_focus()
	refresh_bike()

func close_trail_menu():
	maps.hide()
	reset_stage = 0
	confirmation.hide()
	garage.hide()
	main.show()
	resume_button.grab_focus()

func start_ride():
	bike_active = true
	save_settings()
	ride_requested.emit(presets.selected,bike_colours(),rider_choice.selected,size_choice.selected)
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

func setup_garage():
	garage.add_theme_constant_override("separation",9)
	for spec in BikeModel.BIKES: presets.add_item(spec.title)
	presets.custom_minimum_size.y = 40
	garage.add_child(presets)
	presets.item_selected.connect(select_bike)
	var fitting := HBoxContainer.new()
	fitting.add_theme_constant_override("separation",12)
	garage.add_child(fitting)
	for selector in [rider_choice,size_choice]:
		selector.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		selector.custom_minimum_size.y = 38
		fitting.add_child(selector)
	rider_choice.add_item("Male rider")
	rider_choice.add_item("Female rider")
	rider_choice.item_selected.connect(update_fit.unbind(1))
	size_choice.item_selected.connect(choose_size)
	garage.add_child(bike_info)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation",18)
	garage.add_child(row)
	var column := VBoxContainer.new()
	row.add_child(column)
	column.add_child(preview)
	var tip := Label.new()
	tip.text = "Drag to rotate    •    Double-click to reset"
	tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tip.modulate = Color("bfddcf")
	column.add_child(tip)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation",14)
	grid.add_theme_constant_override("v_separation",8)
	row.add_child(grid)
	for part in ["Frame","Accent","Rims","Helmet","Jersey"]:
		var label := Label.new()
		label.text = part
		grid.add_child(label)
		var picker := ColorPickerButton.new()
		picker.edit_alpha = false
		picker.custom_minimum_size = Vector2(115,42)
		picker.color_changed.connect(refresh_bike.unbind(1))
		grid.add_child(picker)
		pickers.append(picker)
	button(garage,"Restore preset colours",func(): select_bike(presets.selected))
	select_bike(0)

func bike_colours() -> Array:
	return pickers.map(func(picker): return picker.color)

func select_bike(index: int):
	var spec: Dictionary = BikeModel.BIKES[index]
	var colours := [spec.frame,spec.trim,"53575c",spec.trim,"274863"]
	for i in pickers.size(): pickers[i].color = Color(colours[i])
	var style := "Full suspension" if spec.shock else ("Hardtail" if spec.fork else "Rigid")
	if spec.get("assist",false): style += " + pedal assist"
	bike_info.text = "%s inch wheels    /    %s    /    %d mm front    /    %d mm rear" % [str(spec.wheel),style,roundi(spec.fork*1000),roundi(spec.shock*1000)]
	update_fit()

func update_fit():
	size_choice.clear()
	var mini := presets.selected==4
	for i in 3:
		var size_name: String = ["S","M","L"][i]
		var height: int = BikeModel.MINI_HEIGHTS[i] if mini else BikeModel.HEIGHTS[i]
		size_choice.add_item("%d cm    /    %s frame" % [height,("Mini " if mini else "")+size_name])
	size_choice.select(rider_sizes[rider_choice.selected])
	refresh_bike()

func choose_size(index: int):
	rider_sizes[rider_choice.selected] = index
	refresh_bike()

func refresh_bike():
	if garage.visible:
		preview.show_bike(presets.selected,bike_colours(),rider_choice.selected,size_choice.selected)
