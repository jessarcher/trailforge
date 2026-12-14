extends VBoxContainer

# Positive codes are keyboard keys. Negative codes denote mouse buttons.
const DEFAULTS = {
	"Forward": KEY_W, "Back": KEY_S, "Left": KEY_A, "Right": KEY_D,
	"Jump": KEY_SPACE, "Sprint": KEY_SHIFT, "Crouch": KEY_CTRL, "Alt crouch": KEY_C,
	"Dig": -MOUSE_BUTTON_LEFT, "Deposit": -MOUSE_BUTTON_RIGHT,
	"Design": KEY_E, "Drone": KEY_B, "Smooth": KEY_F, "Undo": KEY_Z, "Cancel plan": KEY_X,
	"Larger brush": -MOUSE_BUTTON_WHEEL_UP, "Smaller brush": -MOUSE_BUTTON_WHEEL_DOWN, "Noclip": KEY_L,
	"Park": KEY_P, "Bike lift": KEY_R
}
const MOUSE_NAMES = ["","Left mouse","Right mouse","Middle","Wheel up","Wheel down","Wheel left","Wheel right","Mouse 4","Mouse 5"]
var keys := DEFAULTS.duplicate()
var buttons := {}
var toggles := {}
var latched := {"Crouch":false,"Sprint":false}
var listening := ""
var hint := Label.new()

func setup(config: ConfigFile, on_back: Callable):
	add_theme_constant_override("separation",10)
	var title := Label.new()
	title.text = "CONTROLS"
	title.add_theme_font_size_override("font_size",24)
	title.modulate = Color("ffd781")
	add_child(title)
	var row := HBoxContainer.new()
	add_child(row)
	for action in latched:
		var toggle := CheckButton.new()
		toggle.text = "Toggle "+action
		toggle.button_pressed = config.get_value("toggle",action,false)
		toggle.toggled.connect(clear_latches.unbind(1))
		row.add_child(toggle)
		toggles[action] = toggle
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation",12)
	grid.add_theme_constant_override("v_separation",8)
	add_child(grid)
	for action in DEFAULTS:
		keys[action] = config.get_value("keys",action,DEFAULTS[action])
		# Older saves may already use these shortcuts. Pick an unused key for the new shortcut.
		if action in ["Drone","Noclip","Park","Bike lift"] and not config.has_section_key("keys",action):
			var used := []
			for other in DEFAULTS:
				if other!=action: used.append(keys[other] if buttons.has(other) else config.get_value("keys",other,DEFAULTS[other]))
			for code in [DEFAULTS[action]]+range(KEY_B,KEY_Z+1):
				if not used.has(code):
					keys[action] = code
					break
		var caption := Label.new()
		caption.text = "Cancel / remove" if action=="Cancel plan" else action
		caption.custom_minimum_size.x = 120
		grid.add_child(caption)
		var b := Button.new()
		b.custom_minimum_size = Vector2(155,36)
		b.pressed.connect(begin.bind(action))
		grid.add_child(b)
		buttons[action] = b
	add_child(hint)
	var bottom := HBoxContainer.new()
	add_child(bottom)
	for caption in ["Reset controls","Back"]:
		var b := Button.new()
		b.text = caption
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size.y = 40
		b.pressed.connect(reset if caption=="Reset controls" else on_back)
		bottom.add_child(b)
	refresh()

func store(config: ConfigFile):
	for action in keys:
		config.set_value("keys",action,keys[action])
	for action in toggles:
		config.set_value("toggle",action,toggles[action].button_pressed)

func clear_latches():
	for action in latched:
		latched[action] = false

func reset():
	keys = DEFAULTS.duplicate()
	for action in toggles:
		toggles[action].button_pressed = false
	refresh()

func label(action: String) -> String:
	var code: int = keys[action]
	return OS.get_keycode_string(code) if code>0 else MOUSE_NAMES[-code]

func refresh():
	listening = ""
	for action in keys:
		buttons[action].text = label(action)
	hint.text = "Pick a binding. Choosing an occupied key swaps the bindings."

func begin(action: String):
	listening = action
	buttons[action].text = "Press a key…"
	hint.text = "Press a key or mouse button. Escape cancels."

func code_for(event) -> int:
	if event is InputEventKey and event.pressed and not event.echo:
		return event.keycode
	if event is InputEventMouseButton and event.pressed:
		return -event.button_index
	return 0

func bind_event(event):
	var code := code_for(event)
	if code==0: return
	if code==KEY_ESCAPE:
		refresh()
		return
	var other = keys.find_key(code)
	# Wheel ticks have no held state. Keep them on single-press actions.
	var single := ["Noclip","Drone","Park","Bike lift","Jump","Undo","Cancel plan","Larger brush","Smaller brush"]
	if (-code in [4,5,6,7] and listening not in single) or (other!=null and -keys[listening] in [4,5,6,7] and other not in single):
		hint.text = "Use a key or a regular mouse button for a held action."
		return
	if other!=null:
		keys[other] = keys[listening]
	keys[listening] = code
	clear_latches()
	refresh()

func pressed(event,action: String) -> bool:
	return code_for(event)==keys[action]

func released(event,action: String) -> bool:
	if event is InputEventKey and not event.pressed:
		return event.keycode==keys[action]
	if event is InputEventMouseButton and not event.pressed:
		return -event.button_index==keys[action]
	return false

func held(action: String) -> bool:
	var code: int = keys[action]
	return Input.is_key_pressed(code) if code>0 else Input.is_mouse_button_pressed(-code)

func handle_toggle(event):
	for action in toggles:
		if pressed(event,action) or (action=="Crouch" and pressed(event,"Alt crouch")):
			if toggles[action].button_pressed:
				latched[action] = not latched[action]
			if latched[action] or not toggles[action].button_pressed:
				latched["Sprint" if action=="Crouch" else "Crouch"] = false

func active(action: String) -> bool:
	if toggles[action].button_pressed:
		return latched[action]
	return held(action) or (action=="Crouch" and held("Alt crouch"))
