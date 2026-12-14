@abstract
extends Node3D

@abstract func locate(pos: Vector3) -> Vector2
@abstract func line(s: float) -> Vector3
@abstract func shape(world)
@abstract func build(world)
@abstract func decorate(world)

const Plan = preload("res://jump_plan.gd")
var built_heights := PackedFloat32Array()
var surface := PackedByteArray()
var deck := {}
var sector := 0
var station := 0.0

var start_yaw := 0.0
var sections: Array
var finish_distance: float

func snapshot(world):
	built_heights = world.heights.duplicate()
	surface = world.packed.duplicate()
	deck = world.planks.duplicate()

func update_station(pos: Vector3):
	station = clampf(locate(pos).x,0,finish_distance)
	sector = 0
	while sector+1<sections.size() and station>=sections[sector+1][0]: sector+=1

func on_route(id: int, tiles: int) -> bool:
	var center := Vector3((id%tiles+0.5-tiles*0.5)*8,0,(floori(float(id)/tiles)+0.5-tiles*0.5)*8)
	return absf(locate(center).y)<11

const INK := Color("14282d")
const GOLD := Color("ffb425")
const WHITE := Color("f9f3df")
var signage := MultiMesh.new()
var markers: Array[Transform3D] = []
var colors := PackedColorArray()

func beam(a: Vector3, b: Vector3, thickness: float, color: Color, depth := 0.0):
	var along := (b-a).normalized()
	var ref := Vector3.UP if absf(along.y)<0.99 else Vector3.FORWARD
	var side := along.cross(ref).normalized()
	var shape := Basis(along*(a.distance_to(b)),side.cross(along)*thickness,side*(depth if depth>0 else thickness))
	markers.append(Transform3D(shape,(a+b)*0.5))
	colors.append(color)

func caption(at: Vector3, dir: Vector3, text: String):
	var sign_board := Label3D.new()
	sign_board.pixel_size = 0.0085
	sign_board.font_size = 66
	sign_board.outline_size = 0
	sign_board.text = text
	sign_board.modulate = WHITE
	sign_board.visibility_range_end = 80
	sign_board.double_sided = false
	add_child(sign_board)
	sign_board.position = at
	sign_board.look_at(at+dir,Vector3.UP,true)

func finish_signs():
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	var cube := BoxMesh.new()
	cube.material = material
	signage.mesh = cube
	signage.transform_format = MultiMesh.TRANSFORM_3D
	signage.use_colors = true
	signage.instance_count = markers.size()
	for i in markers.size():
		signage.set_instance_transform(i,markers[i])
		signage.set_instance_color(i,colors[i])
	var group := MultiMeshInstance3D.new()
	group.multimesh = signage
	add_child(group)
