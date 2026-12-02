extends RefCounted
## One slot with verified temp and last valid backup.
const Codec = preload("res://scripts/open_world/persistence/save_codec.gd")
const DEFAULT_PATH: String = "user://open_world_v1.sav"
var path: String
func _init(file_path: String = DEFAULT_PATH) -> void:
	path = file_path

func read_file(name: String) -> Dictionary:
	if not FileAccess.file_exists(name): return {}
	var file = FileAccess.open(name,FileAccess.READ)
	if file==null or file.get_length()>Codec.MAX_BYTES+Codec.HEADER: return {}
	return Codec.decode(file.get_buffer(file.get_length()))

func write(payload: Dictionary,validator: Callable) -> bool:
	if not bool(validator.call(payload)): return false
	var bytes: PackedByteArray = Codec.encode(payload)
	if bytes.is_empty(): return false
	var tmp: String = path+".tmp"
	var backup: String = path+".bak"
	var file = FileAccess.open(tmp,FileAccess.WRITE)
	if file==null: return false
	file.store_buffer(bytes)
	file.flush()
	var error: Error = file.get_error()
	file.close()
	var staged: Dictionary = read_file(tmp)
	if error!=OK or staged.is_empty() or not bool(validator.call(staged)):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(tmp))
		return false
	# Keep a valid primary or backup throughout same-directory rotation.
	var dest: String = ProjectSettings.globalize_path(path)
	var bak: String = ProjectSettings.globalize_path(backup)
	if FileAccess.file_exists(path):
		var previous: Dictionary = read_file(path)
		if not previous.is_empty() and bool(validator.call(previous)):
			if FileAccess.file_exists(backup) and DirAccess.remove_absolute(bak)!=OK: return false
			if DirAccess.rename_absolute(dest,bak)!=OK: return false
		else:
			if DirAccess.remove_absolute(dest)!=OK: return false
	# On promotion failure leave the verified backup at its recovery path.
	if DirAccess.rename_absolute(ProjectSettings.globalize_path(tmp),dest)!=OK: return false
	return true

func load_valid(validator: Callable) -> Dictionary:
	for candidate in [path,path+".bak"]:
		var payload: Dictionary = read_file(candidate)
		if not payload.is_empty() and bool(validator.call(payload)):
			return {"payload":payload,"recovered":candidate!=path}
	return {}
