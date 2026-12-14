extends RefCounted

# Each face has its own outward-facing text. A camera-facing label would
# turn through the board and show the wrong half of the line at an angle.
static func line_on_board(parent: Node3D, center: Vector3, depth: float, width: float,
		text: String, colour: Color, height: float, distance := 80.0):
	const FONT_SIZE := 72
	const OUTLINE := 4
	var font := ThemeDB.fallback_font
	var bounds := font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,FONT_SIZE)
	var pixel := minf(height/FONT_SIZE,width/(bounds.x+2*OUTLINE))
	for side in [1,-1]:
		var face := Label3D.new()
		face.font = font
		face.text = text
		face.font_size = FONT_SIZE
		face.pixel_size = pixel
		face.outline_size = OUTLINE
		face.outline_modulate = Color("081d22")
		face.modulate = colour
		face.double_sided = false
		face.position = center+Vector3.BACK*side*(depth*0.5+0.009)
		if side<0: face.rotation.y = PI
		face.visibility_range_end = distance
		parent.add_child(face)
