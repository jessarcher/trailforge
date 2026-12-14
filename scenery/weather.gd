extends Node3D

# Weather belongs to the world, independent of the village which disappears
# in sandbox and on test courses. Keep the park's forecast intact in God Mode.
var club
var rain := CPUParticles3D.new()
var snow := CPUParticles3D.new()
var canopy := AudioStreamPlayer.new()
var clock := 0.0
var interval := 0.0
var previous := -1
var cover := 0.0
var damp := 0.0
var frost := 0.0
var dusk := 0.0
var sky: ShaderMaterial
var mist: Color
var active := 0

func _ready():
	for emitter in [rain,snow]:
		var flakes: bool = emitter==snow
		emitter.emitting = false
		emitter.amount = 960 if flakes else 1800
		emitter.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		emitter.emission_box_extents = Vector3(10,2,10)
		emitter.local_coords = false
		emitter.direction = Vector3.DOWN
		emitter.spread = 21 if flakes else 1
		emitter.lifetime = 4.3 if flakes else 0.84
		emitter.initial_velocity_min = 2.2 if flakes else 14.
		emitter.initial_velocity_max = 3.4 if flakes else 19.
		emitter.scale_amount_min = 0.6
		emitter.scale_amount_max = 1.3
		emitter.particle_flag_align_y = true
		var drop := QuadMesh.new()
		drop.size = Vector2(0.030,0.030) if flakes else Vector2(0.009,0.21)
		var mat := StandardMaterial3D.new()
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
		mat.billboard_keep_scale = true
		mat.albedo_color = Color("e6f6ff")
		drop.material = mat
		emitter.mesh = drop
		emitter.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(emitter)
	add_child(canopy)

# Filtered rain bed with random sharp drops against the leaves.
func rain_loop() -> AudioStreamWAV:
	var clip := AudioStreamWAV.new()
	clip.format = AudioStreamWAV.FORMAT_16_BITS
	clip.mix_rate = 22050
	var bytes := PackedByteArray()
	var rng := RandomNumberGenerator.new()
	rng.seed = 5160
	var low := 0.0
	var patter := 0.0
	clip.loop_mode = AudioStreamWAV.LOOP_FORWARD
	clip.loop_end = clip.mix_rate*4
	bytes.resize(clip.loop_end*2)
	for i in clip.loop_end:
		var noise := rng.randf_range(-1,1)
		low = lerpf(low,noise,0.15)
		if rng.randf()<0.006: patter = rng.randf_range(0.1,0.52)
		patter *= 0.964
		bytes.encode_s16(i*2,int(22000*(low+noise*(0.08+patter))))
	clip.data = bytes
	return clip

func tick(dt: float):
	var w = club.world
	var menu = w.pause_menu
	var choice: int = menu.weather.selected if menu.god_mode else 0
	var d: Dictionary = club.d
	var forecast: int = d.weather if d.dynamic else 0
	active = forecast if choice==0 else choice-1
	var jungle: bool = w.map_id==9
	var env: Environment = w.eye.environment
	var reset := sky!=env.sky.sky_material or previous!=choice
	if sky!=env.sky.sky_material:
		sky = env.sky.sky_material
		mist = env.fog_light_color
		w.pile.material_override.albedo_color = Color("4b291a" if jungle else "904f28")
		w.tools.debris.mesh.material.albedo_color = Color("47291c" if jungle else "935434")
	var cam := get_viewport().get_camera_3d()
	if cam and (rain.emitting or snow.emitting or active>=2):
		var at := cam.global_position+Vector3.UP*6-cam.global_basis.z*3
		rain.position = at
		snow.position = at
	clock += dt
	interval += dt
	if not reset and interval<0.15: return
	var step := 1.0 if reset else minf(1.,interval*0.26)
	interval = 0
	previous = choice
	var dynamic: bool = choice==0 and d.dynamic
	var sun: DirectionalLight3D = w.sun
	cover = move_toward(cover,[0.0,0.34,0.67,1.0,0.58][active],step)
	damp = move_toward(damp,[0.,0.,0.74,1.,0.15][active],step)
	frost = move_toward(frost,1.0 if active==4 else 0.0,step)
	dusk = move_toward(dusk,smoothstep(0.58,1.0,d.time/480.) if dynamic else 0.,step)
	var wind := 1.+cover*1.1+0.25*sin(clock*0.73)
	sun.light_color = Color("fff0d3").lerp(Color("ff965c"),dusk).lerp(Color("c8e1fa"),cover)
	sun.light_energy = (0.91-0.65*cover)*(1-dusk*0.52)*(0.76 if jungle else 1.)
	sun.rotation_degrees.x = -32-sin(d.time/480*PI)*27 if dynamic else -32
	env.fog_density = (0.012 if w.map_id==7 else (0.018 if jungle else 0.0026))+cover*0.012
	env.fog_light_color = (Color("799d8e") if jungle else mist).lerp(Color("698293"),cover).lerp(Color("b57c69"),dusk*0.65)
	env.ambient_light_energy = (0.40 if jungle else 0.49)-dusk*0.16
	var top := Color(w.Valley.BIOMES[w.map_id-5][5] if w.map_id>=5 else ("3279b3" if w.map_id==1 else "2168ad"))
	sky.set_shader_parameter("zenith",top.lerp(Color("182142"),dusk))
	sky.set_shader_parameter("sunset",dusk)
	sky.set_shader_parameter("storm",cover)
	sky.set_shader_parameter("drift",clock*0.0017)
	var soil: ShaderMaterial = w.chunks[0].material_override
	var moisture := maxf(damp,0.73 if jungle else 0.0)
	w.woodland.canopy.set_shader_parameter("wind",wind)
	w.woodland.canopy.set_shader_parameter("moisture",moisture)
	w.woodland.canopy.set_shader_parameter("frost",frost)
	w.decks.material.set_shader_parameter("moisture",moisture)
	soil.set_shader_parameter("rainforest",jungle)
	soil.set_shader_parameter("saturation",maxf(damp,0.86 if jungle else 0.0))
	soil.set_shader_parameter("snow",frost)
	soil.set_shader_parameter("rain",damp if active in [2,3] else 0.)
	if w.woodland.meadow:
		w.woodland.meadow.material.set_shader_parameter("gust",wind)
		w.woodland.meadow.material.set_shader_parameter("snow",frost)
	snow.gravity = Vector3(0.52*wind,-0.32,sin(clock))
	rain.gravity = Vector3(wind*3.5,-9,wind)
	var downpour := damp if active!=4 else 0.0
	for emitter in [rain,snow]:
		var strength := downpour if emitter==rain else frost
		emitter.emitting = strength>0.01
		emitter.visible = emitter.emitting
		emitter.mesh.material.albedo_color.a = strength*(0.52 if emitter==rain else 0.95)
	if rain.emitting:
		canopy.volume_db = linear_to_db(downpour*0.32)
		if not canopy.stream: canopy.stream = rain_loop()
		if not canopy.playing: canopy.play()
	elif canopy.playing: canopy.stop()
