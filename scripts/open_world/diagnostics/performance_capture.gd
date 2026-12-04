extends RefCounted
## Opt-in, bounded device capture. No network, account information or gameplay changes.
const DURATION_USEC: int = 30000000
const MAX_FRAMES: int = 4096
const REPORT_PATH: String = "user://performance_report.json"
var active: bool = false
var started: int = 0
var last_frame: int = 0
var last_sample: int = 0
var frames: Array[float] = []
var timings: Dictionary = {}
var samples: Array[Dictionary] = []
var metadata: Dictionary = {}
var total_frames: int = 0
var total_frame_usec: float = 0.0
var result: String = ""

func begin(info: Dictionary,now: int = -1) -> void:
	if now<0: now = Time.get_ticks_usec()
	active = true
	started = now
	last_frame = 0
	last_sample = now-1000000
	frames.clear()
	timings.clear()
	samples.clear()
	metadata = info.duplicate(true)
	total_frames = 0
	total_frame_usec = 0.0
	result = ""

func stamp() -> int:
	return Time.get_ticks_usec() if active else -1

func mark(section: String,from_usec: int) -> int:
	if not active or from_usec<0: return -1
	var now: int = Time.get_ticks_usec()
	add_timing(section,maxi(0,now-from_usec))
	return now

func add_timing(section: String,usec: int) -> void:
	if not active: return
	if not timings.has(section): timings[section] = {"count":0,"total_usec":0,"max_usec":0}
	var entry: Dictionary = timings[section]
	entry.count += 1
	entry.total_usec += usec
	entry.max_usec = maxi(entry.max_usec,usec)

func frame(now: int) -> void:
	if not active: return
	if last_frame>0:
		var span: float = float(maxi(1,now-last_frame))
		total_frames += 1
		total_frame_usec += span
		if frames.size()<MAX_FRAMES: frames.append(span/1000.0)
	last_frame = now

func due(now: int) -> bool:
	return active and now-last_sample>=1000000

func add_sample(now: int,values: Dictionary) -> void:
	if not active or samples.size()>=32: return
	last_sample = now
	var sample: Dictionary = values.duplicate(true)
	sample["second"] = snappedf(float(now-started)/1000000.0,0.01)
	samples.append(sample)

func remaining(now: int) -> int:
	return maxi(0,ceili(float(DURATION_USEC-(now-started))/1000000.0))

func summary() -> Dictionary:
	var sorted: Array[float] = frames.duplicate()
	sorted.sort()
	var frame_summary: Dictionary = {"count":total_frames,"fps":snappedf(float(total_frames)*1000000.0/maxf(1.0,total_frame_usec),0.01)}
	if not sorted.is_empty():
		frame_summary["median_ms"] = snappedf(sorted[floori((sorted.size()-1)*0.5)],0.01)
		frame_summary["p95_ms"] = snappedf(sorted[floori((sorted.size()-1)*0.95)],0.01)
		frame_summary["max_ms"] = snappedf(sorted[-1],0.01)
		var slow: int = 0
		var severe: int = 0
		for ms in frames:
			if ms>33.34: slow += 1
			if ms>50.0: severe += 1
		frame_summary["frames_over_33ms"] = slow
		frame_summary["frames_over_50ms"] = severe
		frame_summary["sampled_frames"] = frames.size()
	var sections: Dictionary = {}
	for name in timings:
		var entry: Dictionary = timings[name]
		sections[name] = {"calls":entry.count,"avg_ms_per_call":snappedf(float(entry.total_usec)/maxi(1,entry.count)/1000.0,0.001),"max_ms":snappedf(float(entry.max_usec)/1000.0,0.001),"avg_ms_per_frame":snappedf(float(entry.total_usec)/maxi(1,total_frames)/1000.0,0.001)}
	return {"schema":1,"device":metadata,"frame_time":frame_summary,"cpu_sections":sections,"samples_1s":samples}

func finish() -> String:
	if not active: return result
	active = false
	result = JSON.stringify(summary())
	var file = FileAccess.open(REPORT_PATH,FileAccess.WRITE)
	if file!=null:
		file.store_string(result)
		file.close()
	return result
