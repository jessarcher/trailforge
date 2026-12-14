extends PanelContainer

var title := Label.new()
var detail := Label.new()
var count := Label.new()
var bar := ProgressBar.new()
var toast := Label.new()
var last := []
var fill := StyleBoxFlat.new()

func _ready():
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color("102b25f0")
	bg.set_corner_radius_all(10)
	bg.content_margin_left = 15
	bg.content_margin_right = 15
	bg.content_margin_top = 8
	bg.content_margin_bottom = 10
	add_theme_stylebox_override("panel",bg)
	var stack := VBoxContainer.new()
	add_child(stack)
	var row := HBoxContainer.new()
	stack.add_child(row)
	row.add_theme_constant_override("separation",16)
	for label in [title,detail,count]:
		row.add_child(label)
		label.add_theme_font_size_override("font_size",15)
	title.modulate = Color("ffd084")
	detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	count.modulate = Color("94e5b4")
	var track := StyleBoxFlat.new()
	track.bg_color = Color("39584b")
	for style in [track,fill]: style.set_corner_radius_all(4)
	bar.add_theme_stylebox_override("background",track)
	bar.add_theme_stylebox_override("fill",fill)
	bar.custom_minimum_size.y = 7
	bar.show_percentage = false
	stack.add_child(bar)
	toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast.modulate = Color("ffd084")
	toast.add_theme_font_size_override("font_size",16)
	stack.add_child(toast)
	toast.hide()

func refresh(world,screen: Vector2):
	var c = world.career
	var course = world.course
	var key := [world.map_id,screen]
	if course:
		key.append_array([course.sector,roundi(course.station),world.bike.visible])
	else:
		key.append_array([c.stage,c.built,c.ridden,c.serial,c.features.size(),world.bike.visible,c.pending.size(),c.park.stamps.size(),world.choosing,world.controls.keys["Park"],world.controls.keys["Drone"],world.pause_menu.god_mode,c.toast_time>0,c.toast])
	if c.stage==4 and c.club.quest<40 and c.club.stats.get("started",false):
		var target: Array = c.Valley.QUESTS[c.club.quest]
		key.append_array([c.club.quest,world.resort.stat(target[1])])
	if world.park.active: key.append_array([world.park.mode,world.park.countdown,world.park.elapsed])
	if last==key: return
	last = key
	var goal: Array
	if world.park.active:
		goal = world.park.goal()
	elif course:
		var section: Array = course.sections[course.sector]
		goal = [section[1].to_upper(),section[2]+"   •   R restart" if world.bike.visible else "Test track   •   Edits reset when you leave",roundi(course.station),roundi(course.finish_distance)]
	elif world.pause_menu.god_mode:
		goal = ["GOD MODE","All areas open  •  Career progress paused",1,1]
	else:
		goal = world.park.Season.hud(world.park)
		if c.stage==4 and c.club.quest<40 and c.club.stats.get("started",false):
			var task: Array = c.Valley.QUESTS[c.club.quest]
			goal = ["TOUR   %d/40" % (c.club.quest+1),task[0]+"    •    Tab   Story",mini(task[2],world.resort.stat(task[1])),task[2]]
	title.text = goal[0]
	detail.text = goal[1]
	count.text = "%d / %d" % [goal[2],goal[3]] if not world.pause_menu.god_mode else "∞"
	if course: count.text = "%d / %d m" % [goal[2],goal[3]]
	bar.max_value = goal[3]
	bar.value = goal[2]
	fill.bg_color = Color("f7bc68") if bar.value==bar.max_value else Color("75d5a4")
	toast.visible = not world.choosing and not course and c.toast_time>0
	toast.text = c.toast if toast.visible else ""
	custom_minimum_size.x = 530 if world.choosing else minf(670,screen.x-60)
	reset_size()
	position = Vector2(screen.x-size.x-18 if world.choosing else roundf((screen.x-size.x)/2),12)
