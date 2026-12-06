extends Node
# Short original procedural audio cues, no imported audio assets.
const RATE = 22050
var streams: Dictionary = {}
var voices: Array[AudioStreamPlayer] = []
var cursor: int = 0
var spatial: Array[AudioStreamPlayer3D] = []
var spatial_cursor: int = 0
var wind: AudioStreamPlayer
var rain: AudioStreamPlayer
var drone: AudioStreamPlayer
var rng = RandomNumberGenerator.new()
var paused: bool = false
# Headless simulation exercises routing and state without a physical audio device.
var playback_enabled: bool = true

func _ready() -> void:
	playback_enabled = DisplayServer.get_name()!="headless"
	streams["swing"] = make_sound(0.13,180.0,75.0,0.50)
	streams["hit"] = make_sound(0.09,110.0,55.0,0.70)
	streams["hurt"] = make_sound(0.15,210.0,90.0,0.45)
	streams["house"] = make_sound(0.12,85.0,40.0,0.55)
	streams["pickup"] = make_sound(0.12,520.0,880.0,0.02)
	streams["shot"] = make_sound(0.12,260.0,45.0,0.78)
	streams["reload"] = make_sound(0.18,390.0,180.0,0.40)
	streams["dodge"] = make_sound(0.16,115.0,65.0,0.35)
	streams["step"] = make_sound(0.095,95.0,55.0,0.85)
	streams["birds"] = make_nature(0)
	streams["insects"] = make_nature(1)
	streams["fire"] = make_nature(2)
	streams["creak"] = make_nature(3)
	for i in range(8):
		var voice = AudioStreamPlayer.new()
		voice.volume_db = -14.0
		add_child(voice)
		voices.append(voice)
		var location = AudioStreamPlayer3D.new()
		location.unit_size = 6.0
		location.max_distance = 28.0
		location.volume_db = -12.0
		add_child(location)
		spatial.append(location)
	wind = loop_voice(make_ambience(0),-31.0)
	rain = loop_voice(make_ambience(1),-60.0)
	drone = loop_voice(make_ambience(2),-60.0)

func make_sound(duration: float, start_hz: float, end_hz: float, noise_amount: float) -> AudioStreamWAV:
	var local_rng = RandomNumberGenerator.new()
	local_rng.seed = 135
	var count = int(duration*RATE)
	var data = PackedByteArray()
	data.resize(count*2)
	var phase_angle = 0.0
	for i in range(count):
		var t = float(i)/float(count)
		phase_angle += TAU*lerpf(start_hz,end_hz,t)/RATE
		var envelope = minf(1.0,t*20.0)*pow(1.0-t,2.0)
		var sample = (sin(phase_angle)*(1.0-noise_amount)+local_rng.randf_range(-1.0,1.0)*noise_amount)*envelope
		data.encode_s16(i*2,int(clampf(sample,-1.0,1.0)*26000.0))
	var stream = AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = RATE
	stream.data = data
	return stream

func play_effect(kind: String) -> void:
	if paused or not streams.has(kind) or voices.is_empty():
		return
	var voice = voices[cursor]
	cursor = (cursor+1)%voices.size()
	voice.stream = streams[kind]
	voice.pitch_scale = rng.randf_range(0.92,1.08)
	if playback_enabled: voice.play()

func play_at(kind: String,pos: Vector3,volume: float = -12.0) -> void:
	if paused or not streams.has(kind) or spatial.is_empty(): return
	var voice = spatial[spatial_cursor]
	spatial_cursor = (spatial_cursor+1)%spatial.size()
	voice.global_position = pos
	voice.volume_db = volume
	voice.stream = streams[kind]
	voice.pitch_scale = rng.randf_range(0.9,1.1)
	if playback_enabled: voice.play()

func loop_voice(stream: AudioStreamWAV,db: float) -> AudioStreamPlayer:
	var voice = AudioStreamPlayer.new()
	voice.stream = stream
	voice.volume_db = db
	add_child(voice)
	if playback_enabled: voice.play()
	return voice

func make_ambience(kind: int) -> AudioStreamWAV:
	var generator = RandomNumberGenerator.new()
	generator.seed = 278+kind
	var count = RATE*3
	var data = PackedByteArray()
	data.resize(count*2)
	var low = 0.0
	for i in range(count):
		var time = float(i)/RATE
		var noise = generator.randf_range(-1.0,1.0)
		low = lerpf(low,noise,0.025)
		var fade = minf(1.0,minf(time,3.0-time)*10.0)
		var sample = low*0.85
		if kind==1: sample = noise*0.18+low*0.28
		if kind==2: sample = sin(TAU*55.0*time)*0.12+sin(TAU*73.0*time)*0.07+low*0.2
		data.encode_s16(i*2,int(clampf(sample*fade,-1.0,1.0)*22000.0))
	var stream = AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = RATE
	stream.data = data
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_end = count
	return stream

func ambience(night: bool,weather: int,delta: float,attenuation_db: float = 0.0) -> void:
	var weight = 1.0-exp(-2.0*delta)
	wind.volume_db = lerpf(wind.volume_db,(-24.0 if weather==3 else -32.0)-attenuation_db,weight)
	rain.volume_db = lerpf(rain.volume_db,maxf(-60.0,(-24.0 if weather>=2 else -60.0)-attenuation_db),weight)
	drone.volume_db = lerpf(drone.volume_db,maxf(-60.0,(-32.0 if night else -60.0)-attenuation_db*0.5),weight)

func set_paused(value: bool) -> void:
	paused = value
	# One-shot effects must not resume as delayed attacks or footsteps.
	for voice in voices:
		if value: voice.stop()
		voice.stream_paused = false
	for voice in spatial:
		if value: voice.stop()
		voice.stream_paused = false
	for voice in [wind,rain,drone]: voice.stream_paused = value

func make_nature(kind: int) -> AudioStreamWAV:
	var generator = RandomNumberGenerator.new()
	generator.seed = 951+kind
	var duration = [1.05,1.40,0.75,1.20][kind]
	var count = int(float(duration)*RATE)
	var data = PackedByteArray()
	data.resize(count*2)
	var phase_angle = 0.0
	var filtered = 0.0
	for i in range(count):
		var time = float(i)/RATE
		var fraction = float(i)/count
		var noise = generator.randf_range(-1.0,1.0)
		filtered = lerpf(filtered,noise,0.09)
		var envelope = minf(1.0,time*22.0)*minf(1.0,(1.0-fraction)*12.0)
		var sample = 0.0
		match kind:
			0:
				var chirp = fmod(time,0.34)
				var gate = sin(PI*clampf(chirp/0.19,0.0,1.0))
				phase_angle += TAU*(1950.0+900.0*sin(chirp*19.0))/RATE
				sample = (sin(phase_angle)*0.7+sin(phase_angle*2.0)*0.12)*gate
			1:
				var gate = pow(maxf(0.0,sin(TAU*8.0*time)),4.0)
				sample = sin(TAU*3200.0*time)*gate*0.36
			2:
				sample = filtered*0.25+noise*pow(maxf(0.0,sin(time*42.0+sin(time*21.0))),18.0)*0.55
			3:
				phase_angle += TAU*(95.0+35.0*sin(time*8.0))/RATE
				sample = (sin(phase_angle)*0.23+filtered*0.8)*sin(PI*fraction)
		data.encode_s16(i*2,int(clampf(sample*envelope,-1.0,1.0)*19000.0))
	var stream = AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = RATE
	stream.data = data
	return stream

## Release voices and their stream references on both scene changes and quit.
func _exit_tree() -> void:
	paused = true
	for voice in voices:
		voice.stop()
		voice.stream = null
	for voice in spatial:
		voice.stop()
		voice.stream = null
	for voice in [wind,rain,drone]:
		if is_instance_valid(voice):
			voice.stop()
			voice.stream = null
	streams.clear()
