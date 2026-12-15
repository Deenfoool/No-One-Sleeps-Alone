extends RefCounted
## Local binary envelope: magic, byte count, SHA-256, data-only Variant payload.
const MAGIC := 0x4e4f5332
const MAX_BYTES := 16000000
const HEADER := 40
const TEMP_SUFFIXES := [".tmp",".stage"]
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
	var path := _path(slot)
	var primary := read_file(path)
	if not primary.is_empty() and primary.get("slot")==slot:
		result.append({"data":primary,"recovered":false,"source":"primary"})
	var staged: Array[Dictionary] = []
	for suffix in TEMP_SUFFIXES:
		var data := read_file(path+suffix)
		if not data.is_empty() and data.get("slot")==slot:
			staged.append({"data":data,"recovered":true,"source":"temporary","suffix":suffix})
	staged.sort_custom(func(a,b):return int(a["data"].get("saved_at_ms",0))>int(b["data"].get("saved_at_ms",0)))
	result.append_array(staged)
	var backup:=read_file(path+".bak")
	if not backup.is_empty() and backup.get("slot")==slot:
		result.append({"data":backup,"recovered":true,"source":"backup"})
	return result

func exists(slot: String) -> bool:
	if slot not in SLOTS:return false
	for suffix in ["",".bak",".tmp",".stage"]:
		if FileAccess.file_exists(_path(slot)+suffix):return true
	return false

func write(slot: String,data: Dictionary,keep_primary: bool = true,protected_suffix: String = "") -> bool:
	if slot not in SLOTS or data.get("slot") != slot: return false
	if DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(directory)) != OK: return false
	var bytes := var_to_bytes(data)
	if bytes.is_empty() or bytes.size() > MAX_BYTES: return false
	var digest := _digest(bytes)
	if digest.size() != 32: return false
	var path := _path(slot)
	var tmp := path+".tmp"
	# Preserve a verified recovery file until the new primary is committed.
	if protected_suffix==".tmp" or (protected_suffix!=".stage" and not read_file(tmp).is_empty()):tmp=path+".stage"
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
	# The new primary is committed. A semantically validated recovery becomes the backup.
	var retain_suffix: String=""
	if not keep_primary and protected_suffix in TEMP_SUFFIXES:
		var protected_path: String=path+protected_suffix
		if FileAccess.file_exists(protected_path):
			var can_rotate: bool=not FileAccess.file_exists(bak) or DirAccess.remove_absolute(ProjectSettings.globalize_path(bak))==OK
			if not can_rotate or DirAccess.rename_absolute(ProjectSettings.globalize_path(protected_path),ProjectSettings.globalize_path(bak))!=OK:
				retain_suffix=protected_suffix
	for suffix in TEMP_SUFFIXES:
		if suffix!=retain_suffix and FileAccess.file_exists(path+suffix):DirAccess.remove_absolute(ProjectSettings.globalize_path(path+suffix))
	return true

func erase(slot: String) -> bool:
	if slot not in SLOTS: return false
	var ok: bool = true
	for suffix in [".bak",".tmp",".stage",""]:
		var path: String = _path(slot)+str(suffix)
		if FileAccess.file_exists(path) and DirAccess.remove_absolute(ProjectSettings.globalize_path(path)) != OK: ok = false
	return ok
