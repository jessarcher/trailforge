extends Control

const Item = preload("res://equipment.gd").Item
var item := Item.SHOVEL
var tint := Color.WHITE

func _draw():
	var ink := Color("102c25")
	draw_circle(Vector2(33,32),31,ink,true,-1,true)
	draw_set_transform(Vector2(34,32),0.72)
	draw_line(Vector2(0,24),Vector2(0,-15),Color("d69b63"),5,true)
	draw_line(Vector2(0,24),Vector2(0,14),tint,6,true)
	if item==Item.CUTTER:
		draw_arc(Vector2(0,-16),17,0,TAU,40,tint,4,true)
		draw_line(Vector2(-22,-16),Vector2(22,-16),tint,4,true)
		draw_circle(Vector2(0,-16),6,tint)
	elif item==Item.PICK:
		draw_colored_polygon(PackedVector2Array([Vector2(-24,-8),Vector2(-14,-20),Vector2(0,-23),Vector2(23,-20),Vector2(23,-12),Vector2(0,-14),Vector2(-12,-14)]),tint)
		draw_line(Vector2(23,-20),Vector2(23,-12),tint.lightened(0.6),3,true)
	elif item==Item.AXE:
		draw_colored_polygon(PackedVector2Array([Vector2(-7,-21),Vector2(7,-18),Vector2(17,-21),Vector2(20,0),Vector2(6,-8),Vector2(-7,-9)]),tint)
		draw_line(Vector2(17,-21),Vector2(20,0),tint.lightened(0.6),3,true)
	else:
		draw_colored_polygon(PackedVector2Array([Vector2(-12,-6),Vector2(-10,-20),Vector2(0,-26),Vector2(10,-20),Vector2(12,-6)]),tint)
		draw_line(Vector2(0,-5),Vector2(0,-17),tint.darkened(0.24),4,true)
		draw_line(Vector2(-6,24),Vector2(6,24),tint,4,true)
