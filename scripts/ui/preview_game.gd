extends Node3D
@onready var _launch_service: Node = get_node("/root/SessionLaunch")
## Temporary real 3D test scene. Production Blender scenes replace this adapter.
const Session = preload("res://scripts/core/preview_session.gd")
const Rules = preload("res://scripts/core/campaign_rules.gd")
const UI = preload("res://scripts/ui/survival_theme.gd")
const DecisionText = preload("res://scripts/characters/ai/decision_text.gd")
const HUD = preload("res://scenes/ui/gameplay_ui.tscn")
const Menu = preload("res://scenes/ui/main_menu.tscn")
const Items = preload("res://scripts/inventory/item_catalog.gd")
const Recipes = preload("res://scripts/construction/recipe_catalog.gd")
const BuildCatalog = preload("res://scripts/construction/build_catalog.gd")
const Framing = preload("res://scripts/ui/shelter_camera.gd")
const LocationDressing = preload("res://scripts/house/location_dressing.gd")
const SimActor = preload("res://scripts/house/house_actor.gd")
const SimVisual = preload("res://scripts/characters/humanoid_visual.gd")
const VisualMotion = preload("res://scripts/characters/locomotion_policy.gd")
const Atmosphere = preload("res://scripts/house/winter_atmosphere.gd")
var atmosphere := Atmosphere.new()
var session := Session.new()
var hud
var camera := Camera3D.new()
var scenery := Node3D.new()
var pawns: Dictionary = {}
var infected_markers: Dictionary = {}
var selected: Array[String] = []
var zone: String = "home"
var status: Label
var switch_button: Button
var return_button: Button
var settings_menu: Control
var modal_pause: bool = false
var previous_pause: bool = false
var _ready_ok: bool = false
var _confirm: ConfirmationDialog
var _pending_transition: Callable
var _last_autosave_minute: int = 0
var _hud_key: Array = []
var _construction_revision: int = -1
var _displayed_site: String = ""
const LABELS := {"access_storage":"Открыть личный инвентарь у склада","eat":"Поесть","drink":"Попить","drink_dirty":"Пить грязную воду (болезнь!)","recipe:melt_snow":"Растопить снег","recipe:boil_water":"Очистить воду","sleep":"Спать","rest":"Отдыхать","warm":"Погреться","refuel":"Подложить дрова","switch_on":"Включить","switch_off":"Выключить","repair":"Отремонтировать","watch":"Дежурить у окна","open":"Открыть","close":"Закрыть","barricade":"Укрепить досками","unbarricade":"Снять баррикаду","insulate":"Утеплить помещение","radio_check":"Проверить эфир","recipe:cook_meals":"Приготовить еду","recipe:saw_boards":"Распилить доски","recipe:split_firewood":"Нарубить дрова","recipe:make_bandage":"Сделать бинт","recipe:salvage_components":"Разобрать металл","search":"Обыскать"}

func _ready() -> void:
	var data: Dictionary = _launch_service.pending.duplicate(true)
	_launch_service.pending.clear()
	if not _launch_service.valid(data):
		_fail("Нет корректных данных сессии.")
		return
	add_child(session)
	if not session.restore(data):
		_fail("Не удалось восстановить кампанию из сохранения.")
		return
	if data.get("version") == 2 and not data.has("state"):
		session.clock.set_tactical_pause(true)
	add_child(scenery)
	add_child(camera)
	Framing.reset(camera)
	camera.current = true
	var env := WorldEnvironment.new()
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color("#19232e")
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("#a5b8cf")
	environment.ambient_light_energy = 0.8
	env.environment = environment
	add_child(env)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-55,-25,0)
	light.light_energy = 1.4
	light.light_color = Color("#e6cfaa")
	add_child(light)
	atmosphere.setup(environment,light)
	var layer := CanvasLayer.new()
	add_child(layer)
	hud = HUD.instantiate()
	layer.add_child(hud)
	var top := HBoxContainer.new()
	top.theme = UI.build()
	top.position = Vector2(16,12)
	layer.add_child(top)
	switch_button = UI.button("ПЕРЕЙТИ К ГРУППЕ",_switch_zone)
	top.add_child(switch_button)
	return_button = UI.button("ВОЗВРАТ ГРУППЫ",_return_group)
	top.add_child(return_button)
	status = UI.label("УБЕЖИЩЕ",15,UI.AMBER)
	top.add_child(status)
	hud.survivor_selected.connect(_select)
	hud.camera_focus_requested.connect(_focus)
	hud.speed_requested.connect(func(speed): session.clock.set_speed(speed); _update_hud())
	hud.pause_requested.connect(_toggle_tactical_pause)
	hud.tutorial_skipped.connect(func(): session.onboarding.skip(); _update_hud())
	hud.personal_inventory_requested.connect(_personal_inventory)
	hud.comfort_requested.connect(func(actor,target):
		if session.comfort_command(actor,target): status.text = "Приказ поддержки принят."
		else: status.text = "Поддержка сейчас недоступна."
		hud.close_window()
		_update_hud())
	hud.personal_inventory_command.connect(_personal_command)
	hud.system_menu_requested.connect(_pause)
	hud.map_requested.connect(_map)
	hud.window_changed.connect(func(id: String): session.clock.presentation_paused = id in ["dialogue","council"])
	hud.construction_requested.connect(_construction_menu)
	hud.factions_requested.connect(_factions_menu)
	hud.council_requested.connect(_council_menu)
	hud.council_gather_requested.connect(_gather_council)
	session.council_resolved.connect(_council_result)
	hud.infrastructure_requested.connect(_infrastructure_menu)
	hud.construction_command.connect(_construction_command)
	hud.journal_requested.connect(func(): hud.show_journal(session.journal.duplicate(true)))
	hud.action_requested.connect(_order)
	session.conversation_ready.connect(_conversation_ready)
	session.home.actions.storage_accessed.connect(_storage_arrived)
	session.conversation_outcome.connect(_show_conversation_outcome)
	hud.expedition_requested.connect(_depart)
	hud.resume_requested.connect(_resume)
	hud.settings_requested.connect(_settings)
	hud.save_requested.connect(_save)
	hud.load_requested.connect(_load)
	hud.main_menu_requested.connect(_menu)
	hud.slot_save_requested.connect(_choose_save)
	hud.slot_load_requested.connect(_choose_load)
	hud.slot_back_requested.connect(_pause)
	hud.duties_requested.connect(_show_duties)
	hud.dossier_requested.connect(_dossier)
	hud.duty_changed.connect(func(actor,job,value):
		if session.home.actions.duties.set_priority(actor,job,value):session._refresh(actor)
		_refresh_duties()
		_refresh_dossier())
	hud.autonomy_changed.connect(func(actor,value):
		if session.actor_zone(actor)!="road" and session.group.ai.set_autonomous(actor,value):session._refresh(actor)
		_refresh_duties()
		_refresh_dossier())
	hud.orders_cancel_requested.connect(func(actor):
		if session.apply_command({"kind":"cancel","actor":actor}):status.text="Приказы отменены."
		_update_hud())
	hud.reserve_changed.connect(func(meals,wood,fuel):
		if session.home.actions.duties.set_targets(meals,wood,fuel):_refresh_home_duties())
	hud.water_target_changed.connect(func(value):
		if session.home.actions.duties.set_water_target(value):_refresh_home_duties())
	hud.combat_mode_changed.connect(func(actor,mode): session.group.ai.set_combat_mode(actor,mode); session._refresh(actor))
	hud.critical_pause_changed.connect(func(value): session.critical.enabled = value)
	session.critical_alert.connect(func(message): status.text = message)
	_confirm = ConfirmationDialog.new()
	_confirm.ok_button_text = "Подтвердить"
	_confirm.cancel_button_text = "Отмена"
	_confirm.confirmed.connect(_confirm_transition)
	layer.add_child(_confirm)
	for p in session.profiles:
		if session.group.get_state(p["id"]).is_alive():
			selected.append(p["id"])
			break
	if data.has("view"):
		var view: Dictionary = data["view"]
		zone = view["zone"]
		if zone=="site" and session.current_site().is_empty():zone="home"
		selected.clear()
		for id in view["selected"]:
			if session.group.get_state(id).is_alive(): selected.append(id)
		# Old saves keep simulation/selection but do not restore the former top-down camera.
		if zone==view["zone"] and Framing.compatible_rotation(view["camera_rotation"]):
			camera.position = view["camera_position"]
			camera.rotation = view["camera_rotation"]
			camera.fov = clampf(view["fov"],Framing.MIN_FOV,Framing.MAX_FOV)
	_rebuild()
	_update_atmosphere()
	_last_autosave_minute = session.clock.elapsed_minutes
	_ready_ok = true
	get_node("/root/Soundscape").set_context(zone,session.weather.weather.wind)
	get_tree().set_auto_accept_quit(false)
	if data.get("version") == 2 and not data.has("state"):
		if not _launch_service.autosave_game(_save_payload()):
			if session.ironman:
				_ready_ok = false
				_fail(_launch_service.last_error)
				return
			status.text = _launch_service.last_error
	if not _launch_service.last_notice.is_empty():
		status.text = _launch_service.last_notice
		_launch_service.last_notice = ""
	_update_hud()

func _exit_tree() -> void:
	if is_inside_tree(): get_tree().set_auto_accept_quit(true)

func _notification(what: int) -> void:
	if what != NOTIFICATION_WM_CLOSE_REQUEST or not _ready_ok: return
	if _confirm.visible: return
	_pause()
	_ask_transition("Сохранить кампанию и выйти?" if session.ironman else "Закрыть игру? Несохранённые изменения будут потеряны.",_exit_application)

func _exit_application() -> void:
	if session.ironman and not _launch_service.autosave_game(_save_payload()):
		status.text = _launch_service.last_error
		hud.show_pause(true,false,_launch_service.last_error)
		return
	get_tree().quit()

func _fail(message: String) -> void:
	_launch_service.last_error = message
	get_tree().change_scene_to_file.call_deferred("res://scenes/ui/main_menu.tscn")

func _process(delta: float) -> void:
	if not _ready_ok: return
	get_node("/root/Soundscape").set_context(zone,session.weather.weather.wind)
	if Rules.remaining_minutes(session.clock.elapsed_minutes) > 0:
		if hud._window_name not in ["dialogue","council"]: session.clock.advance_frame(delta,Rules.DURATION_MINUTES)
	else:
		session.clock.set_tactical_pause(true)
		status.text = "Наступил срок эвакуации. Завершение кампании ещё недоступно."
	if not is_instance_valid(settings_menu) and not modal_pause and not _confirm.visible:
		var direction := Vector3.ZERO
		if Input.is_action_pressed("camera_left"): direction.x -= 1
		if Input.is_action_pressed("camera_right"): direction.x += 1
		if Input.is_action_pressed("camera_up"): direction.y += 1
		if Input.is_action_pressed("camera_down"): direction.y -= 1
		Framing.pan(camera,Vector2(direction.x,direction.y),delta)
	if zone == "site" and session.current_site().is_empty():
		zone = "home"
		_rebuild()
		_update_hud()
		return
	elif zone == "site" and _displayed_site != session.current_site(): _rebuild()
	if (zone == "home" and _construction_revision != session.construction.revision) or pawns.size() != session.profiles.size(): _rebuild()
	for p in session.profiles:
		var id: String = p["id"]
		var node: SimActor = pawns[id]
		var state = session.group.get_state(id)
		var present: bool = session.actor_zone(id) == zone and state.is_alive()
		var pos: Vector2 = session.positions[id]
		var visual := node.get_node("HumanoidVisual") as SimVisual
		visual.injured = state.health<65
		var mode := "run" if session.group.ai.activity(id)=="run" else "walk"
		node.movement_mode = mode
		var target := Vector3(pos.x,0,pos.y)
		var active: Dictionary = session.group.ai.snapshot(id).get("active",{})
		node.interaction = ""
		if active.get("phase","")=="work" and node.position.distance_to(target)<.09:
			var objects: Dictionary = session.site_objects() if zone=="site" else session.home_objects()
			var object_id := str(active.get("target_id",""))
			if objects.has(object_id):
				var point: Vector2 = objects[object_id][2]
				var direction := Vector2(point.x-node.position.x,point.y-node.position.z)
				if direction.length()>.04: node.interaction_yaw=atan2(direction.x,direction.y)
				node.interaction = "interact"
		_present_sim_actor(node,target,present,delta,1.05 if mode=="run" else .85)
	_sync_infected_markers(delta)
	_update_atmosphere()
	_sync_selection_markers()
	_refresh_hud_if_changed()
	_autosave_if_due()

func _autosave_if_due() -> void:
	if modal_pause or session.clock.presentation_paused: return
	var interval: int = 10 if session.ironman else _launch_service.AUTOSAVE_MINUTES
	if session.clock.elapsed_minutes-_last_autosave_minute < interval: return
	_last_autosave_minute=session.clock.elapsed_minutes
	status.text="Автосохранение выполнено." if _launch_service.autosave_game(_save_payload()) else _launch_service.last_error

func _update_atmosphere() -> void:
	if session.weather.weather==null: return
	var reading: bool = is_instance_valid(hud) and hud._window_name in ["dialogue","council"]
	atmosphere.update(session.clock.elapsed_minutes,session.weather.weather.snapshot(),session.clock.is_paused() or reading,float(session.clock.speed),zone=="home")

func _box(parent: Node3D,pos: Vector3,dimensions: Vector3,color: Color) -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	var cube := BoxMesh.new()
	cube.size = dimensions
	mesh.mesh = cube
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mesh.material_override = mat
	parent.add_child(mesh)
	mesh.position = pos
	return mesh

func _tag(parent: Node3D,value: String,pos: Vector3) -> void:
	var l := Label3D.new()
	l.text = value
	l.font = UI.font()
	l.font_size = 36
	l.pixel_size = 0.010
	l.outline_size = 8
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	parent.add_child(l)
	l.position = pos

func _rebuild() -> void:
	_displayed_site = session.current_site() if zone == "site" else ""
	_construction_revision = session.construction.revision
	for child in scenery.get_children():
		scenery.remove_child(child)
		child.queue_free()
	pawns.clear()
	infected_markers.clear()
	var objects: Dictionary = session.site_objects() if zone == "site" else session.home_objects()
	if zone == "site":
		LocationDressing.new().build_site(scenery,session.current_site(),objects)
	else:
		_box(scenery,Vector3(0,-0.1,0),Vector3(11,0.2,9),Color("#77756d"))
		_box(scenery,Vector3(0,1.3,-4.5),Vector3(11,2.6,0.2),Color("#57534e"))
		_box(scenery,Vector3(-5.5,1.3,-2.75),Vector3(0.2,2.6,3.5),Color("#57534e"))
		_box(scenery,Vector3(5.5,1.3,-2.75),Vector3(0.2,2.6,3.5),Color("#57534e"))
		for id in objects:
			var p: Vector2 = objects[id][2]
			_box(scenery,Vector3(p.x,0.45,p.y),Vector3(1.1,0.9,0.85),Color("#9a8561") if objects[id][0] == "construction" else Color("#6b5340"))
	for id in objects:
		var p: Vector2 = objects[id][2]
		_tag(scenery,objects[id][1],Vector3(p.x,1.48 if zone=="site" else 1.25,p.y))
	_box(scenery,Vector3(0,0.02,Session.EXIT.y),Vector3(1.5,0.04,0.8),Color("#849377"))
	_tag(scenery,"ВЫХОД",Vector3(0,0.9,Session.EXIT.y))
	for p in session.profiles:
		var pos: Vector2 = session.positions[p["id"]]
		var node := _sim_actor(p,Vector3(pos.x,0,pos.y),str(p["first_name"]),true)
		node.visible = session.actor_zone(p["id"])==zone and session.group.get_state(p["id"]).is_alive()
		pawns[p["id"]] = node
	atmosphere.build_snow(scenery,Vector3.ZERO,7.0,-7.0,-3.0,3.0,6.0)

func _sim_actor(profile: Dictionary,at: Vector3,label: String,domestic_enabled: bool) -> SimActor:
	var node := SimActor.new()
	node.clock = session.clock
	node.collision_layer = 0
	node.collision_mask = 0
	scenery.add_child(node)
	node.position = at
	node.set_physics_process(false)
	var visual := SimVisual.new()
	visual.name = "HumanoidVisual"
	node.add_child(visual)
	visual.bind(node,profile,0,false,true,domestic_enabled)
	_tag(node,label,Vector3(0,visual.height_m+.22,0))
	return node

func _present_sim_actor(node: SimActor,target: Vector3,present: bool,delta: float,stride: float) -> void:
	var visual := node.get_node("HumanoidVisual") as SimVisual
	var was_visible := node.visible
	node.visible = present
	if not present or not was_visible:
		node.position = target
		visual.reset_motion()
		visual.player.speed_scale=0
		if not present: return
	var reading: bool = hud._window_name in ["dialogue","council"]
	var paused: bool = session.clock.is_paused() or reading
	var rate: float = stride*float(session.clock.speed)*session.clock.minutes_per_real_second
	node.position = VisualMotion.follow_position(node.position,target,delta,rate,paused)
	if reading:
		visual.reset_motion()
		visual.player.speed_scale=0
	else: visual._physics_process(delta)

func _sync_infected_markers(delta: float = 0.0) -> void:
	var visible: Dictionary = session.visible_infected(zone == "home")
	for id in infected_markers.keys():
		if not visible.has(id):
			infected_markers[id].queue_free()
			infected_markers.erase(id)
	for id in visible:
		var pos: Vector2 = visible[id]["position"]
		var target := Vector3(pos.x,0,pos.y)
		if not infected_markers.has(id):
			var variant := posmod(hash(str(id)),4)
			var profile := {"sex":"male" if variant%2==0 else "female","age":45,"appearance":{"face_variant":variant,"height_cm":168+variant*5,"outfit_variant":1+variant}}
			var marker := _sim_actor(profile,target,"ЗАРАЖЁННЫЙ",false)
			var visual := marker.get_node("HumanoidVisual") as SimVisual
			visual.injured=true
			var label := marker.get_child(marker.get_child_count()-1) as Label3D
			if label!=null: label.modulate=Color("#d68b80")
			infected_markers[id] = marker
		var node: SimActor = infected_markers[id]
		_present_sim_actor(node,target,true,delta,.85)

func _hud_state_key() -> Array:
	return [session.clock.elapsed_minutes,session.clock.speed,session.clock.is_paused(),session.home.shelter.stock.revision,zone,selected.duplicate(),session.onboarding.revision,session.profiles.size(),session.home.actions.duties.meal_target,session.home.actions.duties.water_target,session.home.actions.duties.wood_reserve,session.home.actions.duties.fuel_reserve,session.construction.revision]

func _refresh_hud_if_changed() -> void:
	if _hud_key != _hud_state_key(): _update_hud()

const AvatarPortrait = preload("res://scripts/ui/avatar_portrait.gd")
var _avatar_portraits: Dictionary = {}

func _avatar_portrait(profile: Dictionary) -> Texture2D:
	var id := str(profile["id"])
	if not _avatar_portraits.has(id):
		var viewport := AvatarPortrait.new()
		add_child(viewport)
		viewport.configure(profile, session.profiles.find(profile))
		_avatar_portraits[id] = viewport
	return _avatar_portraits[id].get_texture()

func _update_hud() -> void:
	_sync_selection_markers()
	_hud_key = _hud_state_key()
	var actors: Array = []
	for p in session.profiles:
		var id: String = p["id"]
		var s = session.group.get_state(id)
		var ai_state: Dictionary=session.group.ai.snapshot(id)
		var a: Dictionary=ai_state["active"]
		var task: String = _task_label(id,a)
		var shortcut: String=""
		var binding: StringName=StringName("select_survivor_%d" % (actors.size()+1))
		if InputMap.has_action(binding):
			for event in InputMap.action_get_events(binding):
				if event is InputEventKey:
					shortcut=OS.get_keycode_string(event.physical_keycode if event.physical_keycode!=0 else event.keycode)
					break
		actors.append({"id":id,"name":p["first_name"],"health":s.health,"task":task,"portrait":_avatar_portrait(p),"portrait_id":p["appearance"].get("portrait_id",""),"critical":session.critical_summary(id),"flags":session.critical_flags(id),"action":a,"zone":session.actor_zone(id),"shortcut":shortcut,"queued":ai_state["queue"].size(),"vitals":{"satiety":s.satiety,"energy":s.energy,"body_temperature":s.body_temperature,"pain":s.pain,"fear":s.fear}})
	hud.update_hud(session.home.shelter.stock.snapshot(),actors,"Д%d %02d:%02d · %s · %s" % [session.clock.day(),session.clock.hour(),session.clock.minute(),session.clock.period(),("ПАУЗА · " if session.clock.is_paused() else "")+"×%d" % session.clock.speed],session.weather.weather.temperature,Rules.remaining_days(session.clock.elapsed_minutes),"Выжить до эвакуации · "+("Убежище" if zone == "home" or session.current_site().is_empty() else session.world.expeditions.location(session.current_site()).title),selected,{"meal":session.home.actions.duties.meal_target,"water":session.home.actions.duties.water_target,"wood":session.home.actions.duties.wood_reserve,"fuel":session.home.actions.duties.fuel_reserve})
	hud.set_tutorial(session.onboarding.info())
	_refresh_duties()
	_refresh_dossier()
	_refresh_construction()
	if hud._window_name=="map":
		var data := _map_data()
		hud.refresh_map(data["locations"],data["actors"],data["active"],session.expedition_blocker())
	var has_site: bool = false
	for p in session.profiles:
		if session.actor_zone(p["id"]) == "site": has_site = true
	switch_button.disabled = not has_site and zone == "home"
	switch_button.visible = not modal_pause and (has_site or zone=="site")
	switch_button.text = "К УБЕЖИЩУ" if zone=="site" else "К ВЫЛАЗКЕ"
	var trip: Dictionary = session.active_trip()
	if trip.get("phase","") in ["outbound","returning"]:
		var loc = session.world.expeditions.location(str(trip["location"]))
		status.text = "%s · %s · %d мин" % [loc.title,"В пути" if trip["phase"] == "outbound" else "Возвращение",trip["remaining"]]
	var can_recall: bool = not session.pending_departure.is_empty() or trip.get("phase","") in ["outbound","awaiting_entry"]
	return_button.visible = not modal_pause and (has_site or can_recall)
	return_button.text = "ОТОЗВАТЬ ГРУППУ" if can_recall else "ВОЗВРАТ ГРУППЫ"
	return_button.disabled = not has_site and not can_recall

func _task_label(id: String,active: Dictionary) -> String:
	if not session.group.get_state(id).is_alive(): return "Погиб"
	if session.actor_zone(id) == "road": return "В пути"
	if active.is_empty():
		var reason: String=str(session.group.ai.snapshot(id).get("last_reason",""))
		if reason=="waiting_for_slot":return "Ждёт предмет"
		if reason=="waiting_for_retry":return "Ждёт повторной попытки"
		return "Ожидание"
	if active.get("phase") == "travel": return "Идёт к цели"
	var action := str(active.get("action_id",""))
	if action == "home:council:gather": return "Ждёт собрания"
	if action.begins_with("home:council:"): return "Проводит собрание"
	if action.begins_with("build:work:"): return "Строит"
	if action.begins_with("social:comfort:"): return "Поддерживает товарища"
	if action.begins_with("social:talk:") or action.begins_with("social:apology:"): return "Общается с товарищем"
	if action == "home:watch": return "Дежурит"
	if action.begins_with("site:defend:") or action.begins_with("home:defend:"): return "Защищается"
	if active.get("kind") == "escape": return "Отступает"
	if action == "personal:eat": return "Ест личные припасы"
	if action.begins_with("personal:drink:"): return "Пьёт воду"
	if action.begins_with("personal:treat:"): return "Обрабатывает травму"
	var verb := action.get_slice("|",2 if action.begins_with("site:") else 1)
	if action.contains("move:") or action.contains("route:"): return "Перемещение"
	if verb.begins_with("take:"): return "Собирает припасы"
	if verb.begins_with("leave:"): return "Оставляет припасы"
	if verb.begins_with("treat:"): return "Лечение"
	if action.begins_with("dialogue:"): return "Разговаривает"
	if action.begins_with("npc:") or action.begins_with("faction:") or action.begins_with("refugee:") or action.begins_with("home:visitor:"): return "Переговоры"
	return str(LABELS.get(verb,"Выполняет действие"))

func _toggle_tactical_pause() -> void:
	if modal_pause or session.clock.presentation_paused: return
	session.clock.toggle_tactical_pause()
	if not session.clock.tactical_paused: session.onboarding.mark("resume")
	_update_hud()

# Pick the entire projected body, not a single 22-pixel point. Physics capsules
# win in the authored house; the projection also handles the primitive site view.
func _pick_pawn(at: Vector2) -> String:
	var ray := PhysicsRayQueryParameters3D.create(camera.project_ray_origin(at),camera.project_ray_origin(at)+camera.project_ray_normal(at)*300.0,8)
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	if not hit.is_empty():
		for id in pawns:
			if hit.collider == pawns[id] and session.actor_zone(id) == zone and session.group.get_state(id).is_alive():
				return id
	var nearest: String = ""
	var best: float = INF
	var depth: float = INF
	for id in pawns:
		var node: Node3D = pawns[id]
		if not node.is_visible_in_tree() or session.actor_zone(id) != zone or not session.group.get_state(id).is_alive(): continue
		var visual := node.get_node_or_null("HumanoidVisual")
		var height: float = float(visual.get("height_m")) if visual != null else 1.2
		var feet: Vector3 = node.global_position if node is CharacterBody3D else node.global_position-Vector3.UP*.6
		var head: Vector3 = feet+Vector3.UP*height
		if camera.is_position_behind(feet) or camera.is_position_behind(head): continue
		var a := camera.unproject_position(feet)
		var b := camera.unproject_position(head)
		var length := a.distance_to(b)
		var radius := clampf(length*.24,14.0,65.0)
		var score := at.distance_to(Geometry2D.get_closest_point_to_segment(at,a,b))/radius
		var z := camera.global_position.distance_squared_to(feet)
		if score <= 1.0 and (score < best-.05 or (absf(score-best)<=.05 and z<depth)):
			nearest=id;best=score;depth=z
	return nearest

func _sync_selection_markers() -> void:
	for id in pawns:
		var pawn: Node3D = pawns[id]
		var marker := pawn.get_node_or_null("SelectionRing") as MeshInstance3D
		if marker == null:
			marker=MeshInstance3D.new()
			marker.name="SelectionRing"
			var ring := TorusMesh.new()
			ring.inner_radius=.29
			ring.outer_radius=.36
			ring.rings=32
			ring.ring_segments=8
			marker.mesh=ring
			var mat := StandardMaterial3D.new()
			mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
			mat.albedo_color=Color("#e9c27d")
			marker.material_override=mat
			marker.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			pawn.add_child(marker)
			marker.position.y=.045 if pawn is CharacterBody3D else -.55
		marker.visible=id in selected and session.actor_zone(id)==zone and session.group.get_state(id).is_alive()

func _select(id: String,additive: bool) -> void:
	if not session.group.get_state(id).is_alive(): return
	hud.close_context()
	session.onboarding.mark("select")
	if additive:
		if id in selected: selected.erase(id)
		else: selected.append(id)
	else:
		selected.assign([id])
	_update_hud()

func _focus(id: String) -> void:
	var next: String = session.actor_zone(id)
	if next == "road":
		_dossier(id)
		return
	if next != zone:
		zone = next
		_rebuild()
	var p: Vector2 = session.positions[id]
	Framing.focus(camera,Vector3(p.x,0.6,p.y))
	_select(id,false)

func _queued_action_label(action: String) -> String:
	if action.begins_with("preview:move:") or action.begins_with("site:route:"):return "Перемещение"
	if action.begins_with("build:work:"):return "Строительство"
	if action.begins_with("home:council:"):return "Совет группы"
	if action.begins_with("dialogue:") or action.begins_with("social:"):return "Общение"
	if action.begins_with("personal:"):return "Использовать личные припасы"
	var verb:=action.get_slice("|",2 if action.begins_with("site:") else 1)
	if verb.begins_with("take:"):return "Собрать "+str(Items.ITEMS.get(verb.trim_prefix("take:"),verb))
	if verb.begins_with("treat:"):return "Обработать травму"
	return str(LABELS.get(verb,action))

func _refresh_home_duties() -> void:
	for p in session.profiles:
		if session.actor_zone(str(p["id"]))=="home":session._refresh(str(p["id"]))
	_refresh_duties()

func _show_duties() -> void:
	hud.show_duties(_duties_data())

func _refresh_duties() -> void:
	if hud._window_name=="duties":hud.refresh_duties(_duties_data())

func _duties_data() -> Dictionary:
	var policy=session.home.actions.duties
	var actors:Array=[]
	var skills_for:Dictionary={"cooking":["cooking"],"heating":["construction"],"water":["cooking"],"repair":["mechanics"],"craft":["medicine","mechanics"],"guard":[]}
	var skill_names:Dictionary={"cooking":"Готовка","construction":"Строительство","mechanics":"Механика","medicine":"Медицина"}
	for p in session.profiles:
		var id:String=p["id"]
		var state=session.group.get_state(id)
		var ai:Dictionary=session.group.ai.snapshot(id)
		var active:Dictionary=ai.get("active",{})
		var place:String=session.actor_zone(id)
		var jobs:Dictionary={}
		var offers:Array=session.group.ai.available_offers(id) if place=="home" and state.is_alive() else []
		for job in policy.JOBS:
			var key:String=job
			var skill:Array=[]
			var skill_detail:Array[String]=[]
			for skill_id in skills_for[key]:
				var level:int=int(p.get("skills",{}).get(skill_id,0))
				skill.append(str(level))
				skill_detail.append("%s: %d/20" % [skill_names[skill_id],level])
			var reason:String=""
			var short_state:String="—"
			var running:=false
			if not state.is_alive():reason="Персонаж погиб."
			elif key=="guard" and not session.guard_supported():reason="Оборона этого убежища ещё не подключена."
			elif place!="home":reason="Персонаж вне убежища.";short_state="Вне дома"
			elif not ai.get("enabled",false):reason="Управление временно отключено."
			elif not ai.get("autonomous",true):reason="Обычная автономия отключена.";short_state="Авто выкл."
			elif policy.priority(id,key)==0:reason="Обязанность не назначена."
			elif key=="guard" and session.clock.period() not in ["Ночь","Сумерки"]:reason="Дежурство назначается на ночь.";short_state="До ночи"
			else:
				var count:=0
				var needed:=0
				var ready:=0
				var waiting:=0
				var blocked:Array[String]=[]
				for offer in offers:
					if policy.applies_to(offer,session.home.shelter)!=key:continue
					count+=1
					running=running or active.get("action_id","")==offer.id
					if not (key=="guard" or policy.demand(offer,session.home.shelter)):continue
					needed+=1
					var availability:Dictionary=session.group.ai.order_availability(id,offer,session.group._contexts.get(id))
					if availability.get("enabled",false):
						if availability.get("waiting",false):waiting+=1
						else:ready+=1
					else:
						var code:String=availability.get("reason","target_unavailable")
						var detail:String=Session.Explain.reason(code)
						if code=="target_unavailable":
							detail=str(session.home.actions.describe_action(id,offer.target_id,offer.id.get_slice("|",1)).get("reason",detail))
						if not detail.is_empty() and detail not in blocked:blocked.append(detail)
				if running:
					short_state="Работает"
					reason="Выполняет работу по приказу." if active.get("player",false) else "Выполняет эту обязанность."
				elif count==0:
					short_state="Нет места";reason="Нет подходящего оборудования или точки работы."
				elif needed==0:
					short_state="Не нужна";reason="Сейчас нет требуемой работы: запас, температура или состояние в норме либо защищён резерв."
				elif ready>0:
					short_state="Доступно";reason="Работа доступна. ИИ учитывает нужды, приказы, риск и расстояние."
				elif waiting>0:
					short_state="Занято";reason="Ожидает освобождения оборудования."
				else:
					short_state="Нет доступа";reason="; ".join(blocked) if not blocked.is_empty() else "Работа пока недоступна."
			jobs[key]={"skill":"/".join(skill) if not skill.is_empty() else "—","skill_detail":"; ".join(skill_detail),"reason":reason,"active":running,"status":short_state}
		var decision:String=_task_label(id,active)
		if active.is_empty():decision=Session.Explain.reason(str(ai.get("last_reason","no_available_action")))
		actors.append({"id":id,"name":p["first_name"],"portrait":_avatar_portrait(p),"portrait_id":p["appearance"].get("portrait_id",""),"task":_task_label(id,active),"decision":decision,"location":{"home":"Убежище","site":"Вылазка","road":"В пути"}.get(place,place),"alive":state.is_alive(),"ai_enabled":ai.get("enabled",false) and place!="road","autonomous":ai.get("autonomous",false),"priorities":policy.priorities.get(id,{}).duplicate(),"jobs":jobs})
	return {"actors":actors,"guard_supported":session.guard_supported(),"stock":session.home.shelter.stock.snapshot(),"targets":{"meal":policy.meal_target,"water":policy.water_target,"wood":policy.wood_reserve,"fuel":policy.fuel_reserve}}

func _dossier_data(id: String) -> Dictionary:
	for p in session.profiles:
		if p["id"] == id:
			var relations: Array = []
			var names := {}
			for other in session.profiles: names[other["id"]] = other["first_name"]
			for other in session.profiles:
				if other["id"] == id: continue
				var r: Dictionary = session.group.social.relationship(id,other["id"])
				relations.append({"id":other["id"],"name":other["first_name"],"alive":session.group.get_state(other["id"]).is_alive(),"portrait":_avatar_portrait(other),"portrait_id":other.get("appearance",{}).get("portrait_id",""),"label":r.get("label","neutral"),"trust":r["trust"],"affinity":r["affinity"],"attachment":r["attachment"],"can_comfort":session._comfort_available(id,other["id"]),"can_talk":session._group_dialogue_safe(id,other["id"])})
			var ai_state: Dictionary=session.group.ai.snapshot(id)
			var queue_labels:Array[String]=[]
			for action in ai_state.get("queue",[]):queue_labels.append(_queued_action_label(str(action)))
			return {"profile":p,"state":session.group.get_state(id).snapshot(),"relations":relations,"extra":{"task":_task_label(id,ai_state.get("active",{})),"location":{"home":"Убежище","road":"В пути","site":"Вылазка"}.get(session.actor_zone(id),""),"ai_enabled":ai_state.get("enabled",false),"autonomous":ai_state.get("autonomous",true),"queue_labels":queue_labels,"guard_supported":session.guard_supported(),"portrait":_avatar_portrait(p),"demand":session.agency.records.get(id,{}),"demand_text":Session.Agency.line(str(session.agency.records.get(id,{}).get("reason",""))),"decision":_dossier_decision(id,ai_state),"priorities":session.home.actions.duties.priorities.get(id,{}),"meal_target":session.home.actions.duties.meal_target,"wood_reserve":session.home.actions.duties.wood_reserve,"fuel_reserve":session.home.actions.duties.fuel_reserve,"water_target":session.home.actions.duties.water_target,"critical_enabled":session.critical.enabled,"combat_mode":session.group.ai.combat_mode(id),"life_log":session.life_log.get(id,[]),"memories":session.group.social.memories(id),"names":names,"personal":true}}
	return {}

func _dossier_decision(id:String,ai:Dictionary)->String:
	var active:Dictionary=ai.get("active",{})
	if active.is_empty():return Session.Explain.reason(str(ai.get("last_reason","no_available_action")))
	var source: String="Приказ игрока" if active.get("player",false) else "Самостоятельное решение"
	var line:String=source+" · "+_task_label(id,active)
	if active.get("phase","")=="travel":line+=" · перемещение к цели"
	elif active.get("phase","")=="work":line+=" · осталось %d мин" % int(active.get("remaining",0))
	return line

func _dossier(id:String)->void:
	var data:=_dossier_data(id)
	if not data.is_empty():hud.show_dossier(data["profile"],data["state"],data["relations"],data["extra"])

func _refresh_dossier()->void:
	if hud._window_name!="dossier":return
	var id:String=hud._dossier_actor
	var data:=_dossier_data(id)
	if not data.is_empty():hud.refresh_dossier(id,data["state"],data["relations"],data["extra"])

func _storage_arrived(id: String,_storage_id: String) -> void:
	if not session.storage_access(id):return
	if zone=="home" and id in selected and not modal_pause and not is_instance_valid(hud._overlay):
		_personal_inventory(id,"Доступ к общим запасам открыт.")
	else:
		hud.show_notice("Персонаж у склада. Запасы доступны из личного инвентаря.")

func _personal_inventory(id: String,message: String = "") -> void:
	if id.ends_with(":back"):
		_dossier(id.trim_suffix(":back"))
		return
	if not session.inventories.has(id): return
	var pack = session.inventories[id]
	var name := id
	for p in session.profiles:
		if p["id"] == id: name = str(p["first_name"])
	var info: Dictionary = pack.snapshot()
	info.merge({"name":name,"weight":pack.weight(),"capacity":pack.capacity(),"free":pack.free_weight(),"at_home":session.inventory_access(id) and session.actor_zone(id) == "home","storage_access":session.storage_access(id),"stock":session.home.shelter.stock.snapshot(),"peers":session.inventory_peers(id),"usable":session.inventory_access(id),"conditions":session.group.get_state(id).snapshot()["conditions"],"satiety":session.group.get_state(id).satiety,"hydration":session.group.get_state(id).hydration})
	var gear_access:Dictionary={}
	var equip_access:Dictionary={}
	for slot in pack.equipment:gear_access[slot]=pack.can_unequip(slot)
	for item in info["items"]:
		if Items.EQUIPMENT.has(item):equip_access[item]=pack.can_equip(item)
	info["can_unequip"]=gear_access
	info["can_equip"]=equip_access
	info["personal_weight"]=pack.weight()
	info["reserved_weight"]=session.world.expeditions.reserved_weight(id)
	info["free"]=maxi(0,pack.free_weight()-int(info["reserved_weight"]))
	for peer in info["peers"]:
		var peer_id:String=peer["id"]
		var peer_pack=session.inventories[peer_id]
		peer["free"]=maxi(0,peer_pack.free_weight()-session.world.expeditions.reserved_weight(peer_id))
	var trip_id: String = session.world.expeditions.trip_of(id)
	if not trip_id.is_empty():
		info["cargo"] = session.world.expeditions.trip(trip_id).get("cargo",{})
		if session.world.expeditions.trip(trip_id).has("owners"):
			info["owned_cargo"] = session.world.expeditions.owned_cargo(trip_id,id)
			info["weight"] = int(info["weight"])+session.world.expeditions.reserved_weight(id)
		info["cargo_weight"] = session.world.expeditions.cargo_weight(trip_id)
		info["cargo_capacity"] = session.world.expeditions.cargo_capacity_grams(trip_id)
	hud.show_personal_inventory(id,info,message)

func _personal_command(id: String,verb: String,item: String,quantity: int,target: String) -> void:
	var ok: bool = session.inventory_command(id,verb,item,quantity,target)
	_personal_inventory(id,("Приказ принят. Выполнение займёт игровое время." if verb == "use" else "Выполнено.") if ok else "Недоступно: проверьте расстояние, наличие предмета и свободный вес.")
	_update_hud()

func _switch_zone() -> void:
	if zone == "home" and session.current_site().is_empty(): return
	hud.close_context()
	hud.close_window()
	zone = "site" if zone == "home" else "home"
	Framing.reset(camera)
	_rebuild()
	_update_hud()

func _gather_council() -> void:
	if zone == "home" and session.gather_council(): status.text = "Группа собирается. Возобновите время и дождитесь всех."
	else: status.text = "Собрание сейчас недоступно."

func _council_menu() -> void:
	var actor: String = selected[0] if selected.size() == 1 else ""
	hud.show_council(session.council_info(actor))

func _council_result(entry: Dictionary) -> void:
	var message := ("Совет принял решение вопреки большинству." if entry["forced"] else ("Совет принял решение." if entry["passed"] else "Совет отклонил предложение."))
	status.text = message+" Голоса: %d/%d." % [entry["yes"],entry["total"]]
	if zone == "home" and not modal_pause and not _confirm.visible and not is_instance_valid(settings_menu) and not is_instance_valid(hud._overlay):
		hud.show_council(session.council_info(str(entry["actor"])))

func _factions_menu() -> void:
	var entries: Array = session.factions.public_info(session.clock.elapsed_minutes)
	for entry in entries:
		var loc = session.world.expeditions.location(entry["location"])
		entry["location_name"] = loc.title if loc != null else "Неизвестно"
	for entry in entries:
		for faction in session.factions.records:
			if Session.FactionCatalog.ENTRIES[faction]["location"] == entry["location"]:
				entry["stability"] = session.external.settlements[faction]["stability"]
				entry["need"] = session.external.support_item(session.factions,faction,"aid")
	var people: Array = session.external.public_people()
	for p in people:
		var loc = session.world.expeditions.location(p["location"])
		p["location_name"] = loc.title if loc != null else "Неизвестно"
	hud.show_factions(entries,people,session.external.public_visit())

func _infrastructure_menu() -> void:
	var names := {}
	for id in session.home_objects(): names[id] = session.home_objects()[id][1]
	var info: Dictionary = session.home.shelter.infrastructure_info()
	info["defense"] = session.defense.info()
	hud.show_infrastructure(info,names)

func _builder() -> String:
	for id in selected:
		if session.inventory_access(id) and session.actor_zone(id) == "home": return id
	return ""

func _construction_data()->Dictionary:
	var actor:=_builder()
	var name:=""
	var skill:float=0.0
	for p in session.profiles:
		if p["id"]==actor:
			name=str(p["first_name"]);skill=float(p.get("skills",{}).get("construction",0))
	var sites:Array=session.construction_view(actor)
	for entry in sites:
		entry["skill"]=skill
		entry["assigned"]=false
		entry["worker"]=""
		if entry["site"].is_empty() or entry["site"].get("complete",false):continue
		var action:String=session.construction.action_id(entry["slot"])
		for p in session.profiles:
			var id:String=p["id"]
			var ai:Dictionary=session.group.ai.snapshot(id)
			if action==ai.get("active",{}).get("action_id",""):
				entry["worker"]=str(p["first_name"])
			if id==actor:entry["assigned"]=action==ai.get("active",{}).get("action_id","") or action in ai.get("queue",[])
	return {"sites":sites,"stock":session.home.shelter.stock.snapshot(),"actor":name,"actor_id":actor,"blocker":session.construction_blocker()}

func _construction_menu(message: String = "") -> void:
	var data:=_construction_data()
	hud.show_construction(data["sites"],BuildCatalog.ENTRIES,data["stock"],data["actor"],message,data["blocker"],data["actor_id"])

func _refresh_construction()->void:
	if hud._window_name!="construction":return
	var data:=_construction_data()
	hud.refresh_construction(data["sites"],BuildCatalog.ENTRIES,data["stock"],data["actor"],data["blocker"],data["actor_id"])

func _construction_command(verb: String,slot: String,blueprint: String) -> void:
	var ok: bool = session.build_command(_builder(),verb,slot,blueprint)
	_construction_menu("Приказ принят." if ok else "Недоступно: проверьте материалы, место и выбранного героя.")
	_update_hud()

func _map_data() -> Dictionary:
	var actors: Array = []
	for p in session.profiles:
		var id: String = p["id"]
		var state = session.group.get_state(id)
		var alive: bool = state.is_alive()
		var home: bool = session.actor_zone(id)=="home"
		var enabled: bool = session.group.ai.enabled(id)
		var pack = session.inventories.get(id)
		var reason := "Погиб" if not alive else ("Вне убежища" if not home else ("Недоступен" if not enabled else ""))
		actors.append({"id":id,"name":p["first_name"],"available":alive and home and enabled,"reason":reason,"health":state.health,"free":pack.free_weight() if pack!=null else 0,"portrait_id":p["appearance"].get("portrait_id","")})
	var active: Dictionary = session.active_trip()
	if active.is_empty() and not session.pending_departure.is_empty():
		active = {"phase":"preparing","location":session.pending_departure["location"],"members":session.pending_departure["members"]}
	if not active.is_empty():
		var loc = session.world.expeditions.location(str(active["location"]))
		active["title"] = loc.title if loc!=null else str(active["location"])
		if active.get("phase","") in ["outbound","returning"]:
			active["progress"] = 1.0-float(active.get("remaining",0))/maxf(1.0,float(active.get("leg_minutes",1)))
		if active.has("id"):
			active["cargo_weight"] = session.world.expeditions.cargo_weight(str(active["id"]))
			active["cargo_capacity"] = session.world.expeditions.cargo_capacity_grams(str(active["id"]))
	return {"locations":session.map_locations(),"actors":actors,"active":active}

func _map() -> void:
	var data := _map_data()
	hud.show_map(data["locations"],data["actors"],data["active"],session.expedition_blocker())
	session.onboarding.mark("map")

func _depart(location: String,members: Array[String]) -> void:
	if session.apply_command({"kind":"depart","location":location,"members":members}):
		hud.close_window()
		status.text = "Группа идёт к выходу."
	else: status.text = "Вылазка сейчас недоступна."

func _return_group() -> void:
	var active: Dictionary = session.active_trip()
	if not session.pending_departure.is_empty() or active.get("phase","") in ["outbound","awaiting_entry"]:
		if session.apply_command({"kind":"recall","trip":active.get("id","")}): status.text = "Группа отозвана."
		_update_hud()
		return
	for p in session.profiles:
		var id: String = p["id"]
		if session.actor_zone(id) == "site":
			if session.apply_command({"kind":"exit","trip":session.world.expeditions.trip_of(id)}): status.text = "Группа идёт к выходу."
			return

func _show_conversation_outcome(actor: String,speaker: String,message: String,success: bool) -> void:
	if not _ready_ok: return
	if success and not modal_pause and not _confirm.visible and not is_instance_valid(settings_menu) and not is_instance_valid(hud._overlay) and session.actor_zone(actor) == zone:
		hud.show_dialogue(actor,"",{"title":speaker,"subtitle":"Результат разговора","portrait":"","pages":{"root":{"question":"","lines":[message],"choices":[]}}})
	else: status.text = message

func _conversation_ready(actor: String,kind: String,contact: String) -> void:
	if not _ready_ok: return
	if modal_pause or _confirm.visible or is_instance_valid(settings_menu) or is_instance_valid(hud._overlay) or session.actor_zone(actor) != zone:
		status.text = "Собеседник готов. Выберите разговор ещё раз."
		return
	var graph: Dictionary = session.conversation_data(actor,kind,contact)
	if graph.is_empty(): return
	var actor_name := actor
	for p in session.profiles:
		if p["id"] == actor: actor_name = str(p["first_name"])
	hud.show_dialogue(actor,actor_name,graph)

func _order(id: String,action: String,append: bool) -> void:
	if action.begins_with("ui:dossier:"):
		_dossier(action.trim_prefix("ui:dossier:"))
		return
	if action.begins_with("dialogue:group:") or action.begins_with("home:council:"): session._refresh(id)
	if action == "ui:personal_inventory":
		_personal_inventory(id)
		return
	if action == "ui:inventory":
		session.onboarding.mark("inventory")
		hud.show_inventory(session.home.shelter.stock.snapshot())
		return
	var ok: bool = session.apply_command({"kind":"order","actor":id,"action":action,"append":append})
	status.text = "Приказ принят." if ok else "Приказ недоступен."

func _context_option(actor: String,target: String,offer,label: String,legacy_reason: String = "") -> Dictionary:
	var availability:Dictionary=session.group.ai.order_availability(actor,offer,session.group._contexts.get(actor))
	var result:Dictionary={"id":offer.id,"label":label,"minutes":offer.duration_minutes,"enabled":availability["enabled"],"waiting":availability["waiting"],"reason":""}
	var verb:String=offer.id.get_slice("|",1)
	if zone=="home" and not verb.is_empty():
		if session.home.shelter.get_object(target)!=null and offer.id.get_slice_count("|")==3 and offer.id.get_slice("|",2).is_valid_int():
			result["group_key"]=target+"|"+verb
		var detail:Dictionary=session.home.actions.describe_action(actor,target,verb)
		result.merge(detail,true)
	if not availability["enabled"]:
		var code:String=availability["reason"]
		if code!="target_unavailable" or str(result.get("reason","")).is_empty():result["reason"]=DecisionText.reason(code)
	elif str(result.get("cost_text","")).is_empty() and str(result.get("detail","")).is_empty():result["reason"]=legacy_reason
	return result

func _context(target: String,at: Vector2) -> void:
	if selected.is_empty(): return
	var id: String = ""
	for actor in selected:
		if session.actor_zone(actor) == zone and session.group.get_state(actor).is_alive():
			id = actor
			break
	if id.is_empty(): return
	if zone == "home": session._refresh(id)
	var objects: Dictionary = session.site_objects() if zone == "site" else session.home_objects()
	var actions: Array = []
	var offers: Array = session.group.ai.available_offers(id)
	var conversations := {}
	for offer in offers:
		if offer.id.begins_with("dialogue:"): conversations[offer.id.trim_prefix("dialogue:")] = true
	for offer in offers:
		var expected: String = target
		if offer.target_id != expected: continue
		var action_id: String = offer.id
		if action_id.begins_with("refugee:") and conversations.has("refugee:"+action_id.get_slice(":",1)): continue
		if action_id.begins_with("faction:") and conversations.has("faction:"+action_id.get_slice(":",1)): continue
		if action_id.begins_with("npc:") and conversations.has("shop:shop_contact"): continue
		if action_id.begins_with("home:visitor:") and conversations.has("visitor:"+action_id.get_slice(":",2)): continue
		if action_id.begins_with("dialogue:"):
			var kind := action_id.get_slice(":",1)
			var contact := action_id.get_slice(":",2)
			var title := "Незнакомец"
			if kind == "refugee": title = str(session.external.people[contact]["profile"]["first_name"])
			elif kind == "faction": title = str(Session.FactionCatalog.ENTRIES[contact]["name"])
			elif kind == "visitor": title = "Посланник "+str(session.external.public_visit().get("name",""))
			actions.append(_context_option(id,target,offer,"Поговорить: "+title))
			continue
		var verb: String = offer.id.get_slice("|",1)
		if zone == "site": verb = offer.id.get_slice("|",2)
		if offer.id.begins_with("npc:") or offer.id.begins_with("faction:") or offer.id.begins_with("refugee:") or offer.id.begins_with("home:visitor:"): verb = offer.id
		if offer.id.begins_with("site:defend:") or offer.id.begins_with("home:defend:"): verb = "defend"
		if offer.id == "home:watch": verb = "watch"
		if offer.id.begins_with("build:work:"): verb = "build_work"
		if verb.is_empty(): continue
		var label: String = "Продолжить строительство" if verb == "build_work" else ("Защищаться" if verb == "defend" else str(LABELS.get(verb,verb)))
		if verb.begins_with("take:"): label = "Взять "+str(Items.ITEMS.get(verb.trim_prefix("take:"),verb))
		if verb.begins_with("leave:"): label = "Оставить "+str(Items.ITEMS.get(verb.trim_prefix("leave:"),verb))
		if verb.begins_with("treat:"): label = "Лечить травму"
		if verb == "npc:trade": label = "Незнакомец: 2 порции за лекарство"
		if verb == "npc:decline": label = "Отказаться от обмена"
		if verb.begins_with("home:visitor:"):
			var visit := session.external.public_visit()
			label = "Посланник: "+("передать "+str(Items.ITEMS.get(visit.get("item",""),"припасы"))+" × 2" if verb.ends_with(":aid") else "Отказать")
		if verb.begins_with("refugee:"):
			var person: Dictionary = session.external.people[verb.get_slice(":",1)]
			var operation := verb.get_slice(":",2)
			label = str(person["profile"]["first_name"])+": "+str({"aid":"Обработать рану (1 медикамент + 1 бинт)","invite":"Предложить убежище","refuse":"Отказать и попрощаться","promise":"Пообещать вернуться с лекарством и бинтом (до 24 ч)","reunion":"Поговорить о прошлой встрече","settle_north":"Направить к Северным","settle_mechanics":"Направить к Механикам"}[operation])
		if verb.begins_with("faction:"):
			var faction := verb.get_slice(":",1)
			var operation := verb.get_slice(":",2)
			var def := Session.FactionCatalog.entry(faction)
			label = str(def["name"])+": "+str({"gift":"Подарок","trade":"Обмен","accept":"Принять просьбу","deliver":"Передать заказ","cancel":"Отказаться от обязательства","pact":"Договор о ненападении","aid_meal":"Помочь с едой","aid_water":"Помочь с водой","support_meal":"Попросить 2 порции","support_water":"Попросить 2 воды"}[operation])
			var costs: Dictionary = def["gift"] if operation == "gift" else (def["trade_cost"] if operation == "trade" else (def["request"] if operation in ["accept","deliver"] else {}))
			var rewards: Dictionary = def["trade_reward"] if operation == "trade" else (def["reward"] if operation in ["accept","deliver"] else {})
			if operation.begins_with("aid_"):
				var item := session.external.support_item(session.factions,faction,operation)
				if not item.is_empty(): costs = {item:2}
			var terms: Array[String] = []
			for item in costs: terms.append("%s × %d" % [Items.ITEMS[item],costs[item]])
			for item in rewards: terms.append("получить %s × %d" % [Items.ITEMS[item],rewards[item]])
			if not terms.is_empty(): label += "\n"+", ".join(terms)
		var reason := "Недостаточно ресурсов или объект недоступен" if not offer.enabled or not offer.reachable else ""
		if verb == "insulate":
			reason = "2 доски + 2 ткани. Утепление +10 п.п., максимум 95%."
		if verb == "repair":
			var obj = session.home.shelter.get_object(target)
			if obj != null: reason = "Состояние %.1f%%. 1 компонент: +35 п.п." % obj.integrity
		if verb.begins_with("recipe:"):
			var recipe := Recipes.entry(verb.trim_prefix("recipe:"))
			if not recipe.is_empty():
				var cost: Array[String] = []
				var output: Array[String] = []
				for item in recipe["cost"]:
					var have: int = session.home.shelter.stock.amount(item)
					cost.append("%s %d/%d" % [Items.ITEMS[item],have,recipe["cost"][item]])
				for item in recipe["output"]: output.append("%s × %d" % [Items.ITEMS[item],recipe["output"][item]])
				label += "\n"+", ".join(output)
				reason = "Нужно: "+", ".join(cost)+("\n"+reason if not reason.is_empty() else "")
		actions.append(_context_option(id,target,offer,label,reason))
	if target == "shelf" and zone == "home":
		actions.append({"id":"ui:inventory","label":"Посмотреть запасы","enabled":true})
		actions.append({"id":"ui:personal_inventory","label":"Личные вещи и переноска","enabled":true})
	if actions.is_empty() and not objects.has(target): return
	var dialogue: Array[String] = []
	if zone == "site" and target == "shop_box":
		for person in session.external.people:
			if not session._refugee_at(id,person): continue
			var line: String = session.external.dialogue(person)
			if not line.is_empty(): dialogue.append(str(session.external.people[person]["profile"]["first_name"])+": "+line)
	var title: String = str(objects[target][1]) if objects.has(target) else ("Выход / посланник" if target == "exit" else "Заражённый")
	if not _show_station_context(id,target,title,actions,at):
		hud.show_context(id,title,actions,at,"\n\n".join(dialogue),str(session._profile(id).get("first_name",id)))

func _show_station_context(actor: String,target: String,title: String,actions: Array,at: Vector2) -> bool:
	if zone != "home": return false
	var shelter = session.home.shelter
	var obj = shelter.get_object(target)
	if obj == null or obj.kind not in ["stove","heater","workbench"]: return false
	var info: Dictionary = {"kind":obj.kind,"integrity":obj.integrity,"on":obj.switched_on,"electric":obj.electric,"stock":shelter.stock.snapshot(),"temperature":shelter.room(obj.room_id).get("temperature",0.0),"actor_name":session._profile(actor).get("first_name",actor),"power":shelter.power_fraction(target)}
	for device in shelter.infrastructure_info()["devices"]:
		if device["id"] == target:
			info["burn"] = device["burn"]
			break
	hud.show_station(actor,title,info,actions,at)
	return true

func _pause() -> void:
	if not modal_pause:
		previous_pause = session.clock.tactical_paused
		session.clock.set_tactical_pause(true)
		modal_pause = true
	switch_button.hide()
	return_button.hide()
	hud._hud.hide()
	hud.show_pause(true,not session.ironman and not _launch_service.latest_slot().is_empty())

func _resume() -> void:
	hud.close_window()
	if modal_pause: session.clock.set_tactical_pause(previous_pause)
	modal_pause = false
	hud._hud.show()
	switch_button.show()
	_update_hud()

func _save_payload() -> Dictionary:
	var data: Dictionary = session.save_data()
	# Menu pause is temporary. Preserve the underlying tactical pause instead.
	if modal_pause: data["state"]["clock"]["paused"] = previous_pause
	data["view"] = {"zone":zone,"selected":selected.duplicate(),"camera_position":camera.position,"camera_rotation":camera.rotation,"fov":camera.fov}
	return data

func _save() -> void:
	if session.ironman:
		_write_slot("ironman")
		return
	hud.show_save_slots(_launch_service.slots(),true)

func _choose_save(slot: String) -> void:
	if _launch_service.slot_info(slot)["exists"]:
		_ask_transition("Перезаписать «%s»?" % _launch_service.slot_label(slot),_write_slot.bind(slot))
	else: _write_slot(slot)

func _write_slot(slot: String) -> void:
	var ok: bool = _launch_service.save_game(_save_payload(),slot)
	var message: String = "Сохранение записано." if ok else _launch_service.last_error
	status.text = message
	if session.ironman: _pause()
	else: hud.show_save_slots(_launch_service.slots(),true,message)

func _ask_transition(message: String,callback: Callable) -> void:
	_pending_transition = callback
	_confirm.title = "Подтверждение"
	_confirm.dialog_text = message
	_confirm.popup_centered()

func _confirm_transition() -> void:
	if _pending_transition.is_valid(): _pending_transition.call()
	_pending_transition = Callable()

func _load() -> void:
	if session.ironman: return
	hud.show_save_slots(_launch_service.slots(),false)

func _choose_load(slot: String) -> void:
	if session.ironman: return
	_ask_transition("Загрузить «%s»? Несохранённые изменения будут потеряны." % _launch_service.slot_label(slot),_load_confirmed.bind(slot))

func _load_confirmed(slot: String) -> void:
	if _launch_service.load_game(slot):
		get_tree().change_scene_to_file.call_deferred("res://scenes/world/locations/family_house.tscn" if _launch_service.pending.get("house")=="family_house" else "res://scenes/world/preview_game.tscn")
	else:
		status.text = _launch_service.last_error
		hud.show_save_slots(_launch_service.slots(),false,_launch_service.last_error)

func _menu() -> void:
	_ask_transition("Сохранить Ironman и выйти?" if session.ironman else "Выйти в главное меню? Несохранённые изменения будут потеряны.",_exit_to_menu)

func _exit_to_menu() -> void:
	if session.ironman and not _launch_service.autosave_game(_save_payload()):
		status.text = _launch_service.last_error
		hud.show_pause(true,false,_launch_service.last_error)
		return
	get_tree().change_scene_to_file.call_deferred("res://scenes/ui/main_menu.tscn")

func _settings() -> void:
	if is_instance_valid(settings_menu): return
	var menu = Menu.instantiate()
	menu.embedded_settings = true
	menu.settings_closed.connect(func(): menu.queue_free(); settings_menu = null; _pause())
	settings_menu = menu
	hud.get_parent().add_child(menu)

func _companion_context(target: String,at: Vector2) -> void:
	if selected.size() != 1 or selected[0] == target:
		_dossier(target)
		return
	var actor: String = selected[0]
	var actions := [{"id":"ui:dossier:"+target,"label":"Досье","enabled":true}]
	if session._group_dialogue_safe(actor,target):
		actions.append({"id":"dialogue:group:"+target,"label":"Поговорить","minutes":2,"enabled":true})
	else:
		actions.append({"id":"dialogue:group:"+target,"label":"Поговорить (нужно подойти)","enabled":false,"reason":"Товарищ должен быть рядом, в безопасности и не спать."})
	hud.show_context(actor,str(session._profile(target).get("first_name","Товарищ")),actions,at,"",str(session._profile(actor).get("first_name",actor)))

func _unhandled_input(event: InputEvent) -> void:
	if not _ready_ok or is_instance_valid(settings_menu) or _confirm.visible: return
	if event.is_echo(): return
	if event.is_action_pressed("ui_cancel"):
		if is_instance_valid(hud._context): hud.close_context()
		elif modal_pause and hud._window_name in ["save_slots","load_slots"]: _pause()
		elif modal_pause: _resume()
		elif is_instance_valid(hud._overlay): hud.close_window()
		else: _pause()
		get_viewport().set_input_as_handled()
		return
	if modal_pause: return
	if event.is_action_pressed("tactical_pause"):
		_toggle_tactical_pause()
		return
	for pair in [["speed_1",1],["speed_2",2],["speed_4",4]]:
		if event.is_action_pressed(pair[0]): session.clock.set_speed(pair[1]); return
	for i in range(session.profiles.size()):
		if InputMap.has_action("select_survivor_%d" % (i+1)) and event.is_action_pressed("select_survivor_%d" % (i+1)):
			_select(session.profiles[i]["id"],false)
			return
	if is_instance_valid(hud._overlay): return
	if event is InputEventMouseButton and event.pressed:
		if event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			Framing.zoom(camera,-1 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1)
			return
		var at: Vector2 = event.position
		if event.button_index == MOUSE_BUTTON_RIGHT and zone == "home" and not session.external.public_visit().is_empty() and camera.unproject_position(Vector3(Session.EXIT.x,0.5,Session.EXIT.y)).distance_to(at) < 48:
			_context("exit",at)
			return
		var nearest := _pick_pawn(at)
		if not nearest.is_empty():
			if event.button_index == MOUSE_BUTTON_LEFT: _select(nearest,event.ctrl_pressed)
			elif event.button_index == MOUSE_BUTTON_RIGHT: _companion_context(nearest,at)
			return
		if event.button_index != MOUSE_BUTTON_RIGHT: return
		for target in infected_markers:
			var marker: Node3D = infected_markers[target]
			if camera.unproject_position(marker.global_position+Vector3.UP*.9).distance_to(at) < 32:
				_context(target,at)
				return
		var objects: Dictionary = session.site_objects() if zone == "site" else session.home_objects()
		for target in objects:
			var p: Vector2 = objects[target][2]
			if camera.unproject_position(Vector3(p.x,0.55,p.y)).distance_to(at) < 45:
				_context(target,at)
				return
		var hit = Plane(Vector3.UP,0.0).intersects_ray(camera.project_ray_origin(at),camera.project_ray_normal(at))
		if hit == null or absf(hit.x) > 5.5 or absf(hit.z) > 4.5: return
		var target: String = "exit" if Vector2(hit.x,hit.z).distance_to(Session.EXIT) < 1.0 else "grid_%d_%d" % [clampi(roundi(hit.x),-3,3),clampi(roundi(hit.z),-1,1)]
		for id in selected:
			if session.actor_zone(id) == zone: _order(id,("site:route:" if zone == "site" else "preview:move:")+target,event.shift_pressed)
