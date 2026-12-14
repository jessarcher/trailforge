extends Button

const COLORS := ["62e8b5","ffb46c","ffe291","7ed3ed","ee957b","e9c256","ada5ff","ff93b4","74e2df","c2dffc","baeba2","fcf2dc"]
var app := 0
var caption := ""
const INK := Color("102a32")

func line(a: Vector2,b: Vector2):
	draw_line(a,b,INK,4,true)

func ring(at: Vector2,r: float):
	draw_circle(at,r,INK,false,4,true)

func _draw():
	var active := is_hovered() or has_focus()
	var at := Vector2(size.x*0.5,44-(4 if active else 0))
	var tile := StyleBoxFlat.new()
	tile.set_corner_radius_all(22)
	tile.bg_color = Color(COLORS[app])
	tile.shadow_color = Color("01162066")
	tile.shadow_size = 6
	tile.shadow_offset = Vector2(0,4)
	if active:
		tile.set_border_width_all(3)
		tile.border_color = Color.WHITE
	draw_style_box(tile,Rect2(at-Vector2.ONE*38,Vector2.ONE*76))
	draw_string(ThemeDB.fallback_font,Vector2(0,106),caption,HORIZONTAL_ALIGNMENT_CENTER,size.x,17,Color.WHITE)
	draw_set_transform(at)
	match app:
		0:
			for i in 3: draw_rect(Rect2(-18+i*14,8-10*i,8,12+10*i),INK)
		1:
			line(Vector2(0,-22),Vector2(0,22))
			for i in [-1,1]:
				draw_colored_polygon(PackedVector2Array([Vector2(-14*i,i*10-6),Vector2(14*i,i*10-6),Vector2(21*i,i*10),Vector2(14*i,i*10+6),Vector2(-14*i,i*10+6)]),INK)
		2:
			draw_rect(Rect2(-19,-14,38,29),INK,false,4)
			for s in [-1,1]: line(Vector2(s*19,-12),Vector2(0,2))
		3:
			for s in [-1,1]:
				line(Vector2(s*22,0),Vector2(0,-19))
				line(Vector2(s*15,-5),Vector2(s*15,17))
				line(Vector2(s*16,17),Vector2(0,17))
			draw_rect(Rect2(-5,2,10,15),INK)
		4:
			for s in [-1,1]:
				ring(Vector2(s*10,-10),6)
				draw_arc(Vector2(s*10,14),10,PI,TAU,20,INK,4,true)
		5:
			ring(Vector2(-10,11),7)
			ring(Vector2(13,11),5)
			line(Vector2(-20,2),Vector2(19,2))
			draw_rect(Rect2(-15,-15,18,17),INK,false,4)
			line(Vector2(3,-6),Vector2(17,0))
		6:
			for i in 3:
				var y := -14+i*14
				line(Vector2(-20,y),Vector2(20,y))
				draw_circle(Vector2(-10+i*10,y),6,INK,true,-1,true)
		7:
			draw_rect(Rect2(-21,-13,42,30),INK,false,4)
			draw_rect(Rect2(-10,-18,19,6),INK)
			ring(Vector2(0,2),9)
		8:
			for i in [-1,1]:
				var p := Vector2(9*i,-16+4*i)
				for j in [-1,1]: line(p,p+Vector2(14*j,31-4*i))
			line(Vector2(-22,15),Vector2(22,15))
		9:
			ring(Vector2.ZERO,10)
			for i in 8:
				var dir := Vector2.from_angle(TAU*i/8)
				line(dir*15,dir*23)
		10:
			for y in [-5,4,13]:
				line(Vector2(-21,y),Vector2(0,y+9))
				line(Vector2(0,y+9),Vector2(21,y))
			line(Vector2(-21,-5),Vector2(0,-15))
			line(Vector2(21,-5),Vector2(0,-15))
		11:
			draw_rect(Rect2(-19,-17,22,34),INK,false,4)
			line(Vector2(-5,0),Vector2(23,0))
			for i in [-1,1]: line(Vector2(13,10*i),Vector2(23,0))
