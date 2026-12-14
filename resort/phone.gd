extends Control

const V = preload("res://resort/valley.gd")
const MINT := Color("8ae8c3")
const GOLD := Color("ffce83")
const PALE := Color("bcdbd3")
const TABS := ["Overview","Trails","Story","Facilities","Crew","Machinery","Workshop","Studio","Regions","Conditions","Blueprints"]
var club
var w:
	get: return club.world
var d: Dictionary:
	get: return club.d
var t: Dictionary:
	get: return club.trail
var tab := 0
var body: VBoxContainer
var scroll: ScrollContainer
var back_to_menu := false
var title: Label
var notice: Label
var buttons := []
var rental := false
var part := 0
var motion: Tween
var closing := false
var home_grid := GridContainer.new()
var apps := VBoxContainer.new()
var tagline := Label.new()
var status := Label.new()
const DEVICE := Vector2(1104,570)

func rounded(rect: Rect2, radius: int, fill: String):
	var style := StyleBoxFlat.new()
	style.bg_color = Color(fill)
	style.set_corner_radius_all(radius)
	draw_style_box(style,rect)

func _draw():
	rounded(Rect2(-6,7,1116,578),69,"00000050")
	rounded(Rect2(172,-4,82,12),6,"95aca9")
	rounded(Rect2(264,-4,82,12),6,"95aca9")
	rounded(Rect2(836,562,110,12),6,"7e9393")
	rounded(Rect2(0,0,1104,570),62,"99aeac")
	rounded(Rect2(3,3,1098,564),60,"364444")
	rounded(Rect2(6,6,1092,558),58,"080e13")
	rounded(Rect2(19,19,1066,532),46,"102e32" if tab>=0 else "205363")
	if tab<0:
		draw_circle(Vector2(887,144),77,Color("ffbf7b"),true,-1,true)
		for layer in 3:
			var ridge := PackedVector2Array([Vector2(19,412)])
			for j in 83:
				var x := 19+j*13
				var y := 229+layer*77+sin(0.018*x+layer)*29+sin(0.006*x+layer)*70+cos(j*5.4)*8
				ridge.append(Vector2(x,y))
			ridge.append_array([Vector2(1085,501),Vector2(19,501)])
			draw_colored_polygon(ridge,Color(["3a7980","1f5361","11333e"][layer]))
		rounded(Rect2(19,424,1066,127),46,"11333e")
	rounded(Rect2(26,221,23,128),12,"05090d")
	draw_circle(Vector2(37,246),6,Color("1a3640"))
	draw_circle(Vector2(36,245),2,Color("55828a"))
	for j in 4: rounded(Rect2(931+j*6,52-j*3,4,5+j*3),2,"bce5df")
	rounded(Rect2(970,43,31,14),4,"bce5df")
	rounded(Rect2(1002,47,3,6),1,"bce5df")
	rounded(Rect2(973,46,22,8),2,"257c67")
	rounded(Rect2(451,530,202,5),3,"deeee9")

func _ready():
	size = DEVICE
	pivot_offset = DEVICE*Vector2(0.75,0.94)
	add_child(status)
	status.position = Vector2(86,35)
	status.add_theme_font_size_override("font_size",18)
	status.modulate = PALE
	add_child(tagline)
	tagline.position = Vector2(85,68)
	tagline.add_theme_font_size_override("font_size",33)
	add_child(home_grid)
	home_grid.position = Vector2(75,147)
	home_grid.columns = 6
	home_grid.add_theme_constant_override("h_separation",9)
	home_grid.add_theme_constant_override("v_separation",41)
	for i in TABS.size()+1:
		var b := preload("res://resort/app_icon.gd").new()
		b.flat = true
		b.custom_minimum_size = Vector2(151,112)
		b.caption = TABS[i] if i<TABS.size() else "Put away"
		b.app = i
		b.mouse_default_cursor_shape = CURSOR_POINTING_HAND
		b.pressed.connect(page.bind(i) if i<TABS.size() else close)
		for state in ["normal","hover","pressed","focus"]: b.add_theme_stylebox_override(state,StyleBoxEmpty.new())
		home_grid.add_child(b)
		buttons.append(b)
	add_child(apps)
	apps.position = Vector2(79,70)
	apps.size = Vector2(943,385)
	apps.add_theme_constant_override("separation",10)
	var bar := row(apps)
	var home := button(bar,"‹   Apps",page.bind(-1))
	home.custom_minimum_size.x = 104
	home.size_flags_horizontal = SIZE_SHRINK_BEGIN
	title = label(bar,"",21,GOLD)
	title.size_flags_horizontal = SIZE_EXPAND_FILL
	var away := button(bar,"Put away    /    Tab",close)
	away.size_flags_horizontal = SIZE_SHRINK_END
	away.custom_minimum_size.x = 176
	scroll = ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(941,339)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	apps.add_child(scroll)
	body = VBoxContainer.new()
	body.size_flags_horizontal = SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation",10)
	scroll.add_child(body)
	notice = label(self,"",16,GOLD)
	notice.position = Vector2(87,469)
	notice.size = Vector2(929,52)
	notice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

func row(parent) -> HBoxContainer:
	var box := HBoxContainer.new()
	box.add_theme_constant_override("separation",12)
	parent.add_child(box)
	return box

func label(parent, text: String, size := 16, tint := Color.WHITE) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size",size)
	l.modulate = tint
	parent.add_child(l)
	return l

func paragraph(text: String, tint := PALE, size := 16):
	var l := label(body,text,size,tint)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

func heading(text: String):
	label(body,text,24,MINT)

func button(parent, text: String, callback: Callable, primary := false) -> Button:
	var b := Button.new()
	parent.add_child(b)
	b.text = text
	b.custom_minimum_size.y = 38
	b.size_flags_horizontal = SIZE_EXPAND_FILL
	b.add_theme_font_size_override("font_size",16)
	b.pressed.connect(callback)
	club.world.pause_menu.park_menu.paint(b,primary)
	return b

func card(parent, caption: String, value: String, tint := MINT):
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = SIZE_EXPAND_FILL
	var box := StyleBoxFlat.new()
	box.bg_color = Color("1b433d")
	box.set_content_margin_all(15)
	box.set_corner_radius_all(8)
	panel.add_theme_stylebox_override("panel",box)
	parent.add_child(panel)
	var col := VBoxContainer.new()
	panel.add_child(col)
	label(col,caption,14,PALE)
	label(col,value,23,tint)

func entry(name: String, caption: String, callback: Callable, selected := false) -> Button:
	var line := row(body)
	var l := label(line,name,16)
	l.size_flags_horizontal = SIZE_EXPAND_FILL
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var b := button(line,caption,callback,selected)
	b.size_flags_horizontal = SIZE_SHRINK_END
	b.custom_minimum_size.x = 183
	return b

func open():
	if visible: return
	back_to_menu = w.get_tree().paused
	if not back_to_menu: w.pause_menu.open()
	w.pause_menu.main.get_parent().hide()
	show()
	closing = false
	if w.park.allowed:
		d.stats.started = true
		club.c.dirty = true
	page(-1)
	buttons[0].grab_focus()
	var screen: Vector2 = w.pause_menu.surface.size
	var center := (screen-DEVICE)*0.5
	position = center
	scale = Vector2.ONE
	rotation = 0
	if w.pause_menu.animate:
		position += Vector2(210,screen.y)
		rotation = -0.39
		scale = Vector2.ONE*0.73
		motion = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS).set_parallel()
		motion.tween_property(self,"position",center,0.36).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
		motion.tween_property(self,"rotation",0.0,0.39).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		motion.tween_property(self,"scale",Vector2.ONE,0.35).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)

func close():
	if closing: return
	if not w.pause_menu.animate:
		finish_close()
		return
	closing = true
	if motion: motion.kill()
	motion = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS).set_parallel()
	motion.tween_property(self,"position",position+Vector2(210,780),0.23).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	motion.tween_property(self,"rotation",-0.32,0.23)
	motion.tween_property(self,"scale",Vector2.ONE*0.75,0.23)
	motion.chain().tween_callback(finish_close)

func finish_close():
	if motion and motion.is_running(): motion.kill()
	closing = false
	hide()
	w.pause_menu.main.get_parent().show()
	if not back_to_menu: w.pause_menu.resume()
	else: w.pause_menu.resume_button.grab_focus()

func go():
	back_to_menu = false
	finish_close()

func changed(action: Callable):
	var pos := scroll.scroll_vertical
	club.report = ""
	action.call()
	if not visible: return
	club.quest()
	club.c.dirty = true
	page(tab)
	scroll.set_deferred("scroll_vertical",pos)

func page(i: int):
	tab = i
	for n in body.get_children():
		body.remove_child(n)
		n.queue_free()
	scroll.scroll_vertical = 0
	queue_redraw()
	home_grid.visible = i<0
	tagline.visible = i<0
	apps.visible = i>=0
	var minutes := int(480+d.time*1.5)
	status.text = "%02d∶%02d      TRAILFORGE     /     %s    •    Day %d    •    $%d" % [minutes/60,minutes%60,V.NAMES[club.map].split("   ")[0],d.day,club.c.park.credits]
	tagline.text = "Park Life     /     "+(V.CHAPTERS[d.quest/5] if d.quest<40 else "Champions")
	title.text = TABS[i] if i>=0 else ""
	notice.text = club.report if club.report!="" else "Tab   Close phone      •      "+w.controls.label("Park")+"   Season & trail area      •      Esc   All apps"
	if i<0:
		if d.quest<40 and w.park.allowed:
			var goal: Array = V.QUESTS[d.quest]
			notice.text = "STORY    /    %s     •     %d of %d         |         Tab   Put away" % [goal[0],mini(club.stat(goal[1]),goal[2]),goal[2]]
		return
	if not w.park.allowed and i!=8:
		heading("Park management paused")
		paragraph("Leave God Mode and return to a career map to operate the park.")
		return
	if w.park.active or club.yard.machine or club.media.replaying or club.village.travelling>=0:
		heading("Finish your run or exit the vehicle first")
		paragraph("Press E to leave a machine. End a race from Bike park → Trail area.")
		return
	match i:
		0: overview()
		1: trails()
		2: story()
		3: facilities()
		4: crew()
		5: shed()
		6: workshop()
		7: studio()
		8: regions()
		9: conditions()
		10: club.blueprints.panel(self)

func overview():
	var banner := row(body)
	var view := preload("res://season_card.gd").new()
	view.custom_minimum_size = Vector2(300,137)
	view.chapter = mini(3,d.quest/10)
	banner.add_child(view)
	var info := VBoxContainer.new()
	banner.add_child(info)
	label(info,"TODAY    /    "+V.WEATHER[d.weather].to_upper(),16,GOLD)
	label(info,t.name+"    •    "+("Open" if t.open else "Closed"),21)
	label(info,"%d riders on the hill    /    %d followers" % [club.people.size(),club.stat("fans")],16,PALE)
	button(info,"Manage trail & tickets",page.bind(1),true)
	var cards := row(body)
	card(cards,"PASSES",str(d.today[0]))
	card(cards,"INCOME","$"+str(d.today[1]))
	card(cards,"SPENDING","$"+str(d.today[2]),GOLD)
	card(cards,"NET","$"+str(d.today[1]-d.today[2]))
	if d.quest<40:
		var goal: Array = V.QUESTS[d.quest]
		entry("%s    /    %s    %d of %d" % [V.CHAPTERS[d.quest/5],goal[0],club.stat(goal[1]),goal[2]],"Story",page.bind(2))
	heading("Rider reviews")
	if d.reviews.is_empty(): paragraph("Build two features inside gold, then open Trails and start selling tickets. Watch riders from the trailhead. Reviews arrive after their runs.")
	for text in d.reviews.slice(0,6): paragraph(text)
	if d.history.size():
		heading("Recent days")
		for day in d.history: paragraph("%d passes    •    $%d earned    •    $%d spent" % day)

func trails():
	var tabs := row(body)
	for i in 3: button(tabs,["Main trail","West plot","East plot"][i],changed.bind(club.choose.bind(i)),i==club.slot)
	paragraph("West and east plots open after Opening Day. Each plot gets its own build area and tickets. Use P → Trail area → Walk from start to get there.")
	var line := row(body)
	var name_field := LineEdit.new()
	name_field.text = t.name
	name_field.max_length = 19
	name_field.size_flags_horizontal = SIZE_EXPAND_FILL
	line.add_child(name_field)
	button(line,"Save name",changed.bind(rename.bind(name_field)))
	var grades := OptionButton.new()
	line.add_child(grades)
	for grade in V.GRADES: grades.add_item(grade)
	grades.select(t.grade)
	grades.item_selected.connect(set_grade)
	var price := SpinBox.new()
	price.min_value = 5
	price.max_value = 65
	price.prefix = "$"
	price.value = t.price
	price.value_changed.connect(set_price)
	line.add_child(price)
	var cards := row(body)
	card(cards,"RATING","%.1f / 5" % t.stars)
	card(cards,"PASSES",str(t.visits))
	card(cards,"CRASHES",str(t.crashes),GOLD)
	card(cards,"WEAR","%d%%" % roundi(t.wear*100),GOLD)
	var actions := row(body)
	button(actions,"Close gates" if t.open else "Open for visitors",changed.bind(club.toggle_open),true)
	button(actions,"Repair   $%d" % ceili(t.wear*70),changed.bind(club.repair))
	button(actions,"Promote   $45",changed.bind(promote))
	paragraph("Visitors pay the price above. Lower prices attract more people. Promotions speed up the next 15 sales. Edit with the gates closed to avoid crashes.")
	if t.axes.size():
		for i in 7:
			var r := row(body)
			label(r,club.AXES[i],15).custom_minimum_size.x = 140
			var meter := ProgressBar.new()
			meter.size_flags_horizontal = SIZE_EXPAND_FILL
			meter.value = t.axes[i]*100
			r.add_child(meter)

func rename(edit: LineEdit):
	var text := edit.text.strip_edges()
	if text=="": return
	t.name = text
	club.gain("named")
	club.refresh = true

func set_price(value: float):
	t.price = int(value)
	club.refresh = true
	club.c.dirty = true

func set_grade(i: int):
	t.grade = i
	club.refresh = true
	club.c.dirty = true

func promote():
	if club.pay(45):
		d.ad = 15
		club.gain("ads")
		club.note("The next 15 tickets are promoted.")

func story():
	var chapter := mini(7,int(d.quest/5))
	heading("%02d    /    %s" % [chapter+1,V.CHAPTERS[chapter]])
	paragraph(V.LETTERS[chapter],GOLD,18)
	for i in range(chapter*5,chapter*5+5):
		var g: Array = V.QUESTS[i]
		var line := row(body)
		label(line,"✓" if i<d.quest else ("▶" if i==d.quest else "○"),18,MINT).custom_minimum_size.x = 25
		label(line,g[0],17,MINT if i<=d.quest else PALE).size_flags_horizontal = SIZE_EXPAND_FILL
		label(line,"%d / %d" % [mini(club.stat(g[1]),g[2]),g[2]],16)
	if d.quest>=40: paragraph("Champions! All forty objectives are complete.",GOLD)
	elif d.quest==39: paragraph("Build a festival at The Final Summit. Build three different designs in gold there. Choose P → Trail area → World Championships and ride through all the gates.",GOLD)
	elif d.quest==20: paragraph("Use Trails → Repair on "+V.NAMES[d.storm_map]+".",GOLD)
	else: paragraph("Season events unlock land. Tour objectives reward you with extra cash. Earlier achievements count.")
	heading("Inbox")
	for letter in d.mail: paragraph(letter)

func facilities():
	heading("Build at "+V.NAMES[club.map])
	paragraph("Win Opening Day to unlock facilities. Find the village on the far left of the map, near the start gate.")
	for i in V.SHOPS.size():
		var item: Array = V.SHOPS[i]
		entry(item[0]+"    /    "+item[2],"Built" if club.site(i) else "$%d" % item[1],changed.bind(club.facility.bind(i))).disabled = club.site(i)
	if club.site(7): button(body,"Ride the chairlift",ride_lift,true)

func ride_lift():
	go()
	club.village.ride_lift()

func crew():
	heading("Staff roster")
	paragraph("Sign once. Wages come from each sale and cannot exceed that ticket’s income. A hired digger can finish an outline while you explore.")
	for i in V.STAFF.size():
		var item: Array = V.STAFF[i]
		entry("%s    /    %s    •    $%d per ticket" % [item[0],item[3],item[2]],"Hired" if club.worker(i) else "Hire   $%d" % item[1],changed.bind(club.hire.bind(i))).disabled = club.worker(i)
	if club.worker(0): button(body,"Assign digger to current outline    $28",changed.bind(club.yard.assign),true).disabled = not w.plan or club.yard.assignment!=null

# Kind, scale, width, height, length, crest, lip and pace.
const TIMBER := [
	["Skinny",0,55,65,40,200,0,100,1],
	["Ride-on bridge",24,90,68,220,150,0,100,1],
	["Whale tail",15,65,70,110,70,0,110,1],
	["Drop deck",11,90,85,110,95,0,80,1],
	["Left wall turn",3,170,80,150,125,0,100,1],
	["Right wall turn",4,170,80,150,125,0,100,1],
	["North shore step-up",6,80,72,95,85,0,115,1],
	["Pump bridge",12,90,74,70,120,0,105,1]]
func timber_recipe(i: int):
	var preset: Array = TIMBER[i]
	var p: Vector3 = w.eye.position-Vector3.BACK.rotated(Vector3.UP,w.eye.rotation.y)*5
	club.blueprints.preview([preset[1],p.x,p.z,w.eye.rotation.y]+preset.slice(2)+[1])

func shed():
	heading("Equipment shed")
	paragraph("Pick a machine to drive on foot. WASD drives, hold Dig to load and Deposit to unload at the yellow ring. E exits. Rentals last until morning. A new rental replaces the previous one.")
	var mode := row(body)
	button(mode,"Buy",choose_rental.bind(false),not rental)
	button(mode,"Rent for the day",choose_rental.bind(true),rental)
	for i in V.MACHINES.size():
		var item: Array = V.MACHINES[i]
		var have: bool = i in d.equipment or d.rental==i
		var price: int = ceili(item[1]*0.12) if rental else item[1]
		var caption := "Use" if have else ("Rent   " if rental else "Buy   ")+"$"+str(price)
		if i==2 and club.yard.vehicle==2: caption = "Put away"
		if i==7 and have and w.scoops.is_empty(): caption = "Use + load   $25"
		if i==8 and have: caption = "Deliver   $35"
		var b := entry(item[0]+"    /    "+item[3],caption,changed.bind(machine.bind(i,have)),have)
		b.disabled = (i==2 and w.axe_tier<0) or (have and w.bike.visible)

	heading("Timber plans")
	paragraph("Chop trees for logs, then open a preset on foot. Adjust the drone preview and check the cost before placing. Win Opening Day for timber and After School Jam for advanced designs.")
	for i in TIMBER.size():
		var locked: bool = w.level()==0 or TIMBER[i][1]>=club.c.DESIGN_COUNT[w.level()]
		var b := entry(TIMBER[i][0],"Locked" if locked else "Preview",timber_recipe.bind(i))
		b.disabled = locked or w.bike.visible or w.plan!=null

func choose_rental(value: bool):
	rental = value
	page(5)

func machine(i: int,have: bool):
	if not have: club.yard.purchase(i,rental)
	else:
		club.yard.use(i)
		if i!=8: go()

func workshop():
	heading("Bike workshop")
	entry("Damage    %d%%    /    Crashes affect rolling speed" % d.damage,"Repair   $%d" % (0 if club.site(5) else d.damage),changed.bind(service))
	paragraph("Upgrades carry across your fleet. Rear shocks only work on full suspension bikes.")
	var group := row(body)
	var parts := OptionButton.new()
	for name in V.PARTS: parts.add_item(name)
	parts.select(part)
	parts.item_selected.connect(choose_part)
	group.add_child(parts)
	label(group,V.EFFECT[part],16,PALE)
	var tier: int = d.parts.get(part,0)
	button(group,"Max tier" if tier>=3 else "Upgrade %d / 3   $%d" % [tier+1,150*(tier+1)],changed.bind(upgrade),true).disabled = tier>=3
	for item in [["Tyre pressure","psi",18,38],["Spring %","spring",75,130],["Rebound damping %","rebound",70,140]]:
		var line := row(body)
		label(line,item[0]).custom_minimum_size.x = 218
		var slider := HSlider.new()
		slider.size_flags_horizontal = SIZE_EXPAND_FILL
		slider.min_value = item[2]
		slider.max_value = item[3]
		slider.value = d[item[1]]
		line.add_child(slider)
		var readout := label(line,str(slider.value),16,GOLD)
		readout.custom_minimum_size.x = 60
		slider.value_changed.connect(tune.bind(item[1],readout))
	paragraph("Lower pressure gives more grip and rolling resistance. A higher spring rate supports harder landings. Increase damping to slow the suspension’s return.")

func tune(v: float,key: String,readout: Label):
	d[key] = int(v)
	readout.text = str(int(v))
	club.c.dirty = true

func choose_part(i: int):
	part = i
	page(6)

func upgrade():
	var tier: int = d.parts.get(part,0)
	if tier<3 and club.pay((tier+1)*150): d.parts[part] = tier+1

func service():
	if club.pay(0 if club.site(5) else d.damage): d.damage = 0

func studio():
	heading("Freestyle    /    %d followers" % club.stat("fans"))
	paragraph("In the air tap 1 Barspin, 2 No-hander, 3 Superman, 4 Can-can or 5 Tailwhip. Hold A/D for spins or W/S for flips. Complete each trick and land to bank points. Link jumps within five seconds for a multiplier.")
	var actions := row(body)
	button(actions,"Stop filming" if d.film else "Film my jumps",changed.bind(toggle_film),d.film)
	button(actions,"Set camera here",changed.bind(set_camera))
	button(actions,"Follow camera",changed.bind(clear_camera))
	paragraph("Save the last five jump replays. Posts stay in the game. Watch clips on the original map. Earn sponsorship at 50, 150 and 350 fans.")
	entry("Sponsor tier   %d / 3    •    Best trick   %d" % [d.sponsor,club.stat("high")],"Sign deal",changed.bind(sign_deal)).disabled = d.sponsor>=3
	for i in d.clips.size():
		var item: Dictionary = d.clips[i]
		var line := row(body)
		label(line,"%s   •   %d pts" % [item.title,item.points]).custom_minimum_size.x = 300
		button(line,"Replay",watch.bind(i)).disabled = item.map!=club.map
		button(line,"Posted" if item.posted else "Post",changed.bind(club.media.post.bind(i))).disabled = item.posted

func sign_deal():
	var need: int = [50,150,350][d.sponsor]
	if club.stat("fans")<need:
		club.report = "You need %d followers for this deal." % need
		return
	d.sponsor += 1
	club.gain("sponsors")
	club.earn(200*d.sponsor)
	club.note("Sponsor signed. Each new post now earns more per follower.")

func toggle_film():
	d.film = not d.film

func set_camera():
	d.camera[club.map] = w.get_viewport().get_camera_3d().global_position
	club.note("Camera set. Film a landing nearby.")

func clear_camera():
	d.camera.erase(club.map)
	club.note("Follow camera active.")

func watch(i: int):
	go()
	club.media.play_clip(i)

func regions():
	heading("World tour")
	paragraph("Win Last Chair to visit Redwood Valley. Finish one build at each new stop to unlock the next. Each has three plots and its own facilities.")
	for i in V.NAMES.size():
		if i in [3,4]: continue
		var name: String = V.NAMES[i]
		if i>=5: name += "    /    "+V.DETAILS[i-5]
		var unlocked: bool = w.pause_menu.god_mode or club.c.available(i)
		var b := entry(name,"Here" if i==club.map else ("Travel" if unlocked else "Locked"),travel.bind(i))
		b.disabled = not unlocked or i==club.map

func travel(i: int):
	go()
	w.switch_map(i)

func conditions():
	heading("Mountain conditions")
	paragraph("One park day lasts eight minutes of play. Rain reduces grip and speeds up trail wear. Drainage and a ranger protect your work. Disable either system here for a relaxed session.")
	for option in [["Dynamic weather & light","dynamic"],["Trail wear","wear"]]:
		entry(option[0],"On" if d[option[1]] else "Off",changed.bind(toggle.bind(option[1])),d[option[1]])
	for i in 4:
		var day: int = d.day+i
		var weather: int = d.weather if i==0 else [0,1,2,0,3,1,4][(day-1)%7]
		paragraph("Day %d    /    %s" % [day,V.WEATHER[weather] if d.dynamic else "Clear"],GOLD if i==0 else PALE)
	button(body,"Sleep until tomorrow    /    Ends rental",changed.bind(club.new_day))

func toggle(key: String):
	d[key] = not d[key]
