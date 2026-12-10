extends SceneTree
const Weather = preload("res://scripts/world/weather/weather_simulation.gd")
const Runtime = preload("res://scripts/core/weather_runtime.gd")
const Shelter = preload("res://scripts/core/shelter_state.gd")
const ObjectData = preload("res://scripts/interaction/world_object.gd")
const Group = preload("res://scripts/core/survivor_simulation.gd")
const Home = preload("res://scripts/core/shelter_runtime.gd")
const World = preload("res://scripts/core/world_runtime.gd")
const Location = preload("res://scripts/world/location_state.gd")
const State = preload("res://scripts/characters/survivor_state.gd")
const Context = preload("res://scripts/characters/needs/needs_context.gd")
const Clock = preload("res://scripts/core/game_clock.gd")
var failures: int = 0

func _initialize() -> void:
	test_weather()
	test_wind()
	test_runtime()
	print("Weather tests: failures=",failures)
	quit(0 if failures == 0 else 1)

func test_weather() -> void:
	var a := Weather.new(42)
	var b := Weather.new(42)
	check(a.front == "blizzard" and a.daylight == 0.0,"opening storm at night")
	var fronts: Dictionary = {}
	var noon: float = 0.0
	for minute in range(1,43201):
		var last_temp: float = a.temperature
		var last_snow: float = a.snowfall
		check(a.step(minute) and b.step(minute),"sequential tick")
		check(absf(a.temperature-last_temp) < 0.5 and absf(a.snowfall-last_snow) <= 0.036,"smooth fronts")
		check(a.temperature >= -35.0 and a.temperature <= -2.0 and a.snow_depth_cm >= 0.0 and a.snow_depth_cm <= 80.0,"bounded winter")
		fronts[a.front] = true
		if minute == 720: noon = a.daylight
		if minute == 1440: check(a.daylight == 0.0,"midnight")
	check(noon > 0.0 and fronts.size() >= 3,"daylight and changing fronts")
	check(a.snapshot() == b.snapshot(),"30-day reproducibility")
	check(not a.step(43200) and not a.step(43202),"duplicate/skipped tick rejected")

func test_wind() -> void:
	var calm := Shelter.new()
	var storm := Shelter.new()
	for w in [calm,storm]:
		w.add_room("room",20.0)
		w.outside_temperature = -15.0
		var o := ObjectData.new()
		o.id = "window"
		o.kind = "window"
		o.room_id = "room"
		o.opened = true
		w.add_object(o)
	storm.wind = 1.0
	for i in range(30):
		calm.step_minute()
		storm.step_minute()
	check(storm.room("room")["temperature"] < calm.room("room")["temperature"],"wind accelerates loss")
	check(storm.exposed_temperature() < calm.exposed_temperature(),"outdoor cold")

func test_runtime() -> void:
	var clock := Clock.new()
	var group := Group.new()
	var home := Home.new()
	var world := World.new()
	var runtime := Runtime.new()
	group.bind_clock(clock)
	home.bind_group(group)
	world.bind_group(group,home,null,1)
	check(runtime.bind_group(group,home,5),"weather bound after other adapters")
	home.shelter.add_room("entry",20.0)
	var s := State.new()
	s.survivor_id = "a"
	var c := Context.new()
	group.register_survivor(s,c)
	home.register_actor(s,c)
	world.register_actor(s,c)
	home.actions.set_location("a","entry")
	var loc := Location.new()
	loc.id = "shop"
	loc.title = "Shop"
	loc.discovered = true
	loc.travel_minutes = 2
	world.expeditions.add_location(loc)
	clock.advance(1.0)
	check(home.shelter.outside_temperature == runtime.weather.temperature,"weather before shelter")
	check(loc.site.environment.wind == home.shelter.wind and loc.site.environment.daylight == home.shelter.daylight,"sites synchronized")
	check(c.ambient_temperature == home.shelter.room("entry")["temperature"],"indoor context uses room")
	var trip: String = world.depart("shop",["a"])
	check(not trip.is_empty(),"depart")
	clock.advance(1.0)
	check(c.ambient_temperature == home.shelter.exposed_temperature(),"traveller exposed to wind")
	clock.toggle_tactical_pause()
	var before := runtime.weather.snapshot()
	clock.advance(100.0)
	check(runtime.weather.snapshot() == before,"pause")
	clock.toggle_tactical_pause()
	clock.set_speed(4)
	clock.advance(2.0)
	check(runtime.weather.current_minute == 10,"speed x4")
	var reference := Weather.new(5)
	for minute in range(1,11): reference.step(minute)
	check(reference.snapshot() == runtime.weather.snapshot(),"speed invariant weather")
	runtime.free()
	world.free()
	home.free()
	group.free()
	clock.free()

func check(ok: bool,label: String) -> void:
	if not ok:
		failures += 1
		push_error(label)
