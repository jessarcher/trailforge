extends VBoxContainer

const MINT := Color("8ce9bd")
const GOLD := Color("ffd084")
const PALE := Color("c1d8ce")
const INK := Color("102c25")
const Season = preload("res://season.gd")
var selected_chapter := 0
const Equipment = preload("res://equipment.gd")
const TABS := ["Season","Trail office","Guest riders","Contracts","Shop"]
var park
var menu
var header: Label
var balance: Label
var body: VBoxContainer
var footer: Label
var tabs: Array[Button] = []

func setup(manager, pause):
	park = manager
	menu = pause
	custom_minimum_size.x = 840
	add_theme_constant_override("separation",13)
	var title := row(self)
	header = line(title,"BIKE PARK",24,GOLD)
	header.size_flags_horizontal = SIZE_EXPAND_FILL
	balance = line(title,"",18,MINT)
	var bar := row(self)
	for i in TABS.size():
		tabs.append(action(bar,TABS[i],page.bind(i)))
	body = VBoxContainer.new()
	body.custom_minimum_size.y = 352
	body.add_theme_constant_override("separation",8)
	add_child(body)
	footer = line(self,"",16,GOLD)
	footer.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	footer.custom_minimum_size.y = 42
	var bottom := row(self)
	action(bottom,"Back",close)

func row(parent) -> HBoxContainer:
	var box := HBoxContainer.new()
	parent.add_child(box)
	box.add_theme_constant_override("separation",12)
	return box

func line(parent, text: String, size := 16, tint := Color.WHITE) -> Label:
	var label := Label.new()
	label.text = text
	label.modulate = tint
	label.add_theme_font_size_override("font_size",size)
	parent.add_child(label)
	return label

func action(parent, caption: String, event: Callable, primary := false) -> Button:
	var button := Button.new()
	parent.add_child(button)
	button.text = caption
	button.size_flags_horizontal = SIZE_EXPAND_FILL
	button.custom_minimum_size.y = 43
	button.add_theme_font_size_override("font_size",17)
	button.pressed.connect(event)
	paint(button,primary)
	return button

func paint(button: Button, selected: bool):
	for state in ["normal","hover","pressed","disabled"]:
		var style := StyleBoxFlat.new()
		style.bg_color = MINT if selected else Color("254c41")
		if state=="hover" or state=="pressed": style.bg_color = GOLD
		if state=="disabled": style.bg_color = Color("1c3931")
		style.set_corner_radius_all(7)
		button.add_theme_stylebox_override(state,style)
	button.add_theme_color_override("font_color",INK if selected else Color.WHITE)
	button.add_theme_color_override("font_focus_color",INK if selected else Color.WHITE)
	button.add_theme_color_override("font_hover_color",INK)
	button.add_theme_color_override("font_pressed_color",INK)

func open():
	menu.main.hide()
	show()
	selected_chapter = park.result_card.get("chapter",menu.career.stage)
	var first := 1 if park.active else 0
	page(first)
	tabs[first].grab_focus()

func close():
	park.result_card = {}
	hide()
	menu.main.show()
	menu.resume_button.grab_focus()

func page(index: int):
	body.add_theme_constant_override("separation",8)
	for item in body.get_children():
		body.remove_child(item)
		item.queue_free()
	for i in tabs.size():
		paint(tabs[i],i==index)
		tabs[i].disabled = not park.allowed or (i==0 and park.active)
	header.text = "BIKE PARK    /    "+menu.MAPS[menu.current_map].split("   ")[0].to_upper()
	balance.text = "%s    •    %d/36     •     $%d" % [park.rank_title(),park.data.stamps.size(),park.data.credits]
	footer.text = park.message
	if not park.allowed:
		line(body,"Career paused",23,GOLD)
		line(body,"Turn off God Mode to run your park on a career map.",18,PALE)
		footer.text = "Your trails, earnings and upgrades are saved."
		return
	match index:
		0: season()
		1: office()
		2: visitors()
		3: contracts()
		4: store()

func paragraph(parent, copy: String, tint := PALE, font := 17) -> Label:
	var label := line(parent,copy,font,tint)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return label

func season():
	var stage: int = menu.career.stage
	var chapter := mini(3,selected_chapter)
	var top := row(body)
	var tour := VBoxContainer.new()
	top.add_child(tour)
	tour.add_theme_constant_override("separation",8)
	var poster := preload("res://season_card.gd").new()
	poster.custom_minimum_size = Vector2(300,137)
	poster.clip_contents = true
	poster.chapter = chapter
	tour.add_child(poster)
	for i in 4:
		var award: String = ["","Silver","Gold"][park.data.medals[i]]
		if award=="": award = "Open" if i<stage else ("Next" if i==stage else "Locked")
		var caption := "    0%d    %s    /    %s" % [i+1,Season.NAME[i],award]
		var item := action(tour,caption,view_chapter.bind(i),selected_chapter==i)
		item.alignment = HORIZONTAL_ALIGNMENT_LEFT
		item.add_theme_font_size_override("font_size",16)
		item.disabled = i>stage
	var details := VBoxContainer.new()
	top.add_child(details)
	details.custom_minimum_size.x = 505
	details.size_flags_horizontal = SIZE_EXPAND_FILL
	details.add_theme_constant_override("separation",8)
	if not park.result_card.is_empty():
		podium(details)
		return
	if selected_chapter==4:
		line(details,"THE LIFT IS OURS",25,GOLD)
		paragraph(details,Season.ENDING[3],Color.WHITE)
		line(details,"SANDBOX    /    %d of 36 contracts" % park.data.stamps.size(),19,MINT)
		paragraph(details,"Revisit an event on the left to chase gold or take on the Park Cup on each map.")
		action(details,"Keep riding",resume,true)
		footer.text = "Every map is open. The two secret courses still require God Mode."
		return
	line(details,"%s    •    %s" % [Season.HOST[chapter],Season.VENUE[chapter]],15,GOLD)
	paragraph(details,Season.STORY[chapter],Color.WHITE)
	for task in Season.requirements(park,chapter):
		var done: bool = task[2]>=task[3]
		var goal := row(details)
		line(goal,"✓" if done else "○",16,MINT if done else GOLD).custom_minimum_size.x = 18
		line(goal,task[1],16,MINT if done else PALE).size_flags_horizontal = SIZE_EXPAND_FILL
		line(goal,"%d / %d" % [task[2],task[3]],16,MINT if done else Color.WHITE)
	var task := Season.task(park,chapter)
	var hint: String = Season.TIP[chapter]
	if task[0]==Season.Task.HOST:
		hint = Season.RULE[chapter].replace("Jump",menu.controls.label("Jump"))
		if chapter==3: hint = "Beat %.2f s to qualify. Zoe’s time is %.2f s." % [Season.deadline(park.route),park.route.pro]
	elif task[0]==Season.Task.RECORD:
		hint = "Ride from here. Press %s on the ground to set the finish at %d m or more." % [menu.controls.label("Park"),Season.LENGTH[chapter]]
	elif task[0]==Season.Task.BUILD:
		hint = "%s opens the build menu. " % menu.controls.label("Drone")+hint
	paragraph(details,hint,PALE,15)
	var buttons := row(details)
	match task[0]:
		Season.Task.TRAVEL:
			action(buttons,"Travel to "+Season.VENUE[chapter],travel.bind(chapter),true)
		Season.Task.BUILD:
			action(buttons,"Back to the trail" if menu.bike_active else "Start building",resume,true)
			if not menu.bike_active: action(buttons,"Bike garage",garage)
		Season.Task.RECORD:
			if park.route.is_empty(): action(buttons,"Record from here",start.bind(park.Mode.RECORD,0),true)
			else: action(buttons,"Record a longer route",confirm,true)
			action(buttons,"Move to start",resume)
		Season.Task.GUEST:
			action(buttons,"Ride with "+["Mia","Kai","Zoe"][Season.RIDER[chapter]],start.bind(park.Mode.GUEST,Season.RIDER[chapter]),true)
			action(buttons,"Guest reports",page.bind(2))
		Season.Task.CONTRACT:
			action(buttons,"View contracts",page.bind(3),true)
			action(buttons,"Timed lap",start.bind(park.Mode.RACE,0))
		Season.Task.HOST:
			action(buttons,"Host "+Season.NAME[chapter],host.bind(chapter),true)
			action(buttons,"Practice lap",start.bind(park.Mode.RACE,0))
	if chapter==stage:
		footer.text = "Win    /    $%d   •   %s" % [Season.BONUS[chapter],Season.PRIZE[chapter]]
	else:
		footer.text = "Replay for gold    /    "+Season.GOLD[chapter]
	if park.message!="": footer.text += "\n"+park.message

func podium(details):
	var card: Dictionary = park.result_card
	var chapter: int = card.chapter
	var rating: String = ["Try again","Silver","Gold"][card.medal]
	line(details,"%s    /    %s" % [Season.NAME[chapter],rating],25,GOLD)
	line(details,"%.2f s    •    %s" % [card.time,card.stat],17,MINT)
	if card.medal==0:
		paragraph(details,Season.RULE[chapter].replace("Jump",menu.controls.label("Jump")),Color.WHITE)
		paragraph(details,Season.TIP[chapter])
	else:
		paragraph(details,Season.ENDING[chapter],Color.WHITE)
		if card.promoted: paragraph(details,"Unlocked    /    "+Season.PRIZE[chapter],MINT)
	if card.cash>0: line(details,"+$%d   •   Prize money and contracts" % card.cash,16,GOLD)
	var actions := row(details)
	action(actions,"Next chapter" if card.promoted and chapter<3 else "My park",view_chapter.bind(menu.career.stage),true)
	action(actions,"Race again",host.bind(chapter))
	action(actions,"Tool shop",page.bind(4))
	footer.text = "Gold challenge    /    "+Season.GOLD[chapter]+"\nYour best medal stays in this save slot."

func view_chapter(i: int):
	selected_chapter = i
	park.result_card = {}
	park.message = ""
	page(0)

func travel(i: int):
	close()
	menu.visit(Season.MAP[i])

func garage():
	hide()
	menu.open_garage()

func host(i: int):
	if park.begin(park.Mode.RACE,0,i): resume()
	else: footer.text = park.message

func office():
	var route: Dictionary = park.route
	var top := row(body)
	var preview := Control.new()
	preview.custom_minimum_size = Vector2(375,285)
	preview.draw.connect(draw_map.bind(preview))
	top.add_child(preview)
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation",10)
	stack.size_flags_horizontal = SIZE_EXPAND_FILL
	top.add_child(stack)
	line(stack,"YOUR TRAIL    /    %d OF 12 CONTRACTS" % park.count(),15,MINT)
	if park.active:
		line(stack,"Event in progress",22)
		line(stack,"Resume to continue, or end your run.",16,PALE)
		action(stack,"Resume",resume,true)
		action(stack,"End run",end)
		return
	if route.is_empty():
		line(stack,"Open your first trail",24)
		line(stack,"1    Face down the line you want to ride.\n2    Start recording and pedal at least 20 m.\n3    Press %s on the ground to mark the finish.\n\nThen invite riders or race your ghost." % menu.controls.label("Park"),17,PALE)
		action(stack,"Record from here",start.bind(park.Mode.RECORD,0),true)
		if footer.text=="": footer.text = "Start on foot or on your bike. Your chosen bike will be ready at the gate."
	else:
		line(stack,"%.0f m    •    %d gates" % [route.length,route.gates.size()],23)
		var record: float = route.get("best",route).result
		var pro := "%.2f s" % route.pro if route.has("pro") else "Awaiting test"
		line(stack,"Ghost   %.2f s      /      Pro   %s" % [record,pro],17,PALE)
		var toggle := CheckBox.new()
		toggle.text = "Show my fastest run"
		toggle.button_pressed = park.show_ghost
		toggle.toggled.connect(func(value): park.show_ghost = value)
		stack.add_child(toggle)
		action(stack,"Race from start",start.bind(park.Mode.RACE,0),true)
		action(stack,"Record new route here",confirm)
		if park.data.lift: action(stack,"Lift to start   /   "+menu.controls.label("Bike lift"),lift)
		if footer.text=="": footer.text = "Ride through the mint gates in order. Cross the gold finish on the ground."
	var next := "All contracts complete here!"
	for i in park.JOBS.size():
		if not park.has(i):
			next = "Next    /    "+park.JOBS[i][0]+"    •    "+objective(i)
			break
	line(body,next,16,MINT)

func confirm():
	for child in body.get_children(): child.hide()
	line(body,"Replace the recorded line?",22,GOLD)
	line(body,"Saving a new finish replaces this map’s gates, ghost and guest reports.\nYour builds, credits and contracts stay. Cancelling keeps the previous line.",17)
	action(body,"Start new recording",start.bind(park.Mode.RECORD,0),true)
	action(body,"Keep my route",page.bind(1))

func start(mode: int, profile: int):
	if park.begin(mode,profile): resume()
	else: footer.text = park.message

func resume():
	close()
	menu.resume()

func end():
	park.cancel()
	view_chapter(menu.career.stage)

func lift():
	park.lift()
	resume()

func visitors():
	line(body,"Open the trail to a guest",22)
	line(body,"Watch each rider try the line on your current terrain. Edit the trail and send them again.",16,PALE)
	for i in park.GUESTS.size():
		var slot := row(body)
		var key := "review"+str(i)
		var details := VBoxContainer.new()
		details.size_flags_horizontal = SIZE_EXPAND_FILL
		slot.add_child(details)
		line(details,"%s     •     %d km/h target" % [park.GUESTS[i],park.PACES[i]*3.6],18,MINT)
		var review: String = park.route.get(key,["Prefers smooth, gentle lines.","Likes flow and airtime.","Sets the time to beat in the Park Cup."][i])
		var label := line(details,review,16)
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.custom_minimum_size = Vector2(530,46)
		var watch := action(slot,"Watch ride",start.bind(park.Mode.GUEST,i))
		watch.disabled = park.active or park.route.is_empty()
		watch.custom_minimum_size.x = 150
		watch.size_flags_horizontal = SIZE_SHRINK_END
	if park.route.is_empty(): footer.text = "Record your route in Trail office first."
	elif park.active: footer.text = "Finish or end your current run first."

func objective(i: int) -> String:
	if i==7: return "Record a trail at least %d m long" % park.long_run
	return park.JOBS[i][1]

func contracts():
	body.add_theme_constant_override("separation",4)
	for i in park.JOBS.size():
		var job: Array = park.JOBS[i]
		var done: bool = park.has(i)
		var slot := row(body)
		var colour := MINT if done else Color.WHITE
		line(slot,("%02d   " % (i+1))+job[0],16,colour).custom_minimum_size.x = 212
		line(slot,objective(i),16,PALE).size_flags_horizontal = SIZE_EXPAND_FILL
		line(slot,"Done" if done else "$%d" % job[2],16,MINT if done else GOLD)
	footer.text = "Automatic rewards on this map   •   Long route ≥ %d m   •   Jump and trick contracts count in timed laps." % park.long_run

func store():
	var cards := row(body)
	for item in [Equipment.Item.SHOVEL,Equipment.Item.AXE]:
		var tier: int = park.data[Equipment.FIELDS[item]]
		var next := mini(tier+1,Equipment.NAMES.size()-1)
		var panel := PanelContainer.new()
		panel.size_flags_horizontal = SIZE_EXPAND_FILL
		var bg := StyleBoxFlat.new()
		bg.bg_color = Color("1b4038")
		bg.set_corner_radius_all(10)
		bg.set_content_margin_all(14)
		panel.add_theme_stylebox_override("panel",bg)
		cards.add_child(panel)
		var stack := VBoxContainer.new()
		stack.add_theme_constant_override("separation",6)
		panel.add_child(stack)
		var heading := row(stack)
		var badge := preload("res://tool_badge.gd").new()
		badge.custom_minimum_size = Vector2(66,64)
		badge.axe = item==Equipment.Item.AXE
		badge.tint = Equipment.TINT[next]
		heading.add_child(badge)
		var names := VBoxContainer.new()
		heading.add_child(names)
		line(names,"NEXT TOOL" if next!=tier else "MAX TIER",13,PALE)
		line(names,Equipment.name_for(item,next),23,Equipment.TINT[next])
		var levels := row(stack)
		for i in Equipment.NAMES.size():
			var strip := ColorRect.new()
			strip.size_flags_horizontal = SIZE_EXPAND_FILL
			strip.custom_minimum_size.y = 5
			strip.color = Equipment.TINT[i] if i<=tier else INK
			strip.tooltip_text = Equipment.NAMES[i]+"    /    "+Equipment.stats(item,i)
			levels.add_child(strip)
		line(stack,Equipment.stats(item,next),18,Color.WHITE)
		line(stack,"Now    /    "+Equipment.name_for(item,tier),15,Equipment.TINT[maxi(tier,0)])
		line(stack,Equipment.stats(item,tier),15,PALE)
		purchase(stack,item)
	var utilities := row(body)
	for item in [Equipment.Item.LIFT,Equipment.Item.BUCKET]:
		var stack := VBoxContainer.new()
		stack.size_flags_horizontal = SIZE_EXPAND_FILL
		utilities.add_child(stack)
		var lift_item: bool = item==Equipment.Item.LIFT
		line(stack,"Bike lift    /    Return to the start" if lift_item else "Power bucket    /    4× volume, fast digging",16,MINT)
		if not lift_item and park.data.bucket:
			var toggle := action(stack,"Bucket on" if park.data.power else "Bucket off",toggle_power,park.data.power)
			toggle.disabled = park.active
		else: purchase(stack,item)
	footer.text = "First ride on each new build    +$%d     •     Earn more from contracts and season events." % Equipment.FEE
	if park.active: footer.text = "Finish or end your current run to use the shop."
	elif "Paid $" in park.message: footer.text = park.message+"\n"+footer.text

func purchase(parent, item: int):
	var price := Equipment.price(park.data,item)
	var text := "Buy    $%d" % price
	if price==0: text = "Owned"
	elif item==Equipment.Item.AXE and menu.career.stage==0: text = "Win Opening Day    /    $%d" % price
	elif park.data.credits<price: text = "$%d    /    Need $%d more" % [price,price-park.data.credits]
	var button := action(parent,text,buy.bind(item),park.eligible(item))
	button.disabled = not park.eligible(item)
	button.add_theme_color_override("font_disabled_color",PALE)

func toggle_power():
	park.data.power = not park.data.power
	park.save()
	page(4)

func buy(i: int):
	park.buy(i)
	page(4)

func draw_map(box: Control):
	var r := Rect2(Vector2.ZERO,box.size)
	box.draw_rect(r,Color("0b201d"))
	var scale_factor: float = (r.size.y-26)/(2*park.world.EXTENT)
	var centre := r.get_center()
	for i in range(-6,7):
		var x := centre.x+i*28
		var y := centre.y+i*28
		box.draw_line(Vector2(x,0),Vector2(x,r.size.y),Color("18372e"))
		if y>0 and y<r.size.y: box.draw_line(Vector2(0,y),Vector2(r.size.x,y),Color("18372e"))
	var extent := (r.size.y-26)*0.5
	box.draw_rect(Rect2(centre-Vector2.ONE*extent,Vector2.ONE*extent*2),Color("31564b"),false,1)
	for i in park.world.timber.trunks.size():
		var tree = park.world.timber.trunks[i]
		if tree.visible and not park.world.timber.felled.has(i):
			var pt := centre+Vector2(tree.position.x,tree.position.z)*scale_factor
			if r.has_point(pt): box.draw_circle(pt,1.9,Color("32795b"))
	if not park.route.is_empty():
		var points := PackedVector2Array()
		for p in park.route.points: points.append(centre+Vector2(p.x,p.z)*scale_factor)
		box.draw_polyline(points,MINT,3,true)
		for id in park.route.gates: box.draw_circle(points[id],3,Color.WHITE)
		box.draw_circle(points[0],6,MINT)
		box.draw_circle(points[-1],6,GOLD)
	var actor = park.world.bike if park.world.bike.visible else park.world.eye
	var pos := centre+Vector2(actor.position.x,actor.position.z)*scale_factor
	var yaw: float = park.world.bike.yaw if park.world.bike.visible else park.world.eye.rotation.y
	var arrow := PackedVector2Array()
	for v in [Vector2(0,-11),Vector2(-7,8),Vector2(0,5),Vector2(7,8)]:
		arrow.append(pos+v.rotated(-yaw))
	box.draw_colored_polygon(arrow,Color.WHITE)
