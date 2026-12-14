extends AudioStreamPlayer

# Filtered noise grains give digging a long scrape and dumping a short, low thud.
const RATE = 22050
var samples := {}
var mud := {}
var rng := RandomNumberGenerator.new()

func _ready():
	rng.randomize()
	volume_db = -6
	samples["chop"] = wood_sample(false)
	samples["fell"] = wood_sample(true)
	for action in ["cut","pick","break"]: samples[action] = clearing_sample(action)
	for mode in [-1,0,1]: mud[mode] = mud_sample(mode)
	for mode in [-1,1]:
		samples[mode] = make_sample(mode==-1)

func make_sample(dig: bool) -> AudioStreamWAV:
	var sound := AudioStreamWAV.new()
	sound.format = AudioStreamWAV.FORMAT_16_BITS
	sound.mix_rate = RATE
	var bytes := PackedByteArray()
	var length := 0.24 if dig else 0.22
	var count := int(length*RATE)
	bytes.resize(count*2)
	var low := 0.0
	var grain := 0.0
	for i in count:
		var t := float(i)/RATE
		var noise := rng.randf_range(-1,1)
		low = lerpf(low,noise,0.10 if dig else 0.045)
		if i%105==0:
			grain = rng.randf_range(0.35,1.0)
		var scrape := (low*1.5+noise*(0.22 if dig else 0.06))*grain
		var hit := sin(TAU*t*(120-180*t))*exp(-29*t)
		var sample := scrape*exp(-t*(6 if dig else 10))+hit*(0.15 if dig else 0.52)
		sample *= smoothstep(0,0.004,t)*smoothstep(0,0.04,length-t)
		bytes.encode_s16(i*2,int(clampf(sample,-1,1)*32767))
	sound.data = bytes
	return sound

func play_stroke(mode: int):
	if get_parent().map_id==9: stream = mud[mode]
	elif mode==0: return
	else: stream = samples[mode]
	pitch_scale = rng.randf_range(0.92,1.08)
	play()

# A dry blade strike excites several short, inharmonic modes of the trunk.
# The last chop adds a second set of impacts as the fibres split.
func wood_sample(felling: bool) -> AudioStreamWAV:
	var clip := AudioStreamWAV.new()
	clip.format = AudioStreamWAV.FORMAT_16_BITS
	clip.mix_rate = RATE
	var bytes := PackedByteArray()
	var count := int(RATE*(0.58 if felling else 0.23))
	bytes.resize(count*2)
	var cracks := [0.0,0.042,0.064,0.110,0.125,0.191,0.266,0.302] if felling else [0.0]
	var pulse := 0
	var low := 0.0
	for i in count:
		var t := float(i)/RATE
		if pulse+1<cracks.size() and t>=cracks[pulse+1]: pulse += 1
		var u: float = t-cracks[pulse]
		var noise := rng.randf_range(-1,1)
		low = lerpf(low,noise,0.31)
		var sound := 0.40*sin(TAU*159*t)*exp(-27*t)+0.29*sin(TAU*427*t)*exp(-46*t)
		sound += 0.18*sin(TAU*1073*t)*exp(-78*t)
		sound += (noise*0.30+low*0.53)*exp(-118*u)/(1+0.18*pulse)
		if felling and t>0.045:
			sound += (0.17*sin(TAU*t*(132-92*t))+low*0.42)*exp(-7*(t-0.045))
		sound *= smoothstep(0,0.0008,t)*smoothstep(0,0.02,(count-i)/float(RATE))
		bytes.encode_s16(i*2,int(clampf(sound,-1,1)*32767))
	clip.data = bytes
	return clip

func play_chop(felling: bool):
	stream = samples["fell" if felling else "chop"]
	pitch_scale = rng.randf_range(0.93,1.06)
	play()

# A clump hitting the ground has a deep impact and several short bursts
# of displaced water. Lifting the blade instead pulls air in at the end.
func mud_sample(mode: int) -> AudioStreamWAV:
	var clip := AudioStreamWAV.new()
	clip.format = AudioStreamWAV.FORMAT_16_BITS
	clip.mix_rate = RATE
	var duration := 0.34 if mode<0 else (0.17 if mode==0 else 0.27)
	var bytes := PackedByteArray()
	var count := roundi(RATE*duration)
	bytes.resize(count*2)
	var low := 0.0
	var mid := 0.0
	var ring := 0.0
	var phase := 0.0
	var freq := 0.0
	var next := 0
	for i in count:
		var t := float(i)/RATE
		var noise := rng.randf_range(-1,1)
		low = lerpf(low,noise,0.057)
		mid = lerpf(mid,noise,0.32)
		if i>=next:
			next += rng.randi_range(86,430)
			ring = rng.randf_range(0.06,0.23)
			freq = rng.randf_range(230,970)*(0.68 if mode==0 else 1.0)
			phase = 0
		phase += TAU*freq/RATE
		freq *= 1.002
		ring *= 0.989
		var air := sin(phase)*ring
		var splash := (0.8*low+0.32*mid+air)*exp(-t*9)
		var knock := sin(TAU*t*(116-195*t))*exp(-t*32)
		var value := 0.61*knock+splash*1.24
		if mode<0:
			var suction := exp(-pow((t-0.186)/0.062,2))
			value = knock*0.22+splash+(air*1.8+low*0.76+0.12*sin(TAU*t*(93+580*t)))*suction
		elif mode==0:
			value = 0.62*knock+(air+low*1.7)*exp(-t*15)
		value *= smoothstep(0,0.002,t)*smoothstep(0,0.032,duration-t)
		bytes.encode_s16(i*2,int(clampf(value,-1,1)*32767))
	clip.data = bytes
	return clip

func clearing_sample(action: String) -> AudioStreamWAV:
	var clip := AudioStreamWAV.new()
	clip.format = AudioStreamWAV.FORMAT_16_BITS
	clip.mix_rate = RATE
	var bytes := PackedByteArray()
	var count := int(RATE*(0.33 if action=="break" else 0.19))
	bytes.resize(count*2)
	var low := 0.
	for i in count:
		var t := float(i)/RATE
		var noise := rng.randf_range(-1.,1.)
		low = lerpf(low,noise,0.32)
		var sample := 0.7*noise*exp(-t*99)+0.25*sin(t*TAU*1630)*exp(-t*34)+0.26*sin(t*TAU*410)*exp(-t*39)
		if action=="cut":
			sample = (low*0.53+0.14*noise+0.07*sin(TAU*t*(96.-75.*t)))*sin(PI*i/count)
		elif action=="break":
			sample += (1.1*low+0.23*sin(TAU*t*118))*(0.64+0.34*sin(t*183))*exp(-t*7.)
		bytes.encode_s16(i*2,int(clampf(sample,-1,1)*32767*smoothstep(0,0.001,t)*smoothstep(0.,0.018,(count-i)/float(RATE))))
	clip.data = bytes
	return clip

func play_tool(action: String):
	stream = samples[action]
	pitch_scale = rng.randf_range(0.91,1.12)
	play()
