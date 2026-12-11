extends SceneTree
const Portraits = preload("res://scripts/ui/portrait_library.gd")
const Catalog = preload("res://scripts/characters/portrait_catalog.gd")
const UI = preload("res://scripts/ui/survival_theme.gd")
const Art = preload("res://scripts/ui/menu_art.gd")
const CityMap = preload("res://scripts/ui/city_map.gd")
const CityData = preload("res://scripts/ui/city_map_data.gd")
const Menu = preload("res://scenes/ui/main_menu.tscn")
const Gameplay = preload("res://scenes/ui/gameplay_ui.tscn")
const Roster = preload("res://scripts/characters/starting_roster.gd")
const Framing = preload("res://scripts/ui/shelter_camera.gd")
const Settings = preload("res://scripts/ui/ui_settings.gd")
const Audio = preload("res://scripts/audio/soundscape.gd")
var failures: int = 0

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	check(Art.texture(Art.BACKGROUND) != null,"background imported")
	check(Art.texture(Art.LOGO) != null,"logo imported")
	check(Art.texture(Art.MAP) != null,"map imported")
	for kind in Art.LOADING: check(Art.texture(Art.LOADING[kind]) != null,"loading "+kind)
	for sex in Catalog.SEXES:
		for group in Catalog.GROUPS:
			for i in range(1,7):
				var id: String = "%s/%s_%02d" % [sex,group,i]
				check(Portraits.texture(id) != null,"portrait "+id)
	for seed_value in range(100):
		var r := Roster.new(seed_value)
		var seen: Dictionary = {}
		for i in range(r.size()):
			var p = r.member(i)
			var id: String = p.appearance["portrait_id"]
			check(not seen.has(id),"unique portrait in roster")
			seen[id] = true
	check(UI.build().has_stylebox("hover","Button"),"theme hover")
	check(Audio.WIND.get_length() > 0.0 and Audio.MENU_MUSIC.get_length() > 0.0 and Audio.HOME_MUSIC.get_length() > 0.0,"imported soundtrack and wind")
	check(Audio.wind_level("home",0.8) < Audio.wind_level("site",0.8),"shelter muffles wind")
	check(Audio.wind_level("site",1.0) > Audio.wind_level("site",0.0),"weather changes wind volume")
	var audio_settings := Settings.new()
	audio_settings.effects_volume = 0.0
	audio_settings.apply_audio()
	check(AudioServer.is_bus_mute(AudioServer.get_bus_index("Effects")),"effects mute")
	check(AudioServer.get_bus_send(AudioServer.get_bus_index("Wind")) == "Effects","wind routes to effects")
	audio_settings.effects_volume = 0.8
	audio_settings.apply_audio()
	check(UI.build().get_stylebox("normal","Button") is StyleBoxTexture,"nine-slice button")
	for state in ["normal","hover","active","disabled","panel","danger"]:
		check(UI.metal(state).texture != null,"metal asset "+state)
	check(UI.heading_font().base_font != null and UI.CLICK != null and UI.SWITCH != null,"bundled typography and sound")
	check(UI.build().default_font_size >= 22 and UI.font().multichannel_signed_distance_field,"readable MSDF theme")
	check(Settings.RESOLUTIONS[Settings.DEFAULT_RESOLUTION_INDEX] == Vector2i(1920,1080),"FHD default")
	var camera := Camera3D.new()
	root.add_child(camera)
	Framing.reset(camera)
	check(camera.fov == Framing.DEFAULT_FOV and absf(camera.rotation_degrees.x) < 10.0,"low cutaway camera")
	check(Framing.compatible_rotation(camera.rotation) and not Framing.compatible_rotation(Vector3(deg_to_rad(-35.0),0,0)),"old camera migration")
	for i in range(30): Framing.zoom(camera,-1)
	check(camera.fov == Framing.MIN_FOV,"zoom lower bound")
	for i in range(30): Framing.zoom(camera,1)
	check(camera.fov == Framing.MAX_FOV,"zoom upper bound")
	camera.free()
	check(Art.texture("res://assets/ui/icons/resources/meal.svg") != null,"resource icon imported")
	var menu = Menu.instantiate()
	root.add_child(menu)
	check(menu.page_name == "main","main")
	menu.show_campaign()
	check(menu.page_name == "campaign","campaign page")
	menu.difficulty_selected = "hard"
	menu.roster = Roster.new(42)
	menu.show_roster()
	check(menu.page_name == "roster" and menu.roster.size() == 4,"roster page")
	var old: Dictionary = menu.roster.member(1).to_dict()
	menu.roster.reroll(0)
	check(menu.roster.member(1).to_dict() == old,"single reroll")
	menu.show_houses()
	check(menu.chosen_house == "preview_house","single shelter auto selected")
	menu._select_house("preview_house")
	menu.show_confirm()
	check(menu.page_name == "confirm","confirmation reachable")
	menu.show_intro()
	check(menu.page_name == "intro" and menu.intro_index == 0,"campaign intro starts")
	menu._intro_next()
	check(menu.intro_index == 1,"intro advances")
	menu._intro_back()
	menu._intro_back()
	check(menu.page_name == "confirm","intro back preserves setup")
	check(menu.roster.size() == 4 and menu.chosen_house == "preview_house" and menu.difficulty_selected == "hard","setup retained")
	menu.show_houses()
	check(menu.page_name == "houses" and menu.campaign_available,"campaign launch available")
	for id in ["video","audio","controls","game"]:
		menu._select_settings(id)
		check(menu.page_name == "settings","settings "+id)
	menu.show_about()
	menu.show_main()
	root.remove_child(menu)
	menu.free()
	var hud = Gameplay.instantiate()
	root.add_child(hud)
	var selected: Array[String] = ["a"]
	hud.update_hud({"meal":3},[{"id":"a","name":"Алексей","health":80.0,"task":"Отдых"}],"12:00",-15.0,30,"Выжить",selected)
	check(hud._actor_buttons.has("a") and hud._resource_values["meal"].text == "3","real HUD data")
	check(hud._actor_buttons["a"].custom_minimum_size.x >= 200 and hud._resource_values["meal"].get_theme_font_size("font_size") >= 24,"large HUD")
	hud.show_inventory({"meal":3})
	hud.show_dossier({"first_name":"Алексей","age":30},{"health":80.0})
	check(CityData.locations().size() == 12,"all authored locations")
	for loc in CityData.locations():
		var center := Vector2.ZERO
		for p in CityMap.normalized_polygon(loc): center += p
		center /= float(loc["silhouette"].size())
		check(CityMap.hit_at_normalized(center) == loc["id"],"map polygon hit "+str(loc["name"]))
	check(CityMap.hit_at_normalized(Vector2(-0.1,0.5)).is_empty(),"outside map")
	check(CityData.runtime_id("9e1e2480-a65c-434f-afa8-ed72b63ee4a7",{"preview_shop":{}}) == "preview_shop","preview shop mapping")
	hud.show_map([],[])
	check(is_instance_valid(hud._city_map),"interactive map constructed")
	hud._city_map.set_selected("79c88138-3021-45bd-8bf1-7fc26af3c260")
	check(hud._city_map.selected_id == "79c88138-3021-45bd-8bf1-7fc26af3c260","shelter selection")
	hud.show_journal([])
	var graph := {"title":"Незнакомец","subtitle":"Разговор","portrait":"","pages":{"root":{"question":"","lines":["Длинная реплика"],"choices":[{"label":"Узнать больше","next":"past"}]},"past":{"question":"Что случилось?","lines":["Ответ"],"choices":[{"label":"Помочь","action":"refugee:r:aid","enabled":true,"minutes":15,"detail":"Бинт"}]}}}
	hud.show_dialogue("a","Алексей",graph)
	check(hud._window_name == "dialogue","dialogue window")
	hud.show_dialogue("a","Алексей",graph,"past")
	var requests := []
	hud.action_requested.connect(func(actor,action,append): requests.append([actor,action,append]))
	hud._dialogue_action("a","refugee:r:aid")
	check(requests == [["a","refugee:r:aid",false]] and hud._window_name.is_empty(),"dialogue uses actual order")
	hud.show_pause()
	hud.show_loading("Загрузка",0.5)
	hud.show_context("a","Шкаф",[{"id":"search","label":"Обыскать","enabled":true}],Vector2.ZERO)
	hud.close_context()
	hud.close_window()
	root.remove_child(hud)
	hud.free()
	print("UI tests: failures=",failures)
	quit(0 if failures == 0 else 1)

func check(ok: bool,label: String) -> void:
	if not ok:
		failures += 1
		push_error(label)
