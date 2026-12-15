extends Control
## Presentation only. Controller supplies known information and validates all emitted requests.
const Portraits = preload("res://scripts/ui/portrait_library.gd")
const UI = preload("res://scripts/ui/survival_theme.gd")
const DutyPanel = preload("res://scripts/ui/duty_panel.gd")
const DutyMatrix=preload("res://scripts/ui/duty_matrix.gd")
var _duty_matrix:DutyMatrix
const InventoryPanel = preload("res://scripts/ui/inventory_panel.gd")
const ConstructionPanel = preload("res://scripts/ui/construction_panel.gd")
const ItemArt = preload("res://scripts/ui/item_art.gd")
const StationPanel = preload("res://scripts/ui/station_panel.gd")
const ContextActions = preload("res://scripts/ui/context_actions.gd")
const HudIcons = preload("res://scripts/ui/reference_hud_skin.gd")
const NarrativePanel = preload("res://scripts/ui/narrative_panel.gd")
var _inventory_selection: Dictionary = {}
var _construction_selection: Dictionary = {}
const Catalog = preload("res://scripts/inventory/item_catalog.gd")
const Art = preload("res://scripts/ui/menu_art.gd")
const CityMap = preload("res://scripts/ui/city_map.gd")
const ExpeditionMapPanel = preload("res://scripts/ui/expedition_map_panel.gd")
var _expedition_panel: ExpeditionMapPanel
const ReferenceHud = preload("res://scripts/ui/reference_hud_view.gd")
var _reference:Control
const CityData = preload("res://scripts/ui/city_map_data.gd")
const RES_SHORT := {"raw_food":"Сырьё","meal":"Еда","water":"Вода","wood":"Дрова","boards":"Доски","metal":"Металл","components":"Детали","cloth":"Ткань","medicine":"Лекарства","bandage":"Бинты","fuel":"Топливо","ammo":"Боезапас"}
const NEEDS := [["health","Здоровье"],["satiety","Сытость"],["hydration","Гидратация"],["energy","Энергия"],["body_temperature","Температура тела"],["fear","Страх"],["morale","Мораль"],["pain","Боль"]]
signal survivor_selected(id: String,additive: bool)
signal camera_focus_requested(id: String)
signal speed_requested(speed: int)
signal pause_requested
signal system_menu_requested
signal map_requested
signal window_changed(id: String)
signal infrastructure_requested
signal construction_requested
signal construction_command(verb: String,slot: String,blueprint: String)
signal factions_requested
signal council_requested
signal council_gather_requested
signal journal_requested
signal action_requested(actor_id: String,action_id: String,append: bool)
signal expedition_requested(location_id: String,members: Array[String])
signal resume_requested
signal settings_requested
signal save_requested
signal load_requested
signal main_menu_requested
signal slot_save_requested(slot: String)
signal slot_load_requested(slot: String)
signal slot_back_requested
signal duties_requested
signal dossier_requested(actor: String)
signal duty_changed(actor: String,job: String,priority: int)
signal autonomy_changed(actor: String,enabled: bool)
signal orders_cancel_requested(actor: String)
signal combat_mode_changed(actor: String,mode: String)
signal reserve_changed(meals: int,wood: int,fuel: int)
signal water_target_changed(value: int)
signal critical_pause_changed(enabled: bool)
signal tutorial_skipped
signal comfort_requested(actor: String,target: String)
signal personal_inventory_requested(actor: String)
signal personal_inventory_command(actor: String,verb: String,item: String,quantity: int,target: String)

var _hud: PanelContainer
var _resource_scroll: ScrollContainer
var _portrait_scroll: ScrollContainer
var _speed_buttons: Dictionary = {}
var _pause_button: Button
var _resources: GridContainer
var _portraits: HBoxContainer
var _time: Label
var _tasks: Label
var _overlay: PanelContainer
var _window: VBoxContainer
var _context: PanelContainer
var _context_anchor:=Vector2.ZERO
var _context_scroll:ScrollContainer
var _context_body:VBoxContainer
var _selected: Array[String] = []
var _actor_buttons: Dictionary = {}
var _resource_values: Dictionary = {}
var _last_roster: Array[String] = []
var _last_click_id: String = ""
var _last_click_ms: int = -10000
var _window_name: String = ""
var _city_map: CityMap
var _tutorial_panel: PanelContainer
var _tutorial_title: Label
var _tutorial_hint: Label
var _tutorial_active: bool = false

func _ready() -> void:
	theme = UI.build()
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_hud()
	_build_tutorial()
	resized.connect(_layout_window)
	resized.connect(close_context)

func _build_tutorial() -> void:
	_tutorial_panel = PanelContainer.new()
	add_child(_tutorial_panel)
	_tutorial_panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_tutorial_panel.offset_left = -440
	_tutorial_panel.offset_right = -16
	_tutorial_panel.offset_top = 16
	_tutorial_panel.offset_bottom = 16
	_tutorial_panel.add_theme_stylebox_override("panel",UI.card_style())
	var column := VBoxContainer.new()
	_tutorial_panel.add_child(column)
	_tutorial_title = UI.wrap_label("",UI.AMBER,20)
	column.add_child(_tutorial_title)
	_tutorial_hint = UI.wrap_label("",UI.TEXT,18)
	column.add_child(_tutorial_hint)
	column.add_child(UI.button("Скрыть обучение",func(): tutorial_skipped.emit()))
	_tutorial_panel.hide()

func set_tutorial(info: Dictionary) -> void:
	_tutorial_active = not info.is_empty()
	if _tutorial_active:
		_tutorial_title.text = "%d/%d · %s" % [int(info["done"])+1,int(info["total"]),info["title"]]
		_tutorial_hint.text = str(info["hint"])
	_tutorial_panel.visible = _tutorial_active and not is_instance_valid(_overlay) and _hud.visible

func _build_hud() -> void:
	_reference=ReferenceHud.new();add_child(_reference);_reference.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);_reference.bind(self)
	_hud=_reference.panel;_resource_scroll=_reference.resource_scroll;_resources=_reference.resources
	_portrait_scroll=_reference.portrait_scroll;_portraits=_reference.portraits
	_time=_reference.time_label;_tasks=_reference.tasks_label;_pause_button=_reference.pause_button
	_speed_buttons=_reference.speed_buttons;_actor_buttons=_reference.actor_buttons;_resource_values=_reference.resource_values

func _resize_hud() -> void:
	if is_instance_valid(_reference):_reference.layout()

func _speed(speed: int) -> void:
	speed_requested.emit(speed)

func update_hud(stock: Dictionary,actors: Array,clock_text: String,temperature: float,days_left: int,task_text: String,selected_ids: Array[String] = [],reserve_targets: Dictionary = {}) -> void:
	_selected=selected_ids.duplicate()
	_reference.update(stock,actors,clock_text,temperature,days_left,task_text,selected_ids,reserve_targets)

func show_notice(message:String)->void:
	_reference.show_notice(message)

func _select(id: String) -> void:
	var now: int = Time.get_ticks_msec()
	if id == _last_click_id and now-_last_click_ms <= 350:
		camera_focus_requested.emit(id)
		_last_click_id = ""
	else:
		survivor_selected.emit(id,Input.is_key_pressed(KEY_CTRL))
		_last_click_id = id
		_last_click_ms = now

func _clear(node: Node) -> void:
	for child in node.get_children():
		node.remove_child(child)
		child.queue_free()

func close_window() -> void:
	if is_instance_valid(_overlay):
		_overlay.hide()
		_overlay.queue_free()
	_overlay = null
	_window = null
	_city_map = null
	_expedition_panel = null
	_duty_matrix=null
	var had_window := not _window_name.is_empty()
	_window_name = ""
	if had_window: window_changed.emit("")
	if is_instance_valid(_tutorial_panel): _tutorial_panel.visible = _tutorial_active and _hud.visible

func _dismiss_window() -> void:
	var was_pause: bool = _window_name == "pause"
	var was_slots: bool = _window_name == "save_slots" or _window_name == "load_slots"
	close_window()
	if was_pause: resume_requested.emit()
	elif was_slots: slot_back_requested.emit()

func _open_window(id: String,title: String) -> VBoxContainer:
	close_context()
	close_window()
	_window_name = id
	if is_instance_valid(_tutorial_panel): _tutorial_panel.hide()
	_overlay = PanelContainer.new()
	add_child(_overlay)
	_overlay.add_theme_stylebox_override("panel",UI.window_style())
	_layout_window()
	var main := VBoxContainer.new()
	_overlay.add_child(main)
	var header := HBoxContainer.new()
	main.add_child(header)
	var heading := UI.label(title,28)
	heading.add_theme_font_override("font",UI.heading_font())
	heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(heading)
	var close := UI.button("×",_dismiss_window)
	close.custom_minimum_size=Vector2(36,36)
	close.tooltip_text="Закрыть · Esc"
	header.add_child(close)
	var line := ColorRect.new()
	line.color = UI.BORDER
	line.custom_minimum_size.y = 1
	main.add_child(line)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	# High UI scale / narrow windows must remain navigable even when a panel has a fixed minimum width.
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	main.add_child(scroll)
	_window = VBoxContainer.new()
	_window.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_window.add_theme_constant_override("separation",12)
	scroll.add_child(_window)
	window_changed.emit(id)
	return _window

func _layout_window() -> void:
	if not is_instance_valid(_overlay):return
	var desired_width:float=880.0
	var desired_height:float=620.0
	match _window_name:
		"pause":desired_width=440;desired_height=590
		"map":desired_width=1440;desired_height=820
		"inventory","journal","tasks":desired_width=740;desired_height=540
		"dossier":desired_width=860;desired_height=650
		"duties":desired_width=1090;desired_height=690
		"personal_inventory","construction":desired_width=930;desired_height=690
		"dialogue","council":desired_width=940;desired_height=720
		"factions":desired_width=880;desired_height=650
		"save_slots","load_slots":desired_width=760;desired_height=600
	var rail_height := _hud.size.y if is_instance_valid(_hud) and _hud.visible else 0.0
	var plaque_height := 39.0*_reference.scale_factor if rail_height>0 else 0.0
	var usable_height:=maxf(120.0,size.y-rail_height-plaque_height-32.0)
	var w:=minf(desired_width,maxf(240.0,size.x-40.0))
	var h:=minf(desired_height,usable_height)
	_overlay.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	_overlay.position=Vector2((size.x-w)*.5,maxf(12.0,(usable_height-h)*.5+12.0))
	_overlay.size=Vector2(w,h)

func _input(event:InputEvent)->void:
	if not is_instance_valid(_context):return
	if event.is_action_pressed("ui_cancel"):
		close_context()
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.pressed and not _context.get_global_rect().has_point(event.position):
		close_context()

func show_dossier(profile: Dictionary,state: Dictionary,relations: Array = [],extra: Dictionary = {}) -> void:
	var root := _open_window("dossier",str(profile.get("first_name",""))+" "+str(profile.get("last_name","")))
	var tabs := HBoxContainer.new()
	root.add_child(tabs)
	var v := VBoxContainer.new()
	root.add_child(v)
	var appearance: Dictionary = profile.get("appearance",{})
	var hero := HBoxContainer.new()
	v.add_child(hero)
	var portrait := Portraits.view(hero,str(appearance.get("portrait_id","")),Vector2(100,100))
	if extra.get("portrait") is Texture2D:
		portrait.texture = extra["portrait"]
	var identity := VBoxContainer.new()
	identity.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	identity.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hero.add_child(identity)
	identity.add_child(UI.label(str(profile.get("profession_name","Выживший")),22))
	identity.add_child(UI.wrap_label("%s лет" % profile.get("age","—"),UI.MUTED))
	UI.section(v,"Самочувствие")
	for pair in NEEDS:
		var value: float = float(state.get(pair[0],0.0))
		var row := HBoxContainer.new()
		v.add_child(row)
		var title := UI.label(pair[1],16)
		title.custom_minimum_size.x = 210
		row.add_child(title)
		if pair[0] != "body_temperature":
			var bar := ProgressBar.new()
			bar.max_value = 100
			bar.value = value
			bar.show_percentage = false
			bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.add_child(bar)
		row.add_child(UI.label("%.1f °C" % value if pair[0] == "body_temperature" else "%d / 100" % roundi(value),16))
	var demand: Dictionary = extra.get("demand",{})
	if not demand.is_empty() and demand.get("phase","calm") != "calm":
		v.add_child(UI.label("НЕДОВОЛЬСТВО",20,UI.AMBER))
		v.add_child(UI.wrap_label(str(extra.get("demand_text",""))+" · "+("Кризис" if demand["phase"] == "crisis" else "Предупреждение")+" · %d мин" % int(demand["minutes"]),UI.AMBER))
	v.add_child(UI.label("СОСТОЯНИЯ",20,UI.AMBER))
	var infection_minutes := int(state.get("n17_minutes",-1))
	if infection_minutes >= 360:
		v.add_child(UI.wrap_label("N-17: тяжёлое состояние" if infection_minutes >= 1440 else "Подозрение на N-17: выраженная слабость и тревога",UI.AMBER))
	var conditions: Dictionary = state.get("conditions",{})
	if conditions.is_empty(): v.add_child(UI.label("Нет зарегистрированных состояний",15,UI.MUTED))
	for id in conditions:
		var c: Dictionary = conditions[id]
		v.add_child(UI.wrap_label("%s  /  %s" % [("Болезнь от грязной воды" if c.get("kind") == "water_illness" else c.get("kind",id)),"Лечение проведено" if c.get("treated",false) else "Требует внимания"]))
	v.add_child(UI.label("БИОГРАФИЯ",20,UI.AMBER))
	v.add_child(UI.wrap_label(str(profile.get("childhood",""))))
	v.add_child(UI.wrap_label(str(profile.get("adulthood",""))))
	v.add_child(UI.label("ОТНОШЕНИЯ",20,UI.AMBER))
	var labels := {"neutral":"Нейтрально","trusts":"Доверяет","friend":"Дружба","close":"Близкий человек","dislikes":"Неприязнь","hostile":"Враждебность"}
	for r in relations:
		v.add_child(UI.wrap_label("%s / %s" % [r.get("name",""),labels.get(r.get("label","neutral"),"Нейтрально")]))
		v.add_child(UI.wrap_label("Доверие %+.0f · Симпатия %+.0f · Привязанность %.0f" % [r.get("trust",0),r.get("affinity",0),r.get("attachment",0)],UI.MUTED))
		if r.get("can_talk",false):
			v.add_child(UI.button("Поговорить с "+str(r["name"]),_dialogue_action.bind(str(profile["id"]),"dialogue:group:"+str(r["id"]))))
		if r.get("can_comfort",false):
			v.add_child(UI.button("Поддержать · 10 мин",func(): comfort_requested.emit(str(profile["id"]),str(r["id"]))))
	if extra.has("personal"):
		v.add_child(UI.button("ЛИЧНЫЕ ВЕЩИ",func(): personal_inventory_requested.emit(str(profile.get("id","")))))
	if not extra.is_empty():
		var assignments := VBoxContainer.new()
		root.add_child(assignments)
		add_dossier_policy(assignments,str(profile.get("id","")),extra)
		var history := VBoxContainer.new()
		root.add_child(history)
		add_dossier_history(history,extra)
		var pages: Array[Control] = [v,assignments,history]
		var group := ButtonGroup.new()
		for index in range(pages.size()):
			var tab := UI.button(["Состояние","Назначения","Хроника"][index])
			tab.name = "DossierTab"+str(index)
			tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			tab.toggle_mode = true
			tab.button_group = group
			tab.button_pressed = index == 0
			tab.pressed.connect(_switch_dossier_tab.bind(pages,index))
			tabs.add_child(tab)
		_switch_dossier_tab(pages,0)
	else:
		tabs.hide()

func _switch_dossier_tab(pages: Array[Control],index: int) -> void:
	for i in range(pages.size()): pages[i].visible = i == index
	if is_instance_valid(_window):
		var scroll := _window.get_parent() as ScrollContainer
		if scroll != null: scroll.set_deferred("scroll_vertical",0)

func show_duties(data: Dictionary) -> void:
	var root:=_open_window("duties","НАЗНАЧЕНИЯ ГРУППЫ")
	_duty_matrix=DutyMatrix.new()
	root.add_child(_duty_matrix)
	_duty_matrix.build(data,func(actor,job,value):duty_changed.emit(actor,job,value),func(actor,value):autonomy_changed.emit(actor,value),func(meals,wood,fuel):reserve_changed.emit(meals,wood,fuel),func(value):water_target_changed.emit(value),func(actor):dossier_requested.emit(actor))

func refresh_duties(data:Dictionary)->void:
	if _window_name=="duties" and is_instance_valid(_duty_matrix):_duty_matrix.refresh(data)

func add_dossier_policy(v: VBoxContainer,actor: String,extra: Dictionary) -> void:
	v.add_child(UI.button("Назначения всей группы",func():duties_requested.emit()))
	UI.section(v,"Текущее решение")
	var decision := UI.panel(v)
	decision.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	decision.add_child(UI.wrap_label(str(extra.get("decision","—")),UI.TEXT,18))
	if extra.has("ai_enabled"):
		var toggle:=CheckButton.new()
		toggle.name="AutonomyToggle"
		toggle.text="Самостоятельные действия и обязанности"
		toggle.button_pressed=bool(extra.get("autonomous",true))
		toggle.disabled=not bool(extra["ai_enabled"])
		toggle.toggled.connect(func(value):autonomy_changed.emit(actor,value))
		decision.add_child(toggle)
		decision.add_child(UI.wrap_label("Критические потребности остаются приоритетными даже без обычной автономии.",UI.MUTED,15))
		UI.section(v,"Очередь приказов")
		var queued: Array=extra.get("queue_labels",[])
		if queued.is_empty():v.add_child(UI.label("Нет ожидающих приказов",16,UI.MUTED))
		for i in range(queued.size()):v.add_child(UI.wrap_label("%d. %s" % [i+1,queued[i]],UI.TEXT,17))
		var cancel:=UI.button("Отменить приказы",func():close_window();orders_cancel_requested.emit(actor),not bool(extra["ai_enabled"]))
		cancel.name="CancelOrders"
		v.add_child(cancel)
	DutyPanel.build(v,extra,func(job: String,value: int): duty_changed.emit(actor,job,value))
	UI.section(v,"Общие запасы убежища")
	v.add_child(UI.wrap_label("Эти значения действуют для всей группы.",UI.MUTED,16))
	var meals := SpinBox.new()
	meals.min_value = 0
	meals.max_value = 100
	meals.value = int(extra.get("meal_target",8))
	var wood := SpinBox.new()
	wood.min_value = 0
	wood.max_value = 100
	wood.value = int(extra.get("wood_reserve",3))
	var fuel := SpinBox.new()
	fuel.min_value = 0
	fuel.max_value = 100
	fuel.value = int(extra.get("fuel_reserve",2))
	for pair in [["Цель готовых порций",meals],["Резерв дров",wood],["Резерв горючего",fuel]]:
		var row := HBoxContainer.new()
		v.add_child(row)
		var caption := UI.label(pair[0],18)
		caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(caption)
		pair[1].custom_minimum_size.x = 110
		row.add_child(pair[1])
	meals.value_changed.connect(func(_value): reserve_changed.emit(int(meals.value),int(wood.value),int(fuel.value)))
	wood.value_changed.connect(func(_value): reserve_changed.emit(int(meals.value),int(wood.value),int(fuel.value)))
	fuel.value_changed.connect(func(_value): reserve_changed.emit(int(meals.value),int(wood.value),int(fuel.value)))
	var water := SpinBox.new()
	water.min_value = 0
	water.max_value = 100
	water.value = int(extra.get("water_target",6))
	var water_row := HBoxContainer.new()
	v.add_child(water_row)
	var water_label := UI.label("Цель чистой воды",18)
	water_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	water_row.add_child(water_label)
	water.custom_minimum_size.x = 110
	water_row.add_child(water)
	water.value_changed.connect(func(value): water_target_changed.emit(int(value)))
	UI.section(v,"Поведение и безопасность")
	var pause := CheckButton.new()
	pause.text = "Автопауза при критических событиях"
	pause.button_pressed = bool(extra.get("critical_enabled",false))
	pause.toggled.connect(func(value): critical_pause_changed.emit(value))
	v.add_child(pause)
	var mode := OptionButton.new()
	var modes := ["avoid","defend","hold"]
	for label in ["Избегать боя","Защищаться","Удерживать позицию"]: mode.add_item(label)
	mode.select(maxi(0,modes.find(extra.get("combat_mode","avoid"))))
	mode.item_selected.connect(func(index): combat_mode_changed.emit(actor,modes[index]))
	v.add_child(mode)

func add_dossier_history(v: VBoxContainer,extra: Dictionary) -> void:
	UI.section(v,"События жизни")
	if extra.get("life_log",[]).is_empty() and extra.get("memories",[]).is_empty():
		v.add_child(UI.wrap_label("Пока нет записей.",UI.MUTED))
	for item in extra.get("life_log",[]):
		v.add_child(UI.wrap_label("День %d · %s" % [floori(float(item["minute"])/1440.0)+1,item["text"]]))
	var memory_titles := {"aid_stranger":"Помощь незнакомцу","refuse_stranger":"Отказ помочь незнакомцу","aid_stranger_scarce":"Помощь при нехватке запасов","refuse_stranger_scarce":"Отказ при нехватке запасов","council_override":"Решение вопреки моему голосу","talk":"Личный разговор","apology":"Извинение после ссоры","help":"Полученная помощь","rescue":"Спасение","shared_work":"Совместная работа","shared_food":"Обмен припасами","comfort":"Поддержка","insult":"Ссора","unfair_food":"Несправедливое распределение еды","betrayal":"Предательство","external_promise_kept":"Выполненное обещание незнакомцу","external_promise_broken":"Нарушенное обещание незнакомцу","promise_kept":"Выполненное обещание","promise_broken":"Нарушенное обещание","death":"Известие о гибели","intro_crash":"Авария эвакуационного автобуса","intro_sacrifice":"Самопожертвование","intro_shelter":"Прибытие в убежище"}
	var names: Dictionary = extra.get("names",{})
	for item in extra.get("memories",[]):
		var subject := str(names.get(item.get("subject_id",""),""))
		var label := str(memory_titles.get(item.get("kind",""),"Воспоминание"))
		v.add_child(UI.wrap_label("День %d · %s%s" % [floori(float(item["learned_minute"])/1440.0)+1,label,(" · "+subject) if not subject.is_empty() else ""]))

func _council_title(proposal: String,names: Dictionary) -> String:
	if proposal.begins_with("elect:"): return "Выбрать ответственным: "+str(names.get(proposal.trim_prefix("elect:"),"Товарищ"))
	if proposal.begins_with("recall:"): return "Отстранить ответственного: "+str(names.get(proposal.trim_prefix("recall:"),"Товарищ"))
	return str({"equal":"Выдать по порции тем, у кого её нет","need":"Выдать порции наиболее голодным","open":"Разрешить приём новых людей","closed":"Временно закрыть приём новых людей"}.get(proposal,proposal))

func show_council(info: Dictionary,choice: String = "") -> void:
	var v := _open_window("council","Совет группы")
	var names: Dictionary = info["names"]
	var leader: String = str(names.get(info["leader"],"Не выбран"))
	var summary := UI.panel(v)
	summary.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	summary.add_child(UI.label("Ответственный: "+leader,22))
	summary.add_child(UI.wrap_label("Приём новичков: "+("разрешён" if info["open"] else "приостановлен"),UI.COLD,17))
	summary.add_child(UI.label("Общие запасы: еда %d · вода %d" % [info["food"],info["water"]],18,UI.MUTED))
	summary.add_child(UI.wrap_label("Каждый живой участник имеет один голос. При равенстве решение не принимается.",UI.MUTED,16))
	if not info["ready"]:
		UI.section(v,"Собрание недоступно")
		if info.get("gatherable",false): v.add_child(UI.button("Собрать группу в центре убежища",_request_council_gather))
		v.add_child(UI.wrap_label("До следующего собрания: %d мин." % info["cooldown"] if int(info["cooldown"]) > 0 else "Выберите героя дома. Все живые товарищи должны находиться рядом, бодрствовать и быть в безопасности.",UI.AMBER))
	elif choice.is_empty():
		UI.section(v,"Повестка")
		v.add_child(UI.wrap_label("Голоса предварительные. Окончательное решение принимается через 10 игровых минут.",UI.MUTED,16))
		for p in info["options"]:
			var card := UI.panel(v)
			card.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
			card.add_child(UI.wrap_label(_council_title(p["proposal"],names),UI.TEXT,21))
			NarrativePanel.vote_meter(card,int(p["yes"]),int(p["total"]))
			var button := UI.button("Обсудить",show_council.bind(info,str(p["proposal"])))
			button.name = "CouncilProposal_"+str(p["proposal"]).validate_node_name()
			card.add_child(button)
	else:
		for p in info["options"]:
			if p["proposal"] != choice: continue
			UI.section(v,_council_title(choice,names))
			NarrativePanel.vote_meter(v,int(p["yes"]),int(p["total"]))
			for vote in p["votes"]: NarrativePanel.vote_row(v,vote,names)
			if not p["allocation"].is_empty():
				var recipients: Array[String] = []
				for id in p["allocation"]: recipients.append(str(names.get(id,id)))
				v.add_child(UI.wrap_label("Порции получат: "+", ".join(recipients),UI.TEXT,17))
			var submit := UI.button("Вынести на голосование · 10 мин",_dialogue_action.bind(str(info["actor"]),"home:council:vote:"+choice))
			submit.name = "CouncilVote"
			UI.accent(submit)
			v.add_child(submit)
			if p["force_allowed"]:
				var force := UI.button("Продавить решение · потеря доверия",_dialogue_action.bind(str(info["actor"]),"home:council:force:"+choice))
				force.name = "CouncilForce"
				UI.danger(force)
				v.add_child(force)
				v.add_child(UI.wrap_label("Несогласные запомнят, что их мнение проигнорировали.",UI.AMBER,16))
		v.add_child(UI.button("Вернуться к повестке",show_council.bind(info,"")))
	if not info["history"].is_empty():
		UI.section(v,"Последнее решение")
		var entry: Dictionary = info["history"].back()
		v.add_child(UI.wrap_label(_council_title(entry["proposal"],names)+" · "+("принято вопреки голосам" if entry["forced"] else ("принято" if entry["passed"] else "отклонено")),UI.AMBER if entry["forced"] else (UI.GREEN if entry["passed"] else UI.RED),20))
		NarrativePanel.vote_meter(v,int(entry["yes"]),int(entry["total"]))
		for vote in entry["votes"]: NarrativePanel.vote_row(v,vote,names)
		if entry["forced"]: v.add_child(UI.wrap_label("Несогласные запомнят, что их мнение проигнорировали.",UI.AMBER))
	v.add_child(UI.button("Закрыть",close_window))


func _request_council_gather() -> void:
	close_window()
	council_gather_requested.emit()

func show_factions(contacts: Array,people: Array = [],visit: Dictionary = {}) -> void:
	var v := _open_window("factions","КОНТАКТЫ И ДОГОВОРЁННОСТИ")
	if not visit.is_empty():
		v.add_child(UI.label("ПОСЛАННИК У УБЕЖИЩА",22,UI.AMBER))
		v.add_child(UI.wrap_label("%s: %s × 2 · осталось %d мин. Выберите героя и нажмите ПКМ у выхода." % [visit["name"],Catalog.ITEMS.get(visit["item"],visit["item"]),visit["remaining"]]))
	if contacts.is_empty() and people.is_empty() and visit.is_empty(): v.add_child(UI.wrap_label("Пока нет известных групп. Исследуйте город.",UI.MUTED))
	for entry in contacts:
		v.add_child(UI.label(str(entry["name"]),22,UI.AMBER))
		v.add_child(UI.wrap_label("%s · Репутация %+d · Устойчивость %d%%" % [entry["opinion"],entry["trust"],entry.get("stability",75)]))
		if not str(entry.get("need","")).is_empty(): v.add_child(UI.wrap_label("Нужны припасы: "+str(Catalog.ITEMS.get(entry["need"],entry["need"])),UI.AMBER))
		v.add_child(UI.wrap_label("Место встречи: "+str(entry.get("location_name",""))))
		var contract := str(entry["contract"])
		v.add_child(UI.wrap_label(str({"offered":"Просьба доступна","active":"Обязательство принято","completed":"Обязательство выполнено","failed":"Обязательство нарушено"}[contract])+": "+str(entry["request"])))
		if contract == "active": v.add_child(UI.label("Осталось %d ч %d мин" % [floori(float(entry["remaining"])/60.0),int(entry["remaining"])%60]))
		if entry["pact"]: v.add_child(UI.wrap_label("Заключён договор о ненападении."))
	for p in people:
		v.add_child(UI.label(str(p["name"])+" · "+str(p["profession"]),20,UI.AMBER))
		v.add_child(UI.wrap_label(str(p.get("location_name",""))+" · "+str({"waiting":"Нуждается в помощи","helped":"Получил помощь","relocating":"Идёт к другому убежищу","settled":"Устроился в другом убежище","escorting":"Следует с группой","joined":"В нашей группе","departed":"Ушёл","lost":"Пропал"}[p["phase"]])))
		if p["phase"] in ["waiting","helped"]: v.add_child(UI.wrap_label("Здоровье: %d%% · До ухода: %d ч" % [p["health"],ceili(float(p["remaining"])/60.0)]))
		var story: Dictionary = p.get("story",{})
		var promise := str(story.get("promise","none"))
		if promise != "none": v.add_child(UI.wrap_label(str({"active":"Обещано вернуться с медикаментом и бинтом","kept":"Обещание выполнено","broken":"Обещание нарушено"}[promise])))
		if promise == "active": v.add_child(UI.wrap_label("Крайний срок: день %d, %02d:%02d" % [floori(float(story["due"])/1440.0)+1,floori(float(story["due"]%1440)/60.0),story["due"]%60],UI.AMBER))
		if p["phase"] == "relocating": v.add_child(UI.wrap_label("Направление: "+str({"north":"Северные","mechanics":"Механики"}.get(story.get("destination",""),"Неизвестно"))))
		if story.get("reunion",false): v.add_child(UI.wrap_label("Повторная встреча состоялась."))
	v.add_child(UI.button("Обновить",func(): factions_requested.emit()))

func show_infrastructure(info: Dictionary,names: Dictionary) -> void:
	var v := _open_window("infrastructure","СОСТОЯНИЕ УБЕЖИЩА")
	var security: Dictionary = info.get("defense",{})
	if not security.is_empty():
		v.add_child(UI.wrap_label("Шум снаружи: %.0f%% · замечено снаружи: %d · внутри: %d" % [100.0*security["noise"],security["nearby"],security["inside"]],UI.AMBER))
	var power: Dictionary = info["power"]
	v.add_child(UI.label("Электросеть: %d / %d Вт · покрытие %.0f%%" % [power.get("supply",0),power.get("demand",0),100.0*float(power.get("fraction",0.0))],20,UI.AMBER))
	v.add_child(UI.label("Дрова: %d · Топливо: %d" % [info["wood"],info["fuel"]]))
	for id in info["rooms"]:
		var room: Dictionary = info["rooms"][id]
		v.add_child(UI.wrap_label("Помещение %s: %+.1f °C · утепление %.0f%% · свет %.0f%%" % [id,room["temperature"],100.0*room["insulation"],100.0*room["light"]]))
	for device in info["devices"]:
		var name := str(names.get(device["id"],device["kind"]))
		var panel := UI.panel(v)
		panel.add_child(UI.label("%s · состояние %.1f%%" % [name,device["integrity"]],18))
		if device["kind"] in ["heater","generator","lamp"]:
			panel.add_child(UI.label("Включено" if device["on"] else "Выключено",15,UI.MUTED))
		if device["kind"] == "lamp" and not device["electric"]: panel.add_child(UI.label("Автономная лампа · горючее",15,UI.MUTED))
		if device["burn"] > 0: panel.add_child(UI.label("Остаток топлива: %d мин" % device["burn"],15))
		if device["electric"]: panel.add_child(UI.label("Потребление: %d Вт · питание %.0f%%" % [device["demand"],100.0*device["fraction"]],15))
	v.add_child(UI.button("Обновить",func(): infrastructure_requested.emit()))

func show_construction(sites: Array,entries: Dictionary,stock: Dictionary,actor: String,message: String = "",blocker: String = "") -> void:
	var v := _open_window("construction","Строительство")
	ConstructionPanel.build(v,sites,entries,stock,actor,_construction_selection,func(verb: String,slot: String,blueprint: String): construction_command.emit(verb,slot,blueprint),func(): construction_requested.emit(),message,blocker)


func show_personal_inventory(actor: String,info: Dictionary,message: String = "") -> void:
	if _inventory_selection.get("actor","") != actor:
		_inventory_selection = {"actor":actor,"source":"items","item":"","quantity":1,"category":"all","search":""}
	var v := _open_window("personal_inventory","Личные вещи / "+str(info.get("name","")))
	InventoryPanel.build(v,info,_inventory_selection,func(verb: String,item: String,quantity: int,target: String): _personal_command(actor,verb,item,quantity,target),func(): personal_inventory_requested.emit(actor+":back"),message)


func _personal_command(actor: String,verb: String,item: String,quantity: int,target: String) -> void:
	personal_inventory_command.emit(actor,verb,item,quantity,target)

func show_inventory(stock: Dictionary,title: String = "ЗАПАСЫ УБЕЖИЩА") -> void:
	var v:=_open_window("inventory",title)
	var types:=0
	for id in Catalog.ITEMS:
		if int(stock.get(id,0))>0:types+=1
	v.add_child(UI.label("В наличии: %d видов · %.1f кг" % [types,float(Catalog.weight(stock))/1000.0],20,UI.MUTED))
	var groups:Dictionary={"Еда и вода":["meal","raw_food","water","dirty_water"],"Медицина":["medicine","bandage"],"Материалы и топливо":["wood","boards","cloth","metal","components","fuel","ammo"],"Экипировка":["backpack","winter_coat","insulated_coat","knife","knife_worn","knife_broken","pistol","pistol_worn","pistol_broken"]}
	for group in groups:
		var present:Array=[]
		for id in groups[group]:
			if int(stock.get(id,0))>0:present.append(id)
		if present.is_empty():continue
		UI.section(v,str(group))
		var grid:=GridContainer.new()
		grid.columns=3
		v.add_child(grid)
		for id in present:
			var cell:=UI.panel(grid)
			cell.custom_minimum_size.y=66
			var row:=HBoxContainer.new()
			cell.add_child(row)
			row.add_child(ItemArt.image(str(id),Vector2(36,36)))
			var col:=VBoxContainer.new()
			col.size_flags_horizontal=Control.SIZE_EXPAND_FILL
			row.add_child(col)
			col.add_child(UI.wrap_label(str(Catalog.ITEMS[id]),UI.TEXT,17))
			col.add_child(UI.label("×"+str(stock[id]),22))
	if types==0:v.add_child(UI.wrap_label("Склад пуст.",UI.MUTED,20))
	v.add_child(UI.wrap_label("Общие запасы убежища. Для переноса откройте личные вещи персонажа рядом со складом.",UI.MUTED,16))

func show_map(locations: Array,actors: Array,active: Dictionary = {},blocker: String = "") -> void:
	var v := _open_window("map","Карта города")
	_expedition_panel = ExpeditionMapPanel.new()
	_expedition_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_child(_expedition_panel)
	_expedition_panel.build(locations,actors,active,_request_expedition,_selected,maxf(320.0,_overlay.size.x-52.0),blocker)
	_city_map = _expedition_panel.map

func refresh_map(locations: Array,actors: Array,active: Dictionary,blocker: String = "") -> void:
	if _window_name=="map" and is_instance_valid(_expedition_panel):
		_expedition_panel.departure_blocker = blocker
		_expedition_panel.update_data(locations,actors,active)

func _request_expedition(id: String,members: Array[String]) -> void:
	if not members.is_empty(): expedition_requested.emit(id,members.duplicate())

func show_journal(events: Array) -> void:
	var v := _open_window("journal","Журнал событий")
	NarrativePanel.journal(v,events)


func show_pause(can_save: bool = false,can_load: bool = false,message: String = "") -> void:
	var v := _open_window("pause","ПАУЗА")
	if not message.is_empty(): v.add_child(UI.wrap_label(message,UI.RED))
	var resume := UI.button("ПРОДОЛЖИТЬ",func(): close_window(); resume_requested.emit())
	UI.accent(resume)
	v.add_child(resume)
	v.add_child(UI.button("СОХРАНИТЬ",func(): save_requested.emit(),not can_save))
	v.add_child(UI.button("ЗАГРУЗИТЬ",func(): load_requested.emit(),not can_load))
	v.add_child(UI.button("НАСТРОЙКИ",func(): settings_requested.emit()))
	var shelter_actions:=GridContainer.new();shelter_actions.columns=3;v.add_child(shelter_actions)
	for pair in [["Дом",func(): infrastructure_requested.emit()],["Строительство",func(): construction_requested.emit()],["Контакты",func(): factions_requested.emit()],["Совет",func(): council_requested.emit()]]:
		shelter_actions.add_child(UI.button(pair[0],pair[1]))
	v.add_child(UI.button("ГЛАВНОЕ МЕНЮ",func(): main_menu_requested.emit()))

func show_save_slots(infos: Array[Dictionary],saving: bool,message: String = "") -> void:
	var v := _open_window("save_slots" if saving else "load_slots","СОХРАНИТЬ ИГРУ" if saving else "ЗАГРУЗИТЬ ИГРУ")
	if not message.is_empty(): v.add_child(UI.wrap_label(message,UI.AMBER))
	for info in infos:
		var id: String = info["id"]
		if saving and id in ["legacy","ironman"]: continue
		var row := HBoxContainer.new()
		v.add_child(row)
		var details := VBoxContainer.new()
		details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(details)
		details.add_child(UI.label(info["title"],18,UI.AMBER))
		details.add_child(UI.wrap_label(info["detail"],UI.MUTED,14))
		var b := UI.button("СОХРАНИТЬ" if saving else "ЗАГРУЗИТЬ",_slot_chosen.bind(id,saving),not saving and not info["available"])
		row.add_child(b)
	v.add_child(UI.button("НАЗАД",func(): slot_back_requested.emit()))

func _slot_chosen(id: String,saving: bool) -> void:
	if saving: slot_save_requested.emit(id)
	else: slot_load_requested.emit(id)

func show_loading(message: String,progress: float,kind: String = "forest") -> void:
	var v := _open_window("loading","ЗАГРУЗКА")
	var background := Art.image(v,str(Art.LOADING.get(kind,Art.LOADING["forest"])),true)
	background.custom_minimum_size = Vector2(0,280)
	v.add_child(UI.wrap_label(message,UI.MUTED))
	var bar := ProgressBar.new()
	bar.max_value = 1.0
	bar.value = clampf(progress,0.0,1.0)
	v.add_child(bar)

func close_context() -> void:
	if is_instance_valid(_context):
		_context.hide()
		_context.queue_free()
	_context = null
	_context_scroll=null
	_context_body=null

func show_dialogue(actor: String,actor_name: String,graph: Dictionary,page_id: String = "root",history: Array = []) -> void:
	var pages: Dictionary = graph.get("pages",{})
	if not pages.has(page_id): return
	var v := _open_window("dialogue","Разговор")
	NarrativePanel.dialogue(v,actor_name,graph,page_id,history,func(next_id: String,prior: Array): show_dialogue(actor,actor_name,graph,next_id,prior),func(action: String): _dialogue_action(actor,action),close_window)


func _dialogue_action(actor: String,action: String) -> void:
	close_window()
	action_requested.emit(actor,action,false)

func _context_bottom() -> float:
	var rail:float=_hud.size.y if is_instance_valid(_hud) and _hud.visible else 0.0
	return maxf(0.0,size.y-rail-(39.0*_reference.scale_factor if rail>0 else 0.0)-12.0)

func _begin_context(title: String,actor_name: String,at: Vector2,width: float) -> VBoxContainer:
	close_context()
	_context_anchor=at
	_context=PanelContainer.new()
	_context.name="WorldContext"
	var surface:=UI.window_style()
	surface.content_margin_left=12;surface.content_margin_right=12
	surface.content_margin_top=10;surface.content_margin_bottom=10
	surface.shadow_size=8
	_context.add_theme_stylebox_override("panel",surface)
	add_child(_context)
	var column:=VBoxContainer.new()
	column.add_theme_constant_override("separation",6)
	_context.add_child(column)
	var header:=HBoxContainer.new()
	column.add_child(header)
	var heading:=UI.wrap_label(title,UI.TEXT,24)
	heading.add_theme_font_override("font",UI.heading_font())
	heading.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	header.add_child(heading)
	var dismiss:=UI.button("",close_context)
	dismiss.icon=HudIcons.icon("close")
	dismiss.expand_icon=true
	dismiss.add_theme_constant_override("icon_max_width",18)
	dismiss.custom_minimum_size=Vector2(36,36)
	dismiss.tooltip_text="Закрыть · Esc"
	header.add_child(dismiss)
	if not actor_name.is_empty():column.add_child(UI.wrap_label("Исполнитель: "+actor_name,UI.MUTED,16))
	var line:=ColorRect.new()
	line.color=UI.BORDER;line.custom_minimum_size.y=1
	line.mouse_filter=Control.MOUSE_FILTER_IGNORE
	column.add_child(line)
	_context_scroll=ScrollContainer.new()
	_context_scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	_context_scroll.custom_minimum_size=Vector2(minf(width,maxf(180.0,size.x-52.0)),44)
	column.add_child(_context_scroll)
	_context_body=VBoxContainer.new()
	_context_body.add_theme_constant_override("separation",6)
	_context_body.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	_context_scroll.add_child(_context_body)
	column.add_child(UI.wrap_label("Shift + ЛКМ — добавить в очередь",UI.MUTED,14))
	return _context_body

func _finish_context() -> void:
	if not is_instance_valid(_context):return
	var cap:float=minf(480.0,maxf(64.0,_context_bottom()*.65-96.0))
	_context_scroll.custom_minimum_size.y=clampf(_context_body.get_combined_minimum_size().y,44.0,cap)
	_context.reset_size()
	_clamp_context()
	_fit_context.call_deferred(_context)

func _fit_context(panel: PanelContainer) -> void:
	if not is_instance_valid(panel) or panel!=_context:return
	var cap:float=minf(480.0,maxf(64.0,_context_bottom()*.65-96.0))
	_context_scroll.custom_minimum_size.y=clampf(_context_body.get_combined_minimum_size().y,44.0,cap)
	panel.reset_size()
	_clamp_context()

func show_station(actor: String,title: String,info: Dictionary,actions: Array,at: Vector2) -> void:
	var content:=_begin_context(title,str(info.get("actor_name","")),at,414.0)
	StationPanel.build(content,info,actions,func(id: String): _request_action(actor,id))
	_finish_context()

func show_context(actor: String,title: String,actions: Array,at: Vector2,dialogue: String = "",actor_name: String = "") -> void:
	var content:=_begin_context(title,actor_name,at,330.0)
	ContextActions.build(content,actions,func(id: String):_request_action(actor,id),dialogue)
	_finish_context()

func _clamp_context() -> void:
	if not is_instance_valid(_context):return
	var w:float=_context.size.x
	var h:float=_context.size.y
	var bottom:=_context_bottom()
	var x:float=_context_anchor.x+14.0
	var y:float=_context_anchor.y+12.0
	if x+w>size.x-12.0:x=_context_anchor.x-w-14.0
	if y+h>bottom:y=_context_anchor.y-h-12.0
	_context.position=Vector2(clampf(x,12.0,maxf(12.0,size.x-w-12.0)),clampf(y,12.0,maxf(12.0,bottom-h)))

func _request_action(actor: String,id: String) -> void:
	close_context()
	action_requested.emit(actor,id,Input.is_key_pressed(KEY_SHIFT))
