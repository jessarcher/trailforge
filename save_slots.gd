extends VBoxContainer

const COUNT := 5
const PERIOD := 120.0
const TITLES := ["Starter","Full clearing","Gumtree","Gravity","Sandbox"]
var active := 0
var versions := [0,0,0,0,0]
var unlocked := [false,false,false,false,false]
var summaries := ["","","","",""]
var elapsed := 0.0
var menu
var button: Button
var status: Label
var list: VBoxContainer
var question: VBoxContainer
var warning: Label
var restart_slot := -1
var prefix := "user://"
var indicator: Panel
var glow_time := 0.0
var halo := StyleBoxFlat.new()

func read(config: ConfigFile):
	active = clampi(config.get_value("games","active",0),0,COUNT-1)
	for i in COUNT:
		versions[i] = maxi(0,config.get_value("games","generation_%d" % i,0))
		summaries[i] = config.get_value("games","summary_%d" % i,"")
		var original: bool = i==0 and versions[i]==0
		unlocked[i] = config.get_value("secrets","god_mode_unlocked" if original else "slot_%d" % i,false)

func store(config: ConfigFile):
	for i in COUNT:
		config.set_value("games","generation_%d" % i,versions[i])
		config.set_value("games","summary_%d" % i,summaries[i])
		var original: bool = i==0 and versions[i]==0
		config.set_value("secrets","god_mode_unlocked" if original else "slot_%d" % i,unlocked[i])
	config.set_value("games","active",active)

func file(i: int, records := false) -> String:
	if i==0 and versions[i]==0:
		return prefix+("summit-bests.cfg" if records else "trailforge-v1.save")
	return prefix+"trailforge-%d-%d" % [i+1,versions[i]]+("-bests.cfg" if records else ".save")

# Fork the existing local profile once. Old builds keep their own files,
# including the settings that point at each slot generation.
func select_paths(game):
	if prefix=="user://" and game.pause_menu.settings_path=="user://view.cfg":
		var directory := "user://park-life/"
		var root := ProjectSettings.globalize_path(directory)
		if DirAccess.make_dir_recursive_absolute(root)!=OK:
			push_error("Could not create the Park Life save folder")
			game.career.path = ""
			game.pause_menu.save_enabled = false
			return
		if not FileAccess.file_exists(directory+"imported"):
			for name in DirAccess.get_files_at(prefix):
				if name in ["view.cfg","summit-bests.cfg"] or (name.begins_with("trailforge-") and name.get_extension() in ["cfg","save"]):
					if not FileAccess.file_exists(directory+name):
						if DirAccess.copy_absolute(ProjectSettings.globalize_path(prefix+name),root.path_join(name))!=OK:
							push_error("Could not copy "+name)
							game.career.path = ""
							game.pause_menu.save_enabled = false
							return
			var marker := FileAccess.open(directory+"imported",FileAccess.WRITE)
			if marker: marker.close()
		prefix = directory
		game.pause_menu.settings_path = directory+"view.cfg"
	var config := ConfigFile.new()
	if config.load(game.pause_menu.settings_path)==OK: read(config)
	game.career.path = file(active)
	game.jumps.path = file(active,true)

func setup(pause, save_button):
	menu = pause
	button = save_button
	button.pressed.connect(manual)
	custom_minimum_size.x = 760
	add_theme_constant_override("separation",14)
	var title := Label.new()
	title.text = "SAVES"
	title.modulate = Color("ffd084")
	title.add_theme_font_size_override("font_size",24)
	add_child(title)
	status = Label.new()
	add_child(status)
	list = VBoxContainer.new()
	list.add_theme_constant_override("separation",10)
	add_child(list)
	question = VBoxContainer.new()
	add_child(question)
	warning = Label.new()
	warning.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	question.add_child(warning)
	menu.button(question,"Cancel",open)
	menu.button(question,"Restart this slot",restart).modulate = Color("ffb294")
	menu.button(self,"Back",close)

func describe() -> String:
	var c = menu.career
	return "%s    •    %d ridden    •    %d/36 contracts    •    $%d" % [TITLES[c.stage],c.ridden,c.park.stamps.size(),c.park.credits]

func open():
	menu.main.hide()
	show()
	list.show()
	question.hide()
	restart_slot = -1
	status.text = "Playing Slot %d    •    Autosaves every 2 minutes and before switching games." % (active+1)
	for old in list.get_children():
		list.remove_child(old)
		old.queue_free()
	for i in COUNT:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation",9)
		list.add_child(row)
		var label := Label.new()
		var used := i==active or FileAccess.file_exists(file(i))
		var info := "Saved career" if summaries[i]=="" else str(summaries[i])
		if not used: info = "Empty"
		if i==active:
			info = describe()
			label.modulate = Color("91ebc5")
		label.text = "SLOT %d    /    %s" % [i+1,info]
		label.size_flags_horizontal = SIZE_EXPAND_FILL
		row.add_child(label)
		var pick: Button = menu.button(row,"Play" if used else "New game",switch_to.bind(i,false))
		pick.custom_minimum_size.x = 134
		if i==active:
			pick.text = "Playing"
			pick.disabled = true
		if used: menu.button(row,"Restart",confirm.bind(i))
	menu.resume_button.release_focus()

func close():
	hide()
	menu.main.show()
	menu.resume_button.grab_focus()

func confirm(i: int):
	restart_slot = i
	list.hide()
	question.show()
	warning.text = "Start Slot %d over?\n\nThis clears its trails, unlocks, God Mode discovery, jump records and park earnings. Other slots and your settings stay as they are. Choose New game in an empty slot to keep this career.\n" % (i+1)
	question.get_child(1).grab_focus()

func restart():
	if restart_slot>=0: switch_to(restart_slot,true)

func write_game(game) -> bool:
	var c = game.career
	if c.path=="": return false
	c.dirty = true
	c.save(game)
	if c.dirty: return false
	summaries[active] = describe()
	return true

func manual():
	if write_game(menu.get_parent()) and menu.save_settings()==OK:
		button.text = "Saved   •   Slot %d" % (active+1)
	else:
		button.text = "Save failed"

func setup_indicator(game):
	indicator = Panel.new()
	indicator.mouse_filter = Control.MOUSE_FILTER_IGNORE
	indicator.size = Vector2(48,48)
	halo.bg_color = Color("edc793")
	halo.set_corner_radius_all(10)
	halo.shadow_offset = Vector2.ZERO
	halo.set_border_width_all(2)
	halo.border_color = Color("fff2c4")
	indicator.add_theme_stylebox_override("panel",halo)
	var icon := TextureRect.new()
	icon.texture = preload("res://branding/icon.png")
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.size = Vector2(40,40)
	icon.position = Vector2(4,4)
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	indicator.add_child(icon)
	game.add_child(indicator)
	indicator.hide()

func tick(game,dt: float):
	if game.career.path=="": return
	glow_time = maxf(0,glow_time-dt)
	elapsed += dt
	if elapsed>=PERIOD:
		elapsed = fmod(elapsed,PERIOD)
		if write_game(game): glow_time = 3.0
	indicator.visible = glow_time>0
	if not indicator.visible: return
	var pulse := 0.5+0.5*cos(TAU*(glow_time-0.6)/1.5)
	halo.shadow_size = roundi(11+10*pulse)
	halo.shadow_color = Color(1,0.76,0.32,0.55+0.38*pulse)
	indicator.modulate.a = 0.75*smoothstep(0,0.2,3-glow_time)*smoothstep(0,0.55,glow_time)
	var bottom: float = game.get_viewport().get_visible_rect().size.y
	if game.hints.visible: bottom = game.hints.position.y
	indicator.position = Vector2(22,bottom-67)

# Each restart gets a new filename. Commit the new selection before
# retiring the old files, so a failed save never erases the active slot.
func switch_to(i: int, fresh: bool):
	var game = menu.get_parent()
	if not write_game(game) or menu.save_settings()!=OK:
		status.text = "Can't save this game. Check free space and try again."
		return
	var old_files := [file(i),file(i,true)]
	var previous := active
	var old_unlock: bool = unlocked[i]
	var old_summary: String = summaries[i]
	active = i
	if fresh:
		versions[i] += 1
		unlocked[i] = false
		summaries[i] = ""
	if menu.save_settings(false)!=OK:
		active = previous
		if fresh: versions[i] -= 1
		unlocked[i] = old_unlock
		summaries[i] = old_summary
		status.text = "Can't switch saves. Check available space."
		return
	menu.save_enabled = false
	game.ready_to_save = false
	get_tree().paused = false
	var scene := get_tree()
	if scene.reload_current_scene()==OK:
		if fresh:
			for path in old_files:
				if FileAccess.file_exists(path): DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
