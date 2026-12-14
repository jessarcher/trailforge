extends Control

# Screen-printed skyline for the club's summer race programme.
const NIGHT := Color("102e30")
const PALETTE := [
	["8acdc4","ffedaa","6aa299","30675d"],
	["f4b077","ffedbc","c07054","7c4742"],
	["f6ce75","fff2bf","a39d66","4f7355"],
	["8586bb","ffe1b0","646496","354466"]]
var chapter := 0

func peak(points: Array, colour: Color):
	draw_colored_polygon(PackedVector2Array(points),colour)

func _draw():
	var palette: Array = PALETTE[chapter]
	draw_rect(Rect2(Vector2.ZERO,size),Color(palette[0]))
	draw_circle(Vector2(222,49),31,Color(palette[1]),true,-1,true)
	peak([Vector2(0,70),Vector2(69,30),Vector2(113,60),Vector2(167,38),Vector2(213,77),
		Vector2(299,35),Vector2(299,135),Vector2(0,135)],Color(palette[2]))
	peak([Vector2(0,72),Vector2(77,96),Vector2(131,80),Vector2(147,84),Vector2(213,65),
		Vector2(299,85),Vector2(299,135),Vector2(0,135)],Color(palette[3]))
	for i in 23:
		var x := i*14.0
		var y := 104+13*sin(x/53)
		var h := 15+18*absf(cos(i*2.9))
		peak([Vector2(x-11,y+5),Vector2(x,y-h),Vector2(x+11,y+5)],NIGHT)
		draw_rect(Rect2(x-8,y+4,16,40),NIGHT)
	draw_line(Vector2(0,12),Vector2(300,57),NIGHT,2,true)
	for x in [44,145,246]:
		var top := Vector2(x,12+0.15*x)
		draw_line(top,top+Vector2(-2,24),NIGHT,3,true)
		draw_line(top+Vector2(-2,22),top+Vector2(-11,27),NIGHT,2,true)
		draw_line(top+Vector2(-2,22),top+Vector2(9,27),NIGHT,2,true)
		draw_rect(Rect2(top+Vector2(-13,26),Vector2(25,12)),NIGHT)
		draw_line(top+Vector2(-13,42),top+Vector2(13,42),NIGHT,4,true)
		for side in [-11,11]:
			draw_line(top+Vector2(side,32),top+Vector2(side,42),NIGHT,2,true)
	draw_rect(Rect2(0,113,300,24),NIGHT)
	if chapter==0:
		draw_texture_rect(preload("res://racing/river.svg"),Rect2(190,8,98,98),false)
	draw_string(ThemeDB.fallback_font,Vector2(15,129),"LAST CHAIR     /     SUMMER SERIES",HORIZONTAL_ALIGNMENT_LEFT,-1,14,Color("ffe2a7"))
