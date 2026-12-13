extends VBoxContainer

const MINT := Color("8ce9bd")
const GOLD := Color("ffd084")
const PALE := Color("c1d8ce")
const INK := Color("102c25")
const TABS := ["Trail office","Guest riders","Contracts","Upgrades"]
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
	page(0)
	tabs[0].grab_focus()

func close():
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
		tabs[i].disabled = not park.allowed
	header.text = "BIKE PARK    /    "+menu.MAPS[menu.current_map].split("   ")[0].to_upper()
	balance.text = "%s    •    %d/36     •     $%d" % [park.rank_title(),park.data.stamps.size(),park.data.credits]
	footer.text = park.message
	if not park.allowed:
		line(body,"Career paused",23,GOLD)
		line(body,"Turn off God Mode to run your park on a career map.",18,PALE)
		footer.text = "Your trails, earnings and upgrades are saved."
		return
	match index:
		0: office()
		1: visitors()
		2: contracts()
		3: store()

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
	action(body,"Keep my route",page.bind(0))

func start(mode: int, profile: int):
	if park.begin(mode,profile): resume()
	else: footer.text = park.message

func resume():
	close()
	menu.resume()

func end():
	park.cancel()
	page(0)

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
	for i in park.SHOP.size():
		var item: Array = park.SHOP[i]
		var slot := row(body)
		var details := VBoxContainer.new()
		slot.add_child(details)
		details.custom_minimum_size = Vector2(550,67)
		line(details,item[0],19,MINT)
		line(details,item[1],16,PALE)
		if i==0 and park.owned(0):
			action(slot,"Bucket on" if park.data.power else "Bucket off",toggle_power,park.data.power)
		else:
			var purchase := action(slot,"Owned" if park.owned(i) else "Buy    $%d" % item[2],buy.bind(i))
			purchase.disabled = not park.eligible(i)
	if footer.text=="": footer.text = "Leases open the next map early. You can still unlock maps by building and riding."
	if park.active: footer.text = "Finish or end your current run before buying an upgrade."

func toggle_power():
	park.data.power = not park.data.power
	park.save()
	page(3)

func buy(i: int):
	park.buy(i)
	page(3)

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
