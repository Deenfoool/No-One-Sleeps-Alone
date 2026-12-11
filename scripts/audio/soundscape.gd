extends Node
## Presentation-only audio: never advances or consumes the simulation RNG.
const WIND = preload("res://assets/audio/ambience/wind.ogg")
const MENU_MUSIC = preload("res://assets/audio/music/menu.ogg")
const HOME_MUSIC = preload("res://assets/audio/music/home.ogg")
const SILENT_DB := -60.0
const MUSIC_DB := -15.0
const GUST_MIN := 15.0
const GUST_MAX := 45.0
var context: String = "menu"
var wind_strength: float = 0.85
var _wind: AudioStreamPlayer
var _gust: AudioStreamPlayer
var _music: AudioStreamPlayer
var _lowpass: AudioEffectLowPassFilter
var _rng := RandomNumberGenerator.new()
var _gust_wait: float = 20.0
var _gust_age: float = -1.0
var _gust_duration: float = 5.0
var _active_context: String = ""
var _music_wait: float = 0.0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_rng.randomize()
	_ensure_bus("Music","Master")
	_ensure_bus("Effects","Master")
	var wind_bus := _ensure_bus("Wind","Effects")
	_lowpass = AudioEffectLowPassFilter.new()
	_lowpass.cutoff_hz = 9000.0
	AudioServer.add_bus_effect(wind_bus,_lowpass)
	_wind = _player("WinterWind","Wind",_loop(WIND))
	_gust = _player("WindGust","Wind",_loop(WIND))
	_music = _player("Score","Music",MENU_MUSIC)
	_music.finished.connect(_music_finished)
	if DisplayServer.get_name() == "headless":
		set_process(false)
		return
	_wind.play()
	_gust_wait = _rng.randf_range(GUST_MIN,GUST_MAX)

func _ensure_bus(bus_name: String,send: String) -> int:
	var index := AudioServer.get_bus_index(bus_name)
	if index < 0:
		AudioServer.add_bus()
		index = AudioServer.bus_count-1
		AudioServer.set_bus_name(index,bus_name)
	AudioServer.set_bus_send(index,send)
	return index

func _loop(source: AudioStreamOggVorbis) -> AudioStreamOggVorbis:
	var stream := source.duplicate() as AudioStreamOggVorbis
	stream.loop = true
	return stream

func _player(node_name: String,bus_name: String,stream: AudioStream) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.name = node_name
	player.bus = bus_name
	player.stream = stream
	player.volume_db = SILENT_DB
	add_child(player)
	return player

func set_context(next: String,strength: float) -> void:
	if next not in ["menu","home","site"]: return
	context = next
	wind_strength = clampf(strength,0.0,1.0)

static func wind_level(where: String,strength: float) -> float:
	var outside := lerpf(-37.0,-17.0,clampf(strength,0.0,1.0))
	return outside-12.0 if where == "home" else outside

func _process(delta: float) -> void:
	var blend := 1.0-exp(-delta*1.6)
	var level := wind_level(context,wind_strength)
	_wind.volume_db = lerpf(_wind.volume_db,level,blend)
	_lowpass.cutoff_hz = lerpf(_lowpass.cutoff_hz,1600.0 if context == "home" else 9000.0,blend)
	_update_gust(delta,level)
	_update_music(delta)

func _update_gust(delta: float,level: float) -> void:
	if _gust_age < 0.0:
		_gust_wait -= delta
		if _gust_wait <= 0.0:
			_gust_age = 0.0
			_gust_duration = _rng.randf_range(4.0,8.0)
			_gust.pitch_scale = _rng.randf_range(0.82,1.08)
			_gust.volume_db = SILENT_DB
			_gust.play(_rng.randf_range(0.0,maxf(0.0,WIND.get_length()-1.0)))
		return
	_gust_age += delta
	var envelope := sin(PI*clampf(_gust_age/_gust_duration,0.0,1.0))
	_gust.volume_db = lerpf(SILENT_DB,level+lerpf(-11.0,2.0,wind_strength),envelope)
	if _gust_age >= _gust_duration:
		_gust.stop()
		_gust_age = -1.0
		_gust_wait = _rng.randf_range(GUST_MIN,GUST_MAX)

func _update_music(delta: float) -> void:
	if _active_context != context:
		if _music.playing:
			_music.volume_db = move_toward(_music.volume_db,SILENT_DB,delta*24.0)
			if _music.volume_db > SILENT_DB+0.1: return
			_music.stop()
		_active_context = context
		_music_wait = 0.0 if context == "menu" else _rng.randf_range(8.0,16.0)
	if _music.playing:
		var target := MUSIC_DB if context == "menu" else MUSIC_DB-5.0
		_music.volume_db = move_toward(_music.volume_db,target,delta*12.0)
		return
	_music_wait -= delta
	if _music_wait > 0.0: return
	var source: AudioStreamOggVorbis = HOME_MUSIC if context == "home" else MENU_MUSIC
	var stream := source.duplicate() as AudioStreamOggVorbis
	stream.loop = context == "menu"
	_music.stream = stream
	_music.volume_db = SILENT_DB
	_music.play()

func _music_finished() -> void:
	_music_wait = 0.0 if context == "menu" else _rng.randf_range(25.0,55.0)
