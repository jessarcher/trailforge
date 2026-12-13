extends Node3D

const N = 129
const STEP = 0.25
var heights := PackedFloat32Array()
var original := PackedFloat32Array()
var faces := PackedInt32Array()
var ground := MeshInstance3D.new()
var eye := Camera3D.new()
var shovel := Node3D.new()
var marker := ImmediateMesh.new()
var hud := Label.new()
var radius := 1.0
const SCOOP_LIMIT = 3
var scoops: Array[float] = []
var pile := MeshInstance3D.new()
var cooldown := 0.0
var history := []

func _ready():
	seed(91)
	for z in N:
		for x in N:
			heights.append((z-64)*0.018 + 0.18*sin(x*0.11)*cos(z*0.09))
			if x<N-1 and z<N-1:
				var i := z*N+x
				faces.append_array([i,i+1,i+N,i+1,i+N+1,i+N])
	original = heights.duplicate()
	add_child(ground)
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	ground.material_override = mat
	rebuild()
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	env.sky.sky_material = ProceduralSkyMaterial.new()
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	eye.environment = env
	add_child(eye)
	eye.position = Vector3(0,2,9)
	eye.rotation.x = -0.48
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48,-35,0)
	sun.shadow_enabled = true
	add_child(sun)
	for j in 165:
		var p := Vector3(sin(j*2.4),0,cos(j*2.4))*randf_range(15,27)
		p.y = p.z*0.072-2
		var h := randf_range(5,10)
		cylinder(self,p+Vector3.UP*2,0.22,0.14,4,"563a2e")
		cylinder(self,p+Vector3.UP*h*0.7,h*0.25,0,h,"285641")
		cylinder(self,p+Vector3.UP*h,h*0.18,0,h*0.8,"387556")
	eye.add_child(shovel)
	shovel.position = Vector3(0.36,-0.32,-0.62)
	shovel.rotation.x = 1.16
	cylinder(shovel,Vector3.ZERO,0.027,0.027,0.85,"cc8949")
	cylinder(shovel,Vector3(0,-0.52,0),0.13,0.095,0.28,"829197").scale.z = 0.2
	# The blade's local -Z face points up towards the player.
	var mound := SphereMesh.new()
	mound.radial_segments = 9
	mound.rings = 5
	pile.mesh = mound
	var soil := StandardMaterial3D.new()
	soil.albedo_color = Color("904f28")
	pile.material_override = soil
	pile.position = Vector3(0,-0.54,-0.019)
	shovel.add_child(pile)
	update_pile()
	var ring := MeshInstance3D.new()
	ring.mesh = marker
	var ink := StandardMaterial3D.new()
	ink.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ink.albedo_color = Color("ffe89a")
	ring.material_override = ink
	add_child(ring)
	add_child(hud)
	hud.position = Vector2(24,20)
	hud.add_theme_constant_override("outline_size",6)
	hud.add_theme_font_size_override("font_size",18)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func cylinder(parent, pos, bottom, top, height, color):
	var obj := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.radial_segments = 7
	mesh.bottom_radius = bottom
	mesh.top_radius = top
	mesh.height = height
	obj.mesh = mesh
	obj.position = pos
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(color)
	obj.material_override = mat
	parent.add_child(obj)
	return obj

func rebuild():
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	for z in N:
		for x in N:
			var i := z*N+x
			vertices.append(Vector3((x-64)*STEP,heights[i],(z-64)*STEP))
			var dx := heights[maxi(i-1,z*N)]-heights[mini(i+1,z*N+N-1)]
			var dz := heights[maxi(i-N,0)]-heights[mini(i+N,N*N-1)]
			normals.append(Vector3(dx,2*STEP,dz).normalized())
			var exposed := absf(heights[i]-original[i])>0.005
			var tint := Color("ac7045") if exposed else Color("869c54")
			colors.append(tint.darkened(0.06+0.055*sin(i*35.3)))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = faces
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	ground.mesh = mesh

func elevation(p: Vector3) -> float:
	var x := clampf(p.x/STEP+64,0,127.999)
	var z := clampf(p.z/STEP+64,0,127.999)
	var i := int(z)*N+int(x)
	var a := x-int(x)
	var b := z-int(z)
	if a+b<=1:
		return heights[i]*(1-a-b)+heights[i+1]*a+heights[i+N]*b
	return heights[i+N+1]*(a+b-1)+heights[i+1]*(1-b)+heights[i+N]*(1-a)

func update_pile():
	pile.visible = not scoops.is_empty()
	if pile.visible:
		var fill := float(scoops.size())/SCOOP_LIMIT
		pile.scale = Vector3(0.11+0.11*fill,0.07+0.05*fill,0.025+0.17*fill)

func stroke(p: Vector3, mode: int) -> bool:
	if (mode==-1 and scoops.size()>=SCOOP_LIMIT) or (mode==1 and scoops.is_empty()):
		return false
	var points := {}
	var total := 0.0
	for z in range(1,N-1):
		for x in range(1,N-1):
			var d := Vector2((x-64)*STEP-p.x,(z-64)*STEP-p.z).length()/radius
			if d<1:
				var weight := (1-d*d)**2
				points[z*N+x] = weight
				total += weight
	if total==0:
		return false
	var volume := minf(0.14,total*STEP*STEP*0.22)
	var before := heights.duplicate()
	history.append([before,scoops.duplicate()])
	# Preserve each scoop's actual volume even if the brush changes.
	if mode==-1:
		scoops.append(volume)
	elif mode==1:
		volume = scoops.pop_back()
	if history.size()>60:
		history.pop_front()
	for i in points:
		if mode==0:
			# Exchange soil between neighbours symmetrically.
			for offset in [-1,1,-N,N]:
				heights[i] += (before[i+offset]-before[i])*minf(points[i],points.get(i+offset,0.0))*0.22
		else:
			heights[i] += mode*volume*points[i]/(total*STEP*STEP)
	update_pile()
	rebuild()
	return true

func _input(event):
	if event.is_action_pressed("ui_cancel"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if event is InputEventMouseMotion and Input.mouse_mode==Input.MOUSE_MODE_CAPTURED:
		eye.rotation.y -= event.relative.x*0.0025
		eye.rotation.x = clampf(eye.rotation.x-event.relative.y*0.0025,-1.52,1.4)
	if event is InputEventMouseButton and event.pressed:
		if Input.mouse_mode!=Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
			cooldown = 0.25
		elif event.button_index==MOUSE_BUTTON_WHEEL_UP:
			radius = minf(2,radius+0.125)
		elif event.button_index==MOUSE_BUTTON_WHEEL_DOWN:
			radius = maxf(0.5,radius-0.125)
	if event is InputEventKey and event.pressed and event.keycode==KEY_Z and history:
		var last = history.pop_back()
		heights = last[0]
		scoops = last[1]
		update_pile()
		rebuild()

func _process(dt):
	if Input.mouse_mode!=Input.MOUSE_MODE_CAPTURED:
		hud.text = "Click to resume"
		return
	var direction := Vector3(int(Input.is_key_pressed(KEY_D))-int(Input.is_key_pressed(KEY_A)),0,int(Input.is_key_pressed(KEY_S))-int(Input.is_key_pressed(KEY_W)))
	eye.position += direction.normalized().rotated(Vector3.UP,eye.rotation.y)*dt*4
	eye.position.x = clampf(eye.position.x,-15,15)
	eye.position.z = clampf(eye.position.z,-15,15)
	eye.position.y = elevation(eye.position)+1.65
	cooldown = maxf(0,cooldown-dt)
	shovel.rotation.x = 1.16+0.45*sin(PI*cooldown/0.25)
	marker.clear_surfaces()
	hud.text = "TRAILFORGE    /    Shovel %d/%d%s    /    Radius %.2f m\nWASD  Walk     Left  Dig     Right  Deposit     E  Smooth     Wheel  Size     Z  Undo     Esc  Cursor" % [scoops.size(),SCOOP_LIMIT,"  FULL" if scoops.size()==SCOOP_LIMIT else "",radius]
	for step in range(1,121):
		var p := eye.position-eye.basis.z*step*0.05
		if maxf(absf(p.x),absf(p.z))>15.75:
			break
		if p.y>elevation(p):
			continue
		marker.surface_begin(Mesh.PRIMITIVE_LINE_STRIP)
		for j in 65:
			var v := p+Vector3(cos(j*TAU/64),0,sin(j*TAU/64))*radius
			v.y = elevation(v)+0.035
			marker.surface_add_vertex(v)
		marker.surface_end()
		if cooldown<=0:
			var mode := int(Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT))-int(Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT))
			if (mode or Input.is_key_pressed(KEY_E)) and stroke(p,mode):
				cooldown = 0.25
		break
