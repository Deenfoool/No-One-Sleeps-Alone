extends RefCounted
## Local binary envelope: magic, byte count, SHA-256, data-only Variant payload.
const MAGIC := 0x4e4f5332
const MAX_BYTES := 16000000
const HEADER := 40
const SLOTS := ["manual_1","manual_2","manual_3","manual_4","manual_5","auto","ironman"]
var directory: String = "user://saves"

func _path(slot: String) -> String:
	return directory.path_join(slot+".nosa")

func _digest(bytes: PackedByteArray) -> PackedByteArray:
	var hash_context := HashingContext.new()
	if hash_context.start(HashingContext.HASH_SHA256) != OK: return PackedByteArray()
	if hash_context.update(bytes) != OK: return PackedByteArray()
	return hash_context.finish()

func read_file(path: String) -> Dictionary:
	if not FileAccess.file_exists(path): return {}
	var f := FileAccess.open(path,FileAccess.READ)
	if f == null or f.get_length() < HEADER or f.get_length() > MAX_BYTES+HEADER: return {}
	if f.get_32() != MAGIC: return {}
	var count: int = f.get_32()
	if count <= 0 or count > MAX_BYTES or f.get_length() != count+HEADER: return {}
	var expected := f.get_buffer(32)
	var bytes := f.get_buffer(count)
	f.close()
	if bytes.size() != count or _digest(bytes) != expected: return {}
	var result = bytes_to_var(bytes)
	return result if result is Dictionary else {}

func candidates(slot: String) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if slot not in SLOTS: return result
	for path in [_path(slot),_path(slot)+".bak"]:
		var data := read_file(path)
		if not data.is_empty() and data.get("slot") == slot:
			result.append({"data":data,"recovered":path.ends_with(".bak")})
	return result

func exists(slot: String) -> bool:
	return slot in SLOTS and (FileAccess.file_exists(_path(slot)) or FileAccess.file_exists(_path(slot)+".bak"))

func write(slot: String,data: Dictionary,keep_primary: bool = true) -> bool:
	if slot not in SLOTS or data.get("slot") != slot: return false
	if DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(directory)) != OK: return false
	var bytes := var_to_bytes(data)
	if bytes.is_empty() or bytes.size() > MAX_BYTES: return false
	var digest := _digest(bytes)
	if digest.size() != 32: return false
	var path := _path(slot)
	var tmp := path+".tmp"
	var bak := path+".bak"
	var f := FileAccess.open(tmp,FileAccess.WRITE)
	if f == null: return false
	f.store_32(MAGIC)
	f.store_32(bytes.size())
	f.store_buffer(digest)
	f.store_buffer(bytes)
	f.flush()
	var ok: bool = f.get_error() == OK
	f.close()
	if not ok or read_file(tmp) != data: return false
	# Keep the last complete copy even if replacing a corrupt primary.
	if FileAccess.file_exists(path):
		if keep_primary and not read_file(path).is_empty():
			if FileAccess.file_exists(bak) and DirAccess.remove_absolute(ProjectSettings.globalize_path(bak)) != OK: return false
			if DirAccess.rename_absolute(ProjectSettings.globalize_path(path),ProjectSettings.globalize_path(bak)) != OK: return false
		elif DirAccess.remove_absolute(ProjectSettings.globalize_path(path)) != OK: return false
	if DirAccess.rename_absolute(ProjectSettings.globalize_path(tmp),ProjectSettings.globalize_path(path)) != OK: return false
	return true

func erase(slot: String) -> bool:
	if slot not in SLOTS: return false
	var ok: bool = true
	for suffix in [".bak",".tmp",""]:
		var path: String = _path(slot)+str(suffix)
		if FileAccess.file_exists(path) and DirAccess.remove_absolute(ProjectSettings.globalize_path(path)) != OK: ok = false
	return ok
