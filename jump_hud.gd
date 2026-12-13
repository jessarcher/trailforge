extends PanelContainer

const HEADINGS := ["","DISTANCE","HEIGHT","AIRTIME"]
const GOLD := Color("ffd084")
const MINT := Color("91ebc5")
var path := "user://summit-bests.cfg"
var best := Vector3.ZERO
var last := Vector3.ZERO
var improved := Vector3i.ZERO
var show_time := 0.0
var save_failed := false
var cells: Array[Label] = []

func _ready():
	hide()
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var panel := StyleBoxFlat.new()
	panel.bg_color = Color("102b25f2")
	panel.set_corner_radius_all(9)
	panel.set_content_margin_all(12)
	add_theme_stylebox_override("panel",panel)
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation",14)
	grid.add_theme_constant_override("v_separation",4)
	add_child(grid)
	for i in 12:
		var label := Label.new()
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT if i%4==0 else HORIZONTAL_ALIGNMENT_RIGHT
		label.custom_minimum_size.x = 112 if i%4==0 else 88
		label.add_theme_font_size_override("font_size",19 if i>=4 and i<8 else 14)
		if i<4:
			label.modulate = GOLD
			label.text = HEADINGS[i]
		elif i>=8:
			label.modulate = MINT
		grid.add_child(label)
		cells.append(label)
	var config := ConfigFile.new()
	if path!="" and config.load(path)==OK:
		var saved = config.get_value("summit","bests",Vector3.ZERO)
		if saved is Vector3 and saved.is_finite(): best = saved.max(Vector3.ZERO)

func reset_attempt():
	last = Vector3.ZERO
	improved = Vector3i.ZERO
	show_time = 0
	hide()

func record(result: Vector3, summit: bool):
	last = result.snapped(Vector3.ONE*0.01)
	show_time = 5
	improved = Vector3i.ZERO
	if not summit: return
	for i in 3:
		if last[i]>best[i]+0.001:
			improved[i] = 1
			best[i] = last[i]
	if path!="" and (improved!=Vector3i.ZERO or save_failed):
		var config := ConfigFile.new()
		config.set_value("summit","bests",best)
		save_failed = config.save(path)!=OK

func display_metric(value: float, index: int) -> String:
	return ("%.2f s" if index==2 else "%.2f m") % value

func refresh(bike, summit: bool, full: bool, width: float, top: float, dt: float):
	show_time = maxf(0,show_time-dt)
	var flying: bool = bike.flight.z>=bike.MIN_FLIGHT
	visible = full and bike.visible and not bike.crashed and (summit or flying or show_time>0)
	if not visible: return
	var current: Vector3 = bike.flight if flying else last
	var celebrate := summit and not flying and show_time>0 and improved!=Vector3i.ZERO
	cells[0].text = "NEW BEST" if celebrate else ("SUMMIT" if summit else "JUMP")
	cells[4].text = "In air" if flying else "Last jump"
	for i in range(8,12): cells[i].visible = summit
	cells[8].text = "Unsaved best" if save_failed else "Personal best"
	for i in 3:
		cells[i+5].text = display_metric(current[i],i) if current.z>0 else "—"
		cells[i+5].modulate = GOLD if celebrate and improved[i] else Color.WHITE
		if summit: cells[i+9].text = display_metric(best[i],i) if best.z>0 else "—"
	reset_size()
	position = Vector2(width-size.x-20,top)
