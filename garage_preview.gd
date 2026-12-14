extends TextureRect

const BikeModel = preload("res://bike_model.gd")
const PANEL_SIZE := Vector2i(470,288)
const DEFAULT_ORBIT := Vector2(0.31,0.165)
var view := SubViewport.new()
var lens := Camera3D.new()
var bike := BikeModel.new()
var orbit := DEFAULT_ORBIT
var floor_mat := ShaderMaterial.new()

func _ready():
	# Decouple the 3D render resolution from the layout size. Only redraw
	# when something changes, including while dragging in the paused game.
	custom_minimum_size = PANEL_SIZE
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	mouse_default_cursor_shape = Control.CURSOR_DRAG
	view.own_world_3d = true
	view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	view.msaa_3d = Viewport.MSAA_4X
	add_child(view)
	texture = view.get_texture()
	view.add_child(lens)
	lens.projection = Camera3D.PROJECTION_ORTHOGONAL
	var ambient := Environment.new()
	ambient.background_mode = Environment.BG_SKY
	ambient.sky = Sky.new()
	var studio := ShaderMaterial.new()
	studio.shader = preload("res://racing/studio.gdshader")
	ambient.sky.sky_material = studio
	ambient.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	ambient.ambient_light_color = Color("c1d4df")
	ambient.ambient_light_energy = 0.57
	ambient.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	lens.environment = ambient
	# Orthographic cameras do not draw the sky in Compatibility.
	var screen := MeshInstance3D.new()
	var panel := QuadMesh.new()
	panel.size = Vector2(6,4)
	var gradient := ShaderMaterial.new()
	gradient.shader = preload("res://racing/backdrop.gdshader")
	panel.material = gradient
	screen.mesh = panel
	screen.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	screen.position.z = -6
	lens.add_child(screen)
	for spec in [[-45,128,0.96,"fff1de"],[-24,-54,0.79,"b9e6ff"],[-69,12,0.46,"ffffff"]]:
		var light := DirectionalLight3D.new()
		light.rotation_degrees = Vector3(spec[0],spec[1],0)
		light.light_color = Color(spec[3])
		light.light_energy = spec[2]
		view.add_child(light)
	var floor_mesh := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(3.1,3.1)
	floor_mesh.mesh = plane
	floor_mesh.position.y = -0.365
	floor_mat.shader = preload("res://racing/stage_floor.gdshader")
	floor_mesh.material_override = floor_mat
	view.add_child(floor_mesh)
	view.add_child(bike)

func show_bike(index: int, colours: Array, person := 0, fit := 1):
	# Allocate the larger render target only once the garage opens.
	view.size = PANEL_SIZE*3
	bike.configure(index,colours,person,fit)
	floor_mat.set_shader_parameter("axle",bike.half_base)
	floor_mat.set_shader_parameter("size_scale",bike.factor)
	bike.position.y = bike.radius*bike.factor-0.36
	update_camera()

func _gui_input(event):
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
		if event.double_click and event.pressed:
			orbit = DEFAULT_ORBIT
			update_camera()
		accept_event()
	elif event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
		orbit.x = wrapf(orbit.x+event.relative.x*TAU/size.x,-PI,PI)
		orbit.y = clampf(orbit.y+event.relative.y*0.009,-0.52,1.15)
		update_camera()
		accept_event()

func update_camera():
	var centre := Vector3(0,0.52+0.04*(bike.fit-1),0)
	if bike.factor<1: centre.y = 0.10
	# Leave enough margin for the tyres when looking down the wheelbase.
	lens.size = (2.06+0.08*(bike.fit-1)+0.45*absf(sin(orbit.x)*sin(orbit.y)))*(0.58 if bike.factor<1 else 1.0)
	lens.position = centre+4*Vector3(cos(orbit.x)*cos(orbit.y),sin(orbit.y),sin(orbit.x)*cos(orbit.y))
	lens.look_at(centre)
	view.render_target_update_mode = SubViewport.UPDATE_ONCE
