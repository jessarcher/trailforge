extends VBoxContainer

const MINT := Color("8ce9bd")
const GOLD := Color("ffd084")
const PALE := Color("c1d8ce")
const INK := Color("102c25")
const Season = preload("res://season.gd")
var selected_chapter := 0
const Equipment = preload("res://equipment.gd")
const TABS := ["Season","Trail area","River’s tests","Contracts","Shop","How to play"]
var guide_step := 0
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
		5: how_to_play()

func how_to_play():
	var keys = menu.controls
	var chapter := mini(menu.career.stage,3)
	var topics := row(body)
	var names := ["1   Area","2   Build","3   Test & fix","4   Race","5   Tools"]
	for i in names.size():
		action(topics,names[i],read_step.bind(i),guide_step==i)
	var steps := [
		[
			["Find the area","Go to "+Season.VENUE[chapter]+". Look for the gold rectangle on the hillside. Open Trail area for a map or jump straight to the start on foot."],
			["Resize it","Open Trail area and move the Area size slider. The gold outline updates. Your builds stay put. Resizing resets the lap ghost and guest results."],
			["Follow the arrows","The green line joins your builds downhill, from START to FINISH. Keep turns gentle. Leave a clear run-in and space to land."],
			["Check progress","Season shows what counts. Open Trail area to check the dots. Gold builds count. Grey ones are outside or too close together."] ],
		[
			["Find the line","On the ground, press %s to get off the bike. Press %s on foot. Build inside the gold outline. Fly with WASD, hold right mouse to look." % [keys.label("Design"),keys.label("Drone")]],
			["Place a design","Start with 1–6, including Landing. Left-drag inside gold. Hold Q / E to turn freely. Enter places. Space centres 1.25 m apart downhill."],
			["Fill and finish","Hold %s to dig beside the trail. Use %s inside the outline. Repeat until green, then hold %s inside to pack. %s cancels." % [keys.label("Dig"),keys.label("Deposit"),keys.label("Design"),keys.label("Cancel plan")]],
			["Join a turn","In the build menu press J and click a finished dirt berm. T lines up another one. Or click a second touching build and press Enter to merge."],
			["Remove a build","Press 1 for the shovel, aim at a finished build and press %s. Hold %s to dig and level. Press %s to cancel or %s to undo." % [keys.label("Cancel plan"),keys.label("Dig"),keys.label("Cancel plan"),keys.label("Undo")]],
			["Mix it up","Use %d builds and %d different designs. Mix rollers with a Compact kicker. Space them 7 m apart at 75%% scale and 65%% height." % [Season.FEATURES[chapter],Season.STYLES[chapter]]] ],
		[
			["Send a rider","Open Season and start River’s test. Watch River follow the gates. They must catch air, land safely and reach the finish."],
			["No air","Place a Compact kicker on the green line after a straight run-in. Leave flat ground before the finish so the rider can land."],
			["Crash or missed gate","Check River’s tests for the distance. Lower the lip or clear a tree. Keep each build close to the green line to avoid sharp turns."],
			["Check again","Open Season and send River again after editing. Trail area marks counted builds in gold. Grey dots need moving or more space."] ],
		[
			["Earn contracts","Check Contracts for this map. Try a timed lap, ride without braking or test at another pace. Each contract pays once per map."],
			["Host the event","When every Season box is ticked, choose Host. A practice lap can earn contracts. Only the hosted event unlocks the next chapter."],
			["Ride the gates","%s pedals, %s and %s steer, %s brakes. Release %s to hop. Ride through every gate and finish on the ground." % [keys.label("Forward"),keys.label("Left"),keys.label("Right"),keys.label("Alt crouch"),keys.label("Jump")]],
			["Your event",Season.NAME[chapter]+"    /    "+Season.RULE[chapter].replace("Jump",keys.label("Jump"))+" Use Trail area to end a run."] ],
		[
			["Make money","Ride across a new build for $30 once. Finish contracts and win events for more. Open Shop to buy faster tools for this save."],
			["Harvest timber","Win Opening Day, then buy the wooden axe for $100. Press 2, aim at a tree and hold %s to chop. Check logs with I." % keys.label("Dig")],
			["Build with wood","Press 1 for the shovel, then %s. Tick the local timber type, like White gum. Press Enter when you have enough logs. Use %s to undo." % [keys.label("Drone"),keys.label("Undo")]],
			["Keep your work","Esc opens the garage, maps, saves and settings. Use Save game to save now. Autosaves run every two minutes."] ]
	]
	for step in steps[guide_step]:
		var section := row(body)
		line(section,step[0],16,GOLD).custom_minimum_size.x = 200
		paragraph(section,step[1],Color.WHITE,16).size_flags_horizontal = SIZE_EXPAND_FILL
	footer.text = "Return to Season for your next objective. Press "+keys.label("Park")+" while playing to reopen Bike park."

func read_step(i: int):
	guide_step = i
	page(5)

func back_to_building():
	resume()
	if menu.bike_active: park.world.stop_ride()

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
	details.add_theme_constant_override("separation",5)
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
		if chapter==3: hint = "Beat %.2f s to qualify. River’s pro time is %.2f s." % [Season.deadline(park.route),park.route.pro]
	elif task[0]==Season.Task.BUILD:
		hint = "Press %s on foot. Build inside gold. Try rollers and a Compact kicker. You can resize the outline in Trail area." % menu.controls.label("Drone")
	elif task[0]==Season.Task.VARIETY:
		hint = "Choose a different design. Resizing a build won’t add variety. Resize the gold outline in Trail area."
	elif task[0]==Season.Task.GUEST:
		hint = park.route.get("review"+str(Season.RIDER[chapter]),"Watch River ride your line. They need to land a jump before the finish. Edit the trail and retest if they miss.")
	elif task[0]==Season.Task.CONTRACT:
		hint = "Check Contracts. A timed lap, a brakeless run or a second pace can help."
	elif task[0]==Season.Task.TRAVEL:
		hint = "Travel to the new park. Your previous trails and tools are saved."
	paragraph(details,hint,PALE,15)
	var buttons := row(details)
	match task[0]:
		Season.Task.TRAVEL:
			action(buttons,"Travel to "+Season.VENUE[chapter],travel.bind(chapter),true)
		Season.Task.BUILD, Season.Task.VARIETY:
			action(buttons,"Get off and build" if menu.bike_active else "Start building",back_to_building,true)
			action(buttons,"Resize area",page.bind(1))
		Season.Task.GUEST:
			action(buttons,"Test with River",start.bind(park.Mode.GUEST,Season.RIDER[chapter]),true)
			action(buttons,"Improve trail",back_to_building)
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
	if park.message!="" and task[0]!=Season.Task.GUEST: footer.text += "\n"+park.message
	else: footer.text += "\nTab    /    Park phone    •    Open trails, sell tickets and follow the story."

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
	if park.ready_for(chapter): action(actions,"Race again",host.bind(chapter))
	else: action(actions,"Retest trail",view_chapter.bind(chapter))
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

func walk_to_start():
	resume()
	var world = park.world
	world.stop_ride(false)
	world.eye.position = park.route.points[0]
	world.feet = world.elevation(world.eye.position)
	world.eye.position.y = world.feet+world.view_height
	world.eye.rotation = Vector3(-0.35,0,0)
	world.grounded = true
	world.vertical_speed = 0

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
	line(stack,"WORLD TOUR    /    "+park.world.resort.trail.name if park.world.map_id>=5 else "YOUR TRAIL    /    %d OF 12 CONTRACTS" % park.count(),15,MINT)
	if park.active:
		line(stack,"Event in progress",22)
		line(stack,"Resume to continue, or end your run.",16,PALE)
		action(stack,"Resume",resume,true)
		action(stack,"End run",end)
		return
	var chapter: int = park.world.Valley.area_index(park.world.map_id,menu.career.stage)
	var label := line(stack,"",18,GOLD)
	var slider := HSlider.new()
	slider.min_value = 75
	slider.max_value = 125
	slider.step = 5
	slider.scrollable = false
	slider.custom_minimum_size.y = 30
	slider.value = menu.career.Check.percent(menu.career,park.world.map_id,chapter)
	stack.add_child(slider)
	var stats := line(stack,"",16,PALE)
	var update := func(value):
		park.resize_area(int(value))
		var area: Rect2 = park.route.area
		label.text = "Area size    %d%%    /    %.1f × %.0f m" % [value,area.size.x,area.size.y]
		stats.text = "%d builds    •    %d designs    •    %d gates" % [park.route.builds.size(),park.route.styles,park.route.gates.size()]
		preview.queue_redraw()
	slider.value_changed.connect(update)
	update.call(slider.value)
	action(stack,"Walk from start",walk_to_start,true)
	action(stack,"World Championships" if park.world.resort.finals() else "Timed lap",start.bind(park.Mode.RACE,0))
	var toggle := CheckBox.new()
	toggle.text = "Show my fastest run"
	toggle.button_pressed = park.show_ghost
	toggle.toggled.connect(func(value): park.show_ghost = value)
	stack.add_child(toggle)
	if park.data.lift: action(stack,"Lift to start   /   "+menu.controls.label("Bike lift"),lift)
	footer.text = "Drag Area size to resize the gold outline. Gold dots count. Grey dots are outside or too close.\nResizing keeps builds and earnings but resets this trail’s lap ghost and guest tests."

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
	var banner := row(body)
	var river := TextureRect.new()
	river.texture = preload("res://racing/river.svg")
	river.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	river.custom_minimum_size = Vector2(78,78)
	banner.add_child(river)
	var info := VBoxContainer.new()
	banner.add_child(info)
	line(info,"Test your trail with River",22)
	line(info,"Choose a pace. River needs to get air, land and finish.",16,PALE)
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
		watch.disabled = park.active or park.guest_requirement()!=""
		watch.custom_minimum_size.x = 150
		watch.size_flags_horizontal = SIZE_SHRINK_END
	if park.guest_requirement()!="": footer.text = park.guest_requirement()
	elif park.active: footer.text = "Finish or end your current run first."

func objective(i: int) -> String:
	if i==7: return "Pass a test with River on a trail at least %d m long" % park.long_run
	return park.JOBS[i][1]

func contracts():
	if park.world.map_id>=5:
		line(body,"World tour    /    Tab → Story",22,MINT)
		paragraph(body,"Build and open a trail at each stop. The original 36 contracts stay with the first three parks.")
		return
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

var clearing_tools := false

func choose_tools(clearing: bool):
	clearing_tools = clearing
	page(4)

func store():
	var selector := row(body)
	action(selector,"Shovel   /   Axe",choose_tools.bind(false),not clearing_tools).custom_minimum_size.y = 34
	action(selector,"Grass cutter   /   Pickaxe",choose_tools.bind(true),clearing_tools).custom_minimum_size.y = 34
	var cards := row(body)
	var items := [Equipment.Item.CUTTER,Equipment.Item.PICK] if clearing_tools else [Equipment.Item.SHOVEL,Equipment.Item.AXE]
	for item in items:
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
		badge.item = item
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
	if clearing_tools: footer.text = "On foot   /   3   Grass cutter     •     4   Pickaxe     •     Hold %s to use     •     1   Shovel" % menu.controls.label("Dig")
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
		var area: Rect2 = park.route.area
		box.draw_rect(Rect2(centre+area.position*scale_factor,area.size*scale_factor),GOLD,false,2)
		var points := PackedVector2Array()
		for p in park.route.points: points.append(centre+Vector2(p.x,p.z)*scale_factor)
		box.draw_polyline(points,MINT,3,true)
		for id in park.route.gates: box.draw_circle(points[id],3,Color.WHITE)
		box.draw_circle(points[0],6,MINT)
		box.draw_circle(points[-1],6,GOLD)
		for id in menu.career.features:
			var f: Dictionary = menu.career.features[id]
			if f.map!=park.world.map_id: continue
			var pos2 := centre+Vector2(f.center.x,f.center.z)*scale_factor
			var counted: bool = id in park.route.get("builds",[])
			box.draw_circle(pos2,4,GOLD if counted else Color("929d99"))
	var actor = park.world.bike if park.world.bike.visible else park.world.eye
	var pos := centre+Vector2(actor.position.x,actor.position.z)*scale_factor
	var yaw: float = park.world.bike.yaw if park.world.bike.visible else park.world.eye.rotation.y
	var arrow := PackedVector2Array()
	for v in [Vector2(0,-11),Vector2(-7,8),Vector2(0,5),Vector2(7,8)]:
		arrow.append(pos+v.rotated(-yaw))
	box.draw_colored_polygon(arrow,Color.WHITE)
