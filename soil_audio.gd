extends AudioStreamPlayer

# Filtered noise grains give digging a long scrape and dumping a short, low thud.
const RATE = 22050
var samples := {}
var rng := RandomNumberGenerator.new()

func _ready():
	rng.randomize()
	volume_db = -6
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
