extends AudioStreamPlayer

# Filtered noise grains give digging a long scrape and dumping a short, low thud.
const RATE = 22050
var samples := {}
var rng := RandomNumberGenerator.new()

func _ready():
	rng.randomize()
	volume_db = -6
	samples["chop"] = wood_sample(false)
	samples["fell"] = wood_sample(true)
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
	stream = samples[mode]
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
