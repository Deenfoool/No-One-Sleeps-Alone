extends SceneTree
## Loads scripts without instantiating their gameplay nodes or test trees.
var failures := 0
var inspected := 0

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	for directory in ["res://scripts","res://tests"]:
		_scan(directory)
	print("SCRIPT CHECK: ",inspected," scripts; failures=",failures)
	quit(0 if failures==0 and inspected>0 else 1)

func _scan(directory: String) -> void:
	var dir := DirAccess.open(directory)
	if dir==null:
		failures+=1
		push_error("Cannot open script directory "+directory)
		return
	var folders := dir.get_directories()
	folders.sort()
	for child in folders:
		if not child.begins_with("."):_scan(directory.path_join(child))
	var files := dir.get_files()
	files.sort()
	for filename in files:
		if not filename.ends_with(".gd"):continue
		var path:=directory.path_join(filename)
		inspected+=1
		var script:=ResourceLoader.load(path,"GDScript") as GDScript
		if script==null or not script.can_instantiate():
			failures+=1
			push_error("Invalid script: "+path)
