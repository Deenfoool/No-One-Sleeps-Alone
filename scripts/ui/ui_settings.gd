extends RefCounted
## Persist only settings actually applied. Rendering controls come with real scenes.
const PATH := "user://settings.cfg"
const RESOLUTIONS := [Vector2i(1280,720),Vector2i(1600,900),Vector2i(1920,1080),Vector2i(2560,1440)]
const DEFAULT_RESOLUTION_INDEX := 2
const UI_SCALES := [0.75,0.9,1.0,1.1,1.25,1.5]
var resolution_index: int = DEFAULT_RESOLUTION_INDEX
var fullscreen: bool = true
var ui_scale: float = 1.0
var menu_motion: bool = true
var vsync: bool = true
var master_volume: float = 0.8
var music_volume: float = 0.7
var effects_volume: float = 0.8
var ambient_volume: float = 0.8

func read() -> void:
	var c := ConfigFile.new()
	if c.load(PATH) != OK:
		resolution_index = DEFAULT_RESOLUTION_INDEX
		fullscreen = true
		ui_scale = 1.0
		menu_motion = true
		vsync = true
		master_volume = 0.8
		music_volume = 0.7
		effects_volume = 0.8
		ambient_volume = 0.8
		return
	resolution_index = clampi(int(c.get_value("video","resolution",DEFAULT_RESOLUTION_INDEX)),0,RESOLUTIONS.size()-1)
	# The old 720p default caused the reported tiny HUD. Migrate once; explicit later choices are retained.
	if not c.has_section_key("video","ui_scale") and resolution_index == 0: resolution_index = DEFAULT_RESOLUTION_INDEX
	ui_scale = clampf(float(c.get_value("video","ui_scale",1.0)),0.75,1.5)
	menu_motion = bool(c.get_value("video","menu_motion",true))
	fullscreen = bool(c.get_value("video","fullscreen",false))
	vsync = bool(c.get_value("video","vsync",true))
	master_volume = clampf(float(c.get_value("audio","master",0.8)),0.0,1.0)
	music_volume = clampf(float(c.get_value("audio","music",0.7)),0.0,1.0)
	effects_volume = clampf(float(c.get_value("audio","effects",0.8)),0.0,1.0)
	ambient_volume = clampf(float(c.get_value("audio","ambient",0.8)),0.0,1.0)

func save() -> Error:
	var c := ConfigFile.new()
	c.set_value("video","resolution",resolution_index)
	c.set_value("video","ui_scale",ui_scale)
	c.set_value("video","menu_motion",menu_motion)
	c.set_value("video","fullscreen",fullscreen)
	c.set_value("video","vsync",vsync)
	c.set_value("audio","master",master_volume)
	c.set_value("audio","music",music_volume)
	c.set_value("audio","effects",effects_volume)
	c.set_value("audio","ambient",ambient_volume)
	return c.save(PATH)

func _bus(name: String,value: float) -> void:
	var index: int = AudioServer.get_bus_index(name)
	if index < 0:
		AudioServer.add_bus()
		index = AudioServer.bus_count-1
		AudioServer.set_bus_name(index,name)
		AudioServer.set_bus_send(index,"Master")
	AudioServer.set_bus_volume_db(index,linear_to_db(maxf(value,0.0001)))
	AudioServer.set_bus_mute(index,value <= 0.0)

func apply() -> void:
	_bus("Master",master_volume)
	_bus("Music",music_volume)
	_bus("Effects",effects_volume)
	_bus("Ambient",ambient_volume)
	var tree := Engine.get_main_loop() as SceneTree
	if tree != null: tree.root.content_scale_factor = ui_scale
	if DisplayServer.get_name() == "headless": return
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED)
	if not fullscreen:
		var usable: Vector2i = DisplayServer.screen_get_usable_rect().size
		var size: Vector2i = RESOLUTIONS[resolution_index]
		size = Vector2i(mini(size.x,usable.x),mini(size.y,usable.y))
		DisplayServer.window_set_size(size)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if vsync else DisplayServer.VSYNC_DISABLED)
