extends Node
# Short original procedural audio cues, no imported audio assets.
const RATE = 22050
var streams: Dictionary = {}
var voices: Array[AudioStreamPlayer] = []
var cursor: int = 0

func _ready() -> void:
	streams["swing"] = make_sound(0.13,180.0,75.0,0.50)
	streams["hit"] = make_sound(0.09,110.0,55.0,0.70)
	streams["hurt"] = make_sound(0.15,210.0,90.0,0.45)
	streams["house"] = make_sound(0.12,85.0,40.0,0.55)
	streams["pickup"] = make_sound(0.12,520.0,880.0,0.02)
	streams["shot"] = make_sound(0.12,260.0,45.0,0.78)
	streams["reload"] = make_sound(0.18,390.0,180.0,0.40)
	streams["dodge"] = make_sound(0.16,115.0,65.0,0.35)
	for i in range(8):
		var voice = AudioStreamPlayer.new()
		voice.volume_db = -14.0
		add_child(voice)
		voices.append(voice)

func make_sound(duration: float, start_hz: float, end_hz: float, noise_amount: float) -> AudioStreamWAV:
	var rng = RandomNumberGenerator.new()
	rng.seed = 135
	var count = int(duration*RATE)
	var data = PackedByteArray()
	data.resize(count*2)
	var phase_angle = 0.0
	for i in range(count):
		var t = float(i)/float(count)
		phase_angle += TAU*lerpf(start_hz,end_hz,t)/RATE
		var envelope = minf(1.0,t*20.0)*pow(1.0-t,2.0)
		var sample = (sin(phase_angle)*(1.0-noise_amount)+rng.randf_range(-1.0,1.0)*noise_amount)*envelope
		data.encode_s16(i*2,int(clampf(sample,-1.0,1.0)*26000.0))
	var stream = AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = RATE
	stream.data = data
	return stream

func play_effect(kind: String) -> void:
	if not streams.has(kind) or voices.is_empty():
		return
	var voice = voices[cursor]
	cursor = (cursor+1)%voices.size()
	voice.stream = streams[kind]
	voice.play()
