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
const ReferenceCamera = preload("res://scripts/ui/reference_house_camera.gd")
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
	check(UI.build().get_stylebox("normal","Button") is StyleBoxFlat,"shared graphite button theme")
	var field_focus:=UI.build().get_stylebox("focus","LineEdit") as StyleBoxFlat
	check(field_focus!=null and field_focus.bg_color.a==0.0,"focused input preserves field content")
	for state in ["normal","hover","active","disabled","panel","danger"]:
		check(UI.metal(state).texture != null,"metal asset "+state)
		var texture:Image=UI.metal(state).texture.get_image()
		check(texture.get_pixel(int(texture.get_width()*.78),int(texture.get_height()*.72)).r>.025,"metal border paths do not fill the panel with black triangles "+state)
	check(UI.heading_font().base_font != null and UI.CLICK != null and UI.SWITCH != null,"bundled typography and sound")
	check(UI.build().default_font_size >= 22 and UI.font().multichannel_signed_distance_field,"readable MSDF theme")
	check(UI.font().generate_mipmaps and UI.font().msdf_size==64,"consistent font rendering")
	check(UI.font().has_char("Ж".unicode_at(0)) and UI.heading_font().has_char("Я".unicode_at(0)),"bundled Cyrillic glyphs")
	check(UI.numeric_font().base_font==UI.font(),"numeric font uses bundled face")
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
	ReferenceCamera.reset(camera)
	check(absf(camera.rotation_degrees.x)<3 and absf(camera.rotation_degrees.y)>10,"reference low oblique camera")
	check(camera.position.is_equal_approx(ReferenceCamera.TARGET+ReferenceCamera.OFFSET),"reference composition")
	for i in range(40):ReferenceCamera.zoom(camera,-1)
	check(camera.fov==ReferenceCamera.MIN_FOV,"reference zoom minimum")
	for i in range(40):ReferenceCamera.zoom(camera,1)
	check(camera.fov==ReferenceCamera.MAX_FOV,"reference zoom maximum")
	ReferenceCamera.focus(camera,Vector3(4,.6,.5))
	check(camera.fov==ReferenceCamera.FOV and camera.position.distance_to(Vector3(4,2.05,.5))>10,"actor focus preserves perspective")
	camera.free()
	check(Art.texture("res://assets/ui/icons/resources/meal.svg") != null,"resource icon imported")
	var menu = Menu.instantiate()
	root.add_child(menu)
	check(menu.page_name == "main","main")
	check(menu.page.find_child("MainNewGame",true,false) is Button and menu.page.find_child("MainSettings",true,false) is Button,"main navigation exposes working entry points")
	menu.show_campaign()
	check(menu.page_name == "campaign","campaign page")
	menu.difficulty_selected = "hard"
	menu.roster = Roster.new(42)
	menu.show_roster()
	check(menu.page_name == "roster" and menu.roster.size() == 4,"roster page")
	var roster_columns:=menu.page.find_child("RosterColumns",true,false) as BoxContainer
	var original_menu_size:Vector2=menu.size
	menu.size=Vector2(900,720);menu._layout_page()
	check(roster_columns!=null and roster_columns.vertical,"roster stacks in narrow layout")
	menu.size=Vector2(1920,1080);menu._layout_page()
	check(roster_columns!=null and not roster_columns.vertical,"roster preserves desktop columns")
	menu.size=original_menu_size;menu._layout_page()
	var old: Dictionary = menu.roster.member(1).to_dict()
	var reroll := menu.page.find_child("RosterReroll",true,false) as Button
	check(reroll!=null,"roster replacement button")
	if reroll!=null: reroll.pressed.emit()
	check(menu.roster.member(1).to_dict() == old,"single reroll")
	var tab := menu.page.find_child("RosterTab_story",true,false) as Button
	var current_avatar := menu.page.find_child("RosterAvatar",true,false)
	check(tab!=null and current_avatar!=null,"roster biography and preview exist")
	if tab!=null: tab.pressed.emit()
	check(menu._roster_view_state.get("tab")=="story" and menu.page.find_child("RosterAvatar",true,false)==current_avatar,"tab switch preserves 3D preview")
	var member_button := menu.page.find_child("RosterMember_1",true,false) as Button
	if member_button!=null: member_button.pressed.emit()
	check(menu.selected==1 and menu._roster_view_state.get("tab")=="story","member selection preserves active tab")
	var preview_script = preload("res://scripts/ui/avatar_preview.gd")
	var previews := menu.find_children("*", "VBoxContainer", true, false)
	check(previews.any(func(node): return node.get_script() == preview_script), "roster embeds a 3D preview")
	check(menu.find_children("*", "HSlider", true, false).is_empty(), "roster has no appearance sliders")
	menu.show_houses()
	check(menu.chosen_house.is_empty(),"multiple authored houses require an explicit choice")
	menu._select_house("village_cottage")
	check(menu.chosen_house == "village_cottage","new cottage is selectable")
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
		check(menu.page.find_child("SettingsTab_"+id,true,false) is Button and menu.page.find_child("SettingsApply",true,false) is Button,"settings navigation and apply "+id)
	menu._select_settings("audio")
	var settings_columns:=menu.page.find_child("SettingsColumns",true,false) as BoxContainer
	menu.size=Vector2(900,720);menu._layout_page()
	check(settings_columns!=null and settings_columns.vertical,"settings stack on narrow viewport")
	menu.size=original_menu_size;menu._layout_page()
	var master := menu.page.find_child("MasterVolume",true,false) as HSlider
	var music := menu.page.find_child("MusicVolume",true,false) as HSlider
	var effects := menu.page.find_child("EffectsVolume",true,false) as HSlider
	check(master != null and music != null and effects != null,"all three volume sliders exist")
	if master != null:
		var previous_master: float = menu.settings.master_volume
		master.value = 0.42
		check(is_equal_approx(menu.settings.master_volume,0.42),"master slider changes actual setting")
		master.value = previous_master
	menu.show_about()
	menu.show_main()
	root.remove_child(menu)
	menu.free()
	var hud = Gameplay.instantiate()
	root.add_child(hud)
	var selected: Array[String] = ["a"]
	hud.update_hud({"meal":3},[{"id":"a","name":"Алексей","health":80.0,"task":"Отдых"}],"12:00",-15.0,30,"Выжить",selected)
	check(hud._actor_buttons.has("a") and hud._resource_values["meal"].text == "3","real HUD data")
	check(hud._actor_buttons["a"].custom_minimum_size.x >= 180 and hud._resource_values["meal"].get_theme_font_size("font_size") >= 23,"readable compact HUD")
	for dimensions in [Vector2(1920,1080),Vector2(1600,900),Vector2(1280,720),Vector2(2560,1080),Vector2(3440,1440)]:
		hud.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT);hud.size=dimensions
		await process_frame;await process_frame;await process_frame
		check(hud._hud.get_global_rect().end.y<=dimensions.y+.5,"HUD stays above bottom at "+str(dimensions))
		var reference=hud._reference
		var ratio:float=minf(dimensions.x/1672.0,dimensions.y/940.5)
		var left:float=(dimensions.x-1672.0*ratio)*.5
		check(absf(hud._hud.size.y-104*ratio)<1,"compact bottom rail proportions")
		check(reference.action_buttons.map.button.position.is_equal_approx(Vector2(1385,8)*ratio+Vector2(left,0)),"map aligned with action rail")
		check(reference.time_bar.position.is_equal_approx(Vector2(454,-38)*ratio+Vector2(left,0)),"raised campaign clock")
		check(reference.resource_panel.get_global_rect().end.x<reference.portrait_scroll.get_global_rect().position.x,"resources and portraits do not overlap")
		check(reference.portrait_scroll.get_global_rect().end.x<reference.action_buttons.tasks.button.get_global_rect().position.x,"portraits leave action buttons clear")
		for b in hud._hud.find_children("*","Button",true,false):
			check(b.get_global_rect().end.y<=dimensions.y+.5,"bottom controls remain visible: "+b.text)
	hud.size=Vector2(1920,1080)
	await process_frame;await process_frame
	var view=hud._reference
	check(view.resources.columns==7 and view.resource_values.size()==7 and view.resource_values.has("wood"),"seven live resources including firewood")
	check(view.time_label.text=="12:00" and "15" in view.weather_label.text,"live time and weather")
	check(view.card_parts.a.name.text=="Алексей" and view.card_parts.a.task.text=="отдыхает","real name and action on portrait")
	check(is_equal_approx(view.card_parts.a.health.value,80.0),"portrait health follows state")
	var signals_seen:Array=[]
	hud.map_requested.connect(func():signals_seen.append("map"))
	hud.journal_requested.connect(func():signals_seen.append("journal"))
	hud.pause_requested.connect(func():signals_seen.append("pause"))
	hud.speed_requested.connect(func(rate):signals_seen.append(rate))
	view.action_buttons.map.button.pressed.emit();view.action_buttons.journal.button.pressed.emit();view.pause_button.pressed.emit()
	for rate in [1,2,4]:view.speed_buttons[rate].pressed.emit()
	check(signals_seen==["map","journal","pause",1,2,4],"reference controls emit original gameplay signals")
	view.action_buttons.tasks.button.pressed.emit()
	check(hud._window_name=="tasks","task button opens live goals")
	hud.close_window()
	var roster:Array=[]
	for i in range(6):roster.append({"id":"person"+str(i),"name":"Персонаж "+str(i),"health":35 if i==0 else 90,"task":"Готовить еду"})
	hud.update_hud({"meal":9},roster,"Д1 14:35 · ПАУЗА · ×4",7,24,"Цель",selected)
	await process_frame;await process_frame
	check(view.card_parts.person0.alert.text=="РАНЕН" and view.card_parts.person0.task.text=="готовит" and view.card_parts.person1.task.text=="готовит","injury is separate from ongoing task")
	check(view.time_label.text=="14:35" and view.day_label.text=="День 1" and "24 дня" in view.evacuation.text,"campaign clock uses simulation values")
	check(view.portraits.size.x>view.portrait_scroll.size.x and view.actor_buttons.size()==6,"large rosters scroll without hiding members")
	check(view.resource_values.meal.text=="9","resource values refresh without rebuilding host aliases")
	var original= view.actor_buttons.person0
	roster[0]["flags"]=["severe_cold"]
	roster[0]["critical"]="Сильное переохлаждение"
	roster[0]["shortcut"]="1"
	roster[0]["action"]={"phase":"work","duration":20,"remaining":5,"token":"person0:1","kind":"work","action_id":"stove|recipe:cook_meals|0"}
	roster.append({"id":"new","name":"Новый","health":100,"task":"Ожидание"})
	hud.update_hud({"meal":1},roster,"Д1 14:36 · ×1",-15,24,"Цель",selected,{"meal":8})
	check(view.actor_buttons.person0==original,"adding a recruit preserves previous cards")
	check(view.card_parts.person0.alert.text=="ЗАМЕРЗАЕТ" and view.card_parts.person0.key.text=="1","actual critical state and bound shortcut")
	check(view.card_parts.person0.condition_icon.visible and view.card_parts.person0.severity_strip.color==UI.RED,"critical condition has icon and severity strip")
	check(view.card_parts.person0.progress.visible and is_equal_approx(view.card_parts.person0.progress.value,75.0),"actual work progress from remaining duration")
	roster[0]["action"]["action_id"]="bench|recipe:split_firewood|0"
	roster[1]["action"]={"phase":"work","duration":1,"remaining":1,"token":"person1:1","kind":"interact","action_id":"lamp|switch_on|0"}
	hud.update_hud({"meal":1},roster,"Д1 14:36 · ×1",-15,24,"Цель",selected,{"meal":8})
	check(view.card_parts.person0.task.text=="рубит дрова" and view.card_parts.person1.task.text=="включает","actual action IDs distinguish firewood work and switch")
	check(view.warning_button.visible and view.warnings.size()>=2,"critical and reserve alerts share one summary")
	view.warning_button.pressed.emit()
	check(hud._window_name=="tasks","alert opens full live details")
	var task_body:=hud._window.find_child("LiveTasksBody",true,false) as VBoxContainer
	var task_window=hud._window
	var old_task_snapshot:Array=view._tasks_snapshot.duplicate(true)
	hud.update_hud({"meal":2},roster,"Д1 14:37 · ×1",-15,24,"Новая цель",selected,{"meal":8})
	check(task_body!=null and hud._window==task_window and view._tasks_snapshot!=old_task_snapshot,"open task window updates without reopening")
	hud.close_window()
	hud.show_inventory({"meal":3})
	hud.show_dossier({"id":"a","first_name":"Алексей","age":30},{"health":80.0},[],{"priorities":{"cooking":2}})
	var dossier_model=preload("res://scripts/ui/dossier_model.gd")
	check(dossier_model.vital("pain",80)["color"]==UI.RED and dossier_model.vital("health",80)["color"]==UI.GREEN,"pain and health have opposite severity")
	var health_value:Label=hud._dossier_parts["overview"]["vitals"]["health"]["value"]
	hud.refresh_dossier("a",{"health":42.0,"body_temperature":34.0},[],{"task":"Отдыхает"})
	check(health_value.text=="42 / 100" and hud._dossier_parts["overview"]["vitals"]["health"]["value"]==health_value,"dossier live values preserve controls")
	check(not hud._dossier_parts["overview"]["vitals"]["energy"]["bar"].visible,"unknown vital is not rendered as depleted")
	hud.refresh_dossier("a",{"health":42.0},[],{"decision":"Приказ игрока · идёт","queue_labels":["Починить печь"],"ai_enabled":true})
	check(hud._dossier_parts["policy"]["decision"].text=="Приказ игрока · идёт" and hud._dossier_parts["policy"]["queue"].get_child_count()==1,"dossier live decision and queued action")
	check(hud._window.find_child("DossierTab4",true,false)!=null,"separate history tab")
	var timeline:Array=dossier_model.timeline({"life_log":[{"minute":12,"text":"Первое"}],"memories":[{"learned_minute":30,"kind":"comfort"}]})
	check(timeline.size()==2 and timeline[0]["minute"]==30,"mixed history newest first")
	var duty_events: Array = []
	hud.duty_changed.connect(func(actor,job,priority): duty_events.append([actor,job,priority]))
	var duty_tab := hud._window.find_child("DossierTab1",true,false) as Button
	check(duty_tab != null,"separate duties tab")
	if duty_tab != null:
		duty_tab.pressed.emit()
		var old_priority := hud._window.find_child("Priority_cooking_2",true,false) as Button
		var new_priority := hud._window.find_child("Priority_cooking_1",true,false) as Button
		check(old_priority != null and old_priority.button_pressed,"saved priority reflected")
		check(new_priority != null and new_priority.is_visible_in_tree(),"priority controls visible on duties tab")
		if new_priority != null: new_priority.pressed.emit()
		check(duty_events == [["a","cooking",1]],"direct priority emits original duty contract")
	var matrix_data:Dictionary={"actors":[{"id":"a","name":"Алексей","alive":true,"ai_enabled":true,"autonomous":true,"priorities":{"cooking":2},"jobs":{"cooking":{"skill":"8","reason":"Работа доступна."}}}],"guard_supported":false,"stock":{"meal":2},"targets":{"meal":8,"water":6,"wood":3,"fuel":2}}
	hud.show_duties(matrix_data)
	var cell:=hud._window.find_child("DutyCell_a_cooking",true,false) as Button
	var guard:=hud._window.find_child("DutyCell_a_guard",true,false) as Button
	check(cell!=null and cell.text=="2" and guard!=null and guard.disabled,"group priorities and unsupported guard")
	if cell!=null:cell.pressed.emit()
	check(duty_events.back()==["a","cooking",3],"group priority emits original contract")
	matrix_data["actors"][0]["priorities"]["cooking"]=3
	hud.refresh_duties(matrix_data)
	check(hud._window.find_child("DutyCell_a_cooking",true,false)==cell and cell.text=="3","live refresh retains matrix controls")
	var item_art = preload("res://scripts/ui/item_art.gd")
	var item_catalog = preload("res://scripts/inventory/item_catalog.gd")
	for item_id in item_catalog.ITEMS:
		check(item_art.texture(item_id) != null,"inventory illustration "+item_id)
	var inventory_panel=preload("res://scripts/ui/inventory_panel.gd")
	check(inventory_panel.load_color(8000,10000)==UI.AMBER and inventory_panel.load_color(10000,10000)==UI.RED and inventory_panel.load_color(7999,10000)==UI.GREEN,"load severity boundaries")
	check(item_art.condition("knife_worn")=="Изношено" and item_art.condition_color("knife_broken")==UI.RED and item_art.condition("water").is_empty(),"item condition reflects catalog IDs")
	check("2.00 кг" in item_art.item_tooltip("water",2),"stack tooltip includes actual mass")
	var inventory_events: Array = []
	hud.personal_inventory_command.connect(func(actor,verb,item,qty,target): inventory_events.append([actor,verb,item,qty,target]))
	var inventory_info := {"name":"Алексей","weight":450,"capacity":10000,"free":9550,"equipment":{"back":"backpack"},"items":{"meal":1},"stock":{"water":3},"peers":[],"at_home":true,"storage_access":true,"usable":true,"satiety":50}
	hud.show_personal_inventory("a",inventory_info)
	var eat := hud._window.find_child("Action_use_meal",true,false) as Button
	check(eat != null and not eat.disabled,"selected food has usable action")
	if eat != null: eat.pressed.emit()
	var stock_tab := hud._window.find_child("InventoryTab_stock",true,false) as Button
	if stock_tab != null: stock_tab.pressed.emit()
	var take := hud._window.find_child("Action_take_water",true,false) as Button
	check(take != null and not take.disabled,"stock item can be taken")
	if take != null: take.pressed.emit()
	check(inventory_events == [["a","use","meal",1,""],["a","take","water",1,""]],"inventory actions preserve command contract")
	hud.show_personal_inventory("a",inventory_info,"Выполнено")
	check(hud._window.find_child("Action_take_water",true,false)!=null,"inventory keeps selection on refresh")
	var quantity:=hud._window.find_child("InventoryQuantity",true,false) as SpinBox
	check(quantity!=null,"quantity picker exists")
	if quantity!=null:quantity.value=2
	var weight_label:=hud._window.find_child("InventorySelectedWeight",true,false) as Label
	check(weight_label!=null and "2.00 кг" in weight_label.text,"selection mass follows quantity")
	var bulk:=hud._window.find_child("Action_take_water",true,false) as Button
	check(bulk!=null and not bulk.disabled,"bulk action is available")
	if bulk!=null:bulk.pressed.emit()
	check(inventory_events.back()==["a","take","water",2,""],"bulk uses existing transaction contract")
	var drag_rules=preload("res://scripts/ui/inventory_rules.gd")
	var payload:Dictionary={"type":"nosa_inventory","actor":"a","source":"stock","item":"water","quantity":2}
	check(drag_rules.drop_command(inventory_info,"a",payload,"items").get("quantity")==2,"drag uses same quantity")
	check(drag_rules.drop_command(inventory_info,"b",payload,"items").is_empty(),"stale actor payload rejected")
	payload["quantity"]=20
	check(drag_rules.drop_command(inventory_info,"a",payload,"items").is_empty(),"overweight drag rejected")
	var equipped_info:=inventory_info.duplicate(true)
	equipped_info["can_unequip"]={"back":false}
	var worn_payload:Dictionary={"type":"nosa_inventory","actor":"a","source":"equipment","item":"back","quantity":1}
	check(drag_rules.drop_command(equipped_info,"a",worn_payload,"items").is_empty(),"loaded backpack cannot be dragged off")
	equipped_info["can_unequip"]["back"]=true
	check(drag_rules.drop_command(equipped_info,"a",worn_payload,"items").get("verb")=="unequip","equipment removal uses original command")
	equipped_info["items"]["water"]=3
	equipped_info["peers"]=[{"id":"b","name":"Друг","free":1000}]
	var peer_payload:Dictionary={"type":"nosa_inventory","actor":"a","source":"items","item":"water","quantity":2}
	check(drag_rules.drop_command(equipped_info,"a",peer_payload,"peer","b").is_empty(),"peer capacity blocks oversized transfer")
	peer_payload["quantity"]=1
	check(drag_rules.drop_command(equipped_info,"a",peer_payload,"peer","b").get("target")=="b","valid peer drop")
	var build_catalog = preload("res://scripts/construction/build_catalog.gd")
	var build_events: Array = []
	hud.construction_command.connect(func(verb,slot,blueprint): build_events.append([verb,slot,blueprint]))
	hud.show_construction([{"slot":"build_a","site":{},"title":"Свободное место","total":0}],build_catalog.ENTRIES,{"boards":3,"cloth":2},"Алексей")
	var bed := hud._window.find_child("Build_bed",true,false) as Button
	var generator := hud._window.find_child("Build_generator",true,false) as Button
	check(bed!=null and not bed.disabled and generator!=null and generator.disabled,"blueprint resource availability")
	check(generator!=null and "Не хватает материалов" in generator.tooltip_text,"blocked blueprint explains missing resources")
	if bed!=null: bed.pressed.emit()
	check(build_events == [["place","build_a","bed"]],"blueprint card emits original build command")
	var preview_button:=hud._window.find_child("Preview_generator",true,false) as Button
	check(preview_button!=null,"blueprint preview selectable even without resources")
	if preview_button!=null:preview_button.pressed.emit()
	check(hud._construction_selection.get("blueprint")=="generator","preview preserves selection without placing")
	var build_root=hud._window
	hud.refresh_construction([{"slot":"build_a","site":{},"title":"Свободное место","total":0}],build_catalog.ENTRIES,{"boards":3,"cloth":2},"Алексей")
	check(hud._window==build_root and hud._construction_selection.get("blueprint")=="generator","construction refresh retains window and blueprint")
	var work_math=preload("res://scripts/construction/construction_state.gd")
	check(work_math.estimated_work_minutes(60,0)==60 and work_math.estimated_work_minutes(60,20)==48,"estimate matches chunk rounding")
	var dressing = preload("res://scripts/house/location_dressing.gd")
	var dressing_parent := Node3D.new()
	root.add_child(dressing_parent)
	var fixture_objects := {"shop_shelf":["storage","Прилавок",Vector2(-3,-2)],"shop_box":["storage","Ящик",Vector2(3,-2)]}
	var site_art := dressing.new().build_site(dressing_parent,"preview_shop",fixture_objects)
	check(site_art.get_meta("category")=="supermarket","site category uses authored alias")
	check(site_art.get_node("Fixture_shop_shelf").position==Vector3(-3,0,-2),"visual fixture retains simulation coordinates")
	check(site_art.find_children("*","CollisionObject3D",true,false).is_empty(),"decoration adds no colliders")
	check(site_art.find_children("*","MeshInstance3D",true,false).size()>30,"site has detailed visual geometry")
	check(dressing.category("afb29dc8-5ca4-4126-aa26-6a1701dd53a3")=="hospital","hospital uses own visual category")
	dressing_parent.queue_free()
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
	check(hud._city_map.expedition_id.is_empty(),"idle map has no phantom expedition marker")
	hud._city_map.set_selected("79c88138-3021-45bd-8bf1-7fc26af3c260")
	check(hud._city_map.selected_id == "79c88138-3021-45bd-8bf1-7fc26af3c260","shelter selection")
	var map_locations := [{"id":"preview_shop","title":"Универсам","discovered":true,"reachable":true,"busy":false,"estimate_minutes":15,"searched":0,"containers":2}]
	var map_people := [{"id":"a","name":"Алексей","available":true,"health":80,"free":9000}]
	hud.show_map(map_locations,map_people)
	var expedition_events: Array = []
	hud.expedition_requested.connect(func(location,members): expedition_events.append([location,members]))
	var map_panel = hud._expedition_panel
	map_panel._choose("9e1e2480-a65c-434f-afa8-ed72b63ee4a7")
	var member_check := hud._window.find_child("MapMember_a",true,false) as CheckBox
	if member_check!=null: member_check.button_pressed = true
	check(not map_panel.depart.disabled,"reachable location and selected group allow departure")
	map_panel.depart.pressed.emit()
	check(expedition_events == [["preview_shop",["a"]]],"map preserves expedition command and alias")
	hud.refresh_map(map_locations,map_people,{"phase":"outbound","location":"preview_shop","title":"Универсам","members":["a"],"remaining":8,"progress":0.5})
	check(map_panel.depart.disabled and hud._city_map.expedition_progress==0.5,"live expedition blocks new departure and updates map")
	check("Группа уже в вылазке" in map_panel.feedback.text,"map explains existing expedition")
	check(map_panel.selected_id=="9e1e2480-a65c-434f-afa8-ed72b63ee4a7","live refresh preserves selection")
	hud.refresh_map(map_locations,map_people,{},"Выход не подключён")
	check(map_panel.depart.disabled and "Выход не подключён" in map_panel.feedback.text,"unsupported house displays actual departure blocker")
	map_panel.depart.pressed.emit()
	check(expedition_events.size()==1,"blocked expedition cannot emit a request")
	hud.show_journal([{"time":"День 1","text":"Старое событие"},{"time":"День 2","text":"Новая вылазка"}])
	var journal_search := hud._window.find_child("JournalSearch",true,false) as LineEdit
	var journal_feed := hud._window.find_child("JournalFeed",true,false) as VBoxContainer
	check(journal_search!=null and journal_feed!=null and journal_feed.get_child_count()==2,"journal displays events")
	check(journal_search!=null and journal_search.clear_button_enabled,"journal search can be cleared")
	if journal_search!=null and journal_feed!=null:
		journal_search.text_changed.emit("вылазка")
		check(journal_feed.get_child_count()==1,"journal search filters actual events")
	var graph := {"title":"Незнакомец","subtitle":"Разговор","portrait":"","pages":{"root":{"question":"","lines":["Длинная реплика"],"choices":[{"label":"Узнать больше","next":"past"}]},"past":{"question":"Что случилось?","lines":["Ответ"],"choices":[{"label":"Помочь","action":"refugee:r:aid","enabled":true,"minutes":15,"detail":"Бинт"}]}}}
	var window_events: Array[String] = []
	hud.window_changed.connect(func(id): window_events.append(id))
	hud.show_dialogue("a","Алексей",graph)
	check(hud._window_name == "dialogue" and window_events.back()=="dialogue","dialogue window signals pause owner")
	var dialogue_next := hud._window.find_child("DialogueChoice_1",true,false) as Button
	check(dialogue_next!=null,"dialogue renders navigation choice")
	if dialogue_next!=null: dialogue_next.pressed.emit()
	var requests := []
	hud.action_requested.connect(func(actor,action,append): requests.append([actor,action,append]))
	var dialogue_decide := hud._window.find_child("DialogueChoice_1",true,false) as Button
	check(dialogue_decide!=null and not dialogue_decide.disabled,"dialogue decision is available")
	if dialogue_decide!=null: dialogue_decide.pressed.emit()
	check(requests == [["a","refugee:r:aid",false]] and hud._window_name.is_empty(),"dialogue uses actual order")
	hud.show_pause()
	check(hud._overlay.size.x < hud.size.x*.65,"pause window is compact")
	var modal_close:=hud._overlay.find_child("WindowClose",true,false) as Button
	var modal_scroll:=hud._overlay.find_child("WindowContentScroll",true,false) as ScrollContainer
	check(modal_close!=null and modal_close.icon!=null and modal_close.custom_minimum_size.x>=44,"consistent modal dismissal")
	check(modal_scroll!=null and modal_scroll.follow_focus,"modal scroll follows keyboard focus")
	hud.show_loading("Загрузка",0.5)
	hud.close_window()
	requests.clear()
	var recipe_action := "stove|recipe:cook_meals|0"
	var recipe_info := {"kind":"stove","actor_name":"Алексей","integrity":80.0,"stock":{"raw_food":2,"water":1}}
	var recipe_actions := [{"id":recipe_action,"label":"Приготовить еду","minutes":22,"enabled":true},{"id":"stove|recipe:boil_water|0","label":"Очистить воду","minutes":20,"enabled":true}]
	hud.show_station("a","Кухня",recipe_info,recipe_actions,Vector2(600,400))
	var cook := hud._context.find_child("Recipe_cook_meals",true,false) as Button
	var boil := hud._context.find_child("Recipe_boil_water",true,false) as Button
	check(cook != null and not cook.disabled and boil != null and boil.disabled,"recipe costs gate production")
	check(boil!=null and "Не хватает:" in boil.tooltip_text,"recipe exposes specific shortages")
	if cook != null: cook.pressed.emit()
	check(requests == [["a",recipe_action,false]] and not is_instance_valid(hud._context),"production uses original action id")
	hud.show_station("a","Печь",{"kind":"heater","actor_name":"Алексей","integrity":100,"on":false,"temperature":5.5,"burn":0,"stock":{"wood":2}},[{"id":"heater|switch_on|0","label":"Включить","minutes":1,"enabled":true}],Vector2.ZERO)
	var switch_on := hud._context.find_child("StationAction_switch_on",true,false) as Button
	check(switch_on != null and not switch_on.disabled,"heater exposes real operation")
	hud.close_context()
	hud.show_context("a","Шкаф",[{"id":"search","label":"Обыскать","enabled":true,"minutes":5},{"id":"closed","label":"Открыть","enabled":false,"reason":"Проём укреплён."}],Vector2.ZERO,"","Алексей")
	await process_frame;await process_frame
	check(hud._context.position.x>0 and hud._context.position.y>0,"context leaves pointer clear")
	var disabled_row:bool=false
	for b in hud._context.find_children("*","Button",true,false):
		if b.text=="Открыть":disabled_row=b.disabled and "Проём укреплён" in b.tooltip_text
	check(disabled_row,"blocked action retains explicit reason")
	var choices: Array=preload("res://scripts/ui/context_actions.gd").unique_actions([{"id":"chair|rest|0","group_key":"chair|rest","enabled":true,"waiting":true},{"id":"chair|rest|1","group_key":"chair|rest","enabled":true,"waiting":false},{"id":"chair|repair|0","group_key":"chair|repair","enabled":true}])
	check(choices.size()==2 and choices[0]["id"]=="chair|rest|1","same action prefers an available seat without losing distinct commands")
	hud.show_context("a","Печь",[{"id":"heater|refuel|0","label":"Подложить дрова","enabled":true,"waiting":true,"cost_text":"Древесина 3/1"}],hud.size-Vector2(5,5))
	await process_frame;await process_frame
	check(hud._context.get_global_rect().end.y<=hud._context_bottom()+1.0 and hud._context.get_global_rect().end.x<hud.size.x,"edge context stays clear of HUD")
	hud.show_context("a","Шкаф",[{"id":"search","label":"Обыскать","enabled":true}],Vector2.ZERO)
	var outside_click:=InputEventMouseButton.new()
	outside_click.button_index=MOUSE_BUTTON_LEFT
	outside_click.pressed=true
	outside_click.position=Vector2(900,600)
	hud._input(outside_click)
	check(not is_instance_valid(hud._context),"context dismisses on outside click")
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
