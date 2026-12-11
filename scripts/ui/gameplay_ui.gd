extends Control
## Presentation only. Controller supplies known information and validates all emitted requests.
const Portraits = preload("res://scripts/ui/portrait_library.gd")
const UI = preload("res://scripts/ui/survival_theme.gd")
const Catalog = preload("res://scripts/inventory/item_catalog.gd")
const Art = preload("res://scripts/ui/menu_art.gd")
const CityMap = preload("res://scripts/ui/city_map.gd")
const CityData = preload("res://scripts/ui/city_map_data.gd")
const RES_SHORT := {"raw_food":"Сырьё","meal":"Еда","water":"Вода","wood":"Дрова","boards":"Доски","metal":"Металл","components":"Детали","cloth":"Ткань","medicine":"Лекарства","bandage":"Бинты","fuel":"Топливо","ammo":"Боезапас"}
const NEEDS := [["health","Здоровье"],["satiety","Сытость"],["hydration","Гидратация"],["energy","Энергия"],["body_temperature","Температура тела"],["fear","Страх"],["morale","Мораль"],["pain","Боль"]]
signal survivor_selected(id: String,additive: bool)
signal camera_focus_requested(id: String)
signal speed_requested(speed: int)
signal pause_requested
signal system_menu_requested
signal map_requested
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
signal duty_changed(actor: String,job: String,priority: int)
signal combat_mode_changed(actor: String,mode: String)
signal reserve_changed(meals: int,wood: int,fuel: int)
signal water_target_changed(value: int)
signal critical_pause_changed(enabled: bool)
signal tutorial_skipped
signal comfort_requested(actor: String,target: String)
signal personal_inventory_requested(actor: String)
signal personal_inventory_command(actor: String,verb: String,item: String,quantity: int,target: String)

const HUD_HEIGHT := 210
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

func _build_tutorial() -> void:
	_tutorial_panel = PanelContainer.new()
	add_child(_tutorial_panel)
	_tutorial_panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_tutorial_panel.offset_left = -440
	_tutorial_panel.offset_right = -16
	_tutorial_panel.offset_top = 16
	_tutorial_panel.offset_bottom = 16
	_tutorial_panel.add_theme_stylebox_override("panel",UI.metal("panel",10))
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
	_hud = PanelContainer.new()
	add_child(_hud)
	_hud.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_hud.offset_top = -HUD_HEIGHT
	_hud.add_theme_stylebox_override("panel",UI.metal("panel",10))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation",10)
	_hud.add_child(row)
	_resource_scroll = ScrollContainer.new()
	_resource_scroll.custom_minimum_size.x = 280
	_resource_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_resource_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	row.add_child(_resource_scroll)
	_resources = GridContainer.new()
	_resources.columns = 6
	_resources.add_theme_constant_override("h_separation",6)
	_resources.add_theme_constant_override("v_separation",3)
	_resources.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_resource_scroll.add_child(_resources)
	var center := VBoxContainer.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(center)
	_time = UI.label("—",24,UI.AMBER)
	_time.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_time.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	center.add_child(_time)
	_portrait_scroll = ScrollContainer.new()
	_portrait_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_portrait_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_portrait_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	center.add_child(_portrait_scroll)
	_portraits = HBoxContainer.new()
	_portraits.add_theme_constant_override("separation",6)
	_portraits.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_portraits.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_portrait_scroll.add_child(_portraits)
	var right := VBoxContainer.new()
	right.custom_minimum_size.x = 172
	row.add_child(right)
	_tasks = UI.wrap_label("Нет активных заданий",UI.MUTED,20)
	_tasks.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_child(_tasks)
	for pair in [["Карта",func(): map_requested.emit()],["Стройка",func(): construction_requested.emit()],["Дом",func(): infrastructure_requested.emit()],["Контакты",func(): factions_requested.emit()],["Совет",func(): council_requested.emit()],["Журнал",func(): journal_requested.emit()],["Меню",func(): system_menu_requested.emit()]]:
		var b := UI.button(pair[0],pair[1])
		b.custom_minimum_size.y = 38
		b.add_theme_font_size_override("font_size",20)
		b.add_theme_stylebox_override("normal",UI.metal("normal",4))
		right.add_child(b)
	var time_controls := VBoxContainer.new()
	time_controls.custom_minimum_size.x = 190
	time_controls.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(time_controls)
	_pause_button = UI.button("Ⅱ  Пауза",func(): pause_requested.emit())
	time_controls.add_child(_pause_button)
	var time_row := HBoxContainer.new()
	time_row.add_theme_constant_override("separation",4)
	time_controls.add_child(time_row)
	for speed in [1,2,4]:
		var b := UI.button("×%d" % speed,_speed.bind(speed))
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.add_theme_stylebox_override("normal",UI.metal("normal",4))
		time_row.add_child(b)
		_speed_buttons[speed] = b
	resized.connect(_resize_hud)
	_resize_hud()

func _resize_hud() -> void:
	if not is_instance_valid(_resource_scroll): return
	_resource_scroll.custom_minimum_size.x = clampf(size.x*0.235,280.0,450.0)
	_resources.columns = 6

func _speed(speed: int) -> void:
	speed_requested.emit(speed)

func update_hud(stock: Dictionary,actors: Array,clock_text: String,temperature: float,days_left: int,task_text: String,selected_ids: Array[String] = []) -> void:
	_time.text = "%s   |   %+.0f °C   |   ДО ЭВАКУАЦИИ: %d ДН." % [clock_text,temperature,maxi(0,days_left)]
	_tasks.text = task_text
	_pause_button.text = "▶  Продолжить" if "ПАУЗА" in clock_text else "Ⅱ  Пауза"
	for speed in _speed_buttons:
		var b: Button = _speed_buttons[speed]
		if ("×%d" % speed) in clock_text: UI.accent(b)
		else: b.add_theme_stylebox_override("normal",UI.metal("normal",4))
	_selected = selected_ids.duplicate()
	for id in RES_SHORT:
		if not stock.has(id) and not _resource_values.has(id): continue
		if not _resource_values.has(id):
			var cell := VBoxContainer.new()
			cell.custom_minimum_size.x = 65
			cell.add_theme_constant_override("separation",1)
			cell.mouse_filter = Control.MOUSE_FILTER_STOP
			var icon := Art.image(cell,"res://assets/ui/icons/resources/"+id+".svg")
			icon.custom_minimum_size = Vector2(40,40)
			if icon.texture == null: cell.add_child(UI.label(RES_SHORT[id],12,UI.MUTED))
			cell.tooltip_text = str(Catalog.ITEMS.get(id,RES_SHORT[id]))
			var amount := UI.label("0",26)
			amount.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			cell.add_child(amount)
			_resources.add_child(cell)
			_resource_values[id] = amount
		_resource_values[id].text = str(stock.get(id,0))
	var ids: Array[String] = []
	for a in actors: ids.append(str(a.get("id","")))
	if ids != _last_roster:
		_clear(_portraits)
		_actor_buttons.clear()
		_last_roster = ids
		for a in actors:
			var id: String = str(a.get("id",""))
			if id.is_empty(): continue
			var b := UI.button("",_select.bind(id))
			b.custom_minimum_size = Vector2(208,136)
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			b.add_theme_font_size_override("font_size",22)
			b.add_theme_constant_override("icon_max_width",86)
			b.clip_text = true
			b.alignment = HORIZONTAL_ALIGNMENT_LEFT
			b.size_flags_vertical = Control.SIZE_EXPAND_FILL
			_portraits.add_child(b)
			_actor_buttons[id] = b
	for a in actors:
		var id: String = str(a.get("id",""))
		if not _actor_buttons.has(id): continue
		var b: Button = _actor_buttons[id]
		var health: float = float(a.get("health",0.0))
		var portrait: Texture2D = a.get("portrait",null) as Texture2D
		b.icon = portrait if portrait != null else Portraits.texture(str(a.get("portrait_id","")))
		b.expand_icon = true
		b.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.vertical_icon_alignment = VERTICAL_ALIGNMENT_CENTER
		b.text = "%s\nЗД %d%%\n%s" % [str(a.get("name",id)),roundi(health),str(a.get("task","—"))]
		b.tooltip_text = b.text + ("\n" + str(a.get("critical","")) if not str(a.get("critical","")).is_empty() else "")
		b.disabled = health <= 0.0
		if id in _selected: UI.accent(b)
		else: b.remove_theme_stylebox_override("normal")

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
	_window_name = ""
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
	_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_overlay.offset_left = 100
	_overlay.offset_right = -100
	_overlay.offset_top = 34
	_overlay.offset_bottom = -HUD_HEIGHT-12
	var main := VBoxContainer.new()
	_overlay.add_child(main)
	var header := HBoxContainer.new()
	main.add_child(header)
	var heading := UI.label(title,25)
	heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(heading)
	header.add_child(UI.button("×",_dismiss_window))
	var line := ColorRect.new()
	line.color = UI.RED
	line.custom_minimum_size.y = 2
	main.add_child(line)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	main.add_child(scroll)
	_window = VBoxContainer.new()
	_window.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_window)
	return _window

func show_dossier(profile: Dictionary,state: Dictionary,relations: Array = [],extra: Dictionary = {}) -> void:
	var v := _open_window("dossier",str(profile.get("first_name",""))+" "+str(profile.get("last_name","")))
	var appearance: Dictionary = profile.get("appearance",{})
	Portraits.view(v,str(appearance.get("portrait_id","")),Vector2(120,120))
	v.add_child(UI.wrap_label("%s  /  %s лет" % [profile.get("profession_name",""),profile.get("age","—")],UI.AMBER))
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
	if not extra.is_empty(): add_dossier_policy(v,str(profile.get("id","")),extra)

func add_dossier_policy(v: VBoxContainer,actor: String,extra: Dictionary) -> void:
	v.add_child(UI.label("РЕШЕНИЕ AI",20,UI.AMBER))
	v.add_child(UI.wrap_label(str(extra.get("decision","—"))))
	v.add_child(UI.label("ОБЯЗАННОСТИ",20,UI.AMBER))
	var labels := {"cooking":"Готовка","heating":"Отопление","repair":"Ремонт","craft":"Изготовление бинтов","water":"Водоснабжение","guard":"Ночная охрана"}
	for job in labels:
		var row := HBoxContainer.new()
		v.add_child(row)
		row.add_child(UI.label(labels[job]))
		var select := OptionButton.new()
		for value in ["Выкл.","1 — высокий","2","3","4 — низкий"]: select.add_item(value)
		select.select(int(extra.get("priorities",{}).get(job,0)))
		select.item_selected.connect(func(value): duty_changed.emit(actor,job,value))
		row.add_child(select)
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
		row.add_child(UI.label(pair[0]))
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
	water_row.add_child(UI.label("Цель чистой воды"))
	water_row.add_child(water)
	water.value_changed.connect(func(value): water_target_changed.emit(int(value)))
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
	v.add_child(UI.label("ХРОНИКА",20,UI.AMBER))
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
	var v := _open_window("council","СОВЕТ ГРУППЫ")
	var names: Dictionary = info["names"]
	var leader: String = str(names.get(info["leader"],"Не выбран"))
	v.add_child(UI.wrap_label("Ответственный: "+leader+" · Приём новичков: "+("разрешён" if info["open"] else "приостановлен"),UI.AMBER,20))
	v.add_child(UI.wrap_label("Общий запас: еда %d · вода %d. Каждый живой участник имеет один голос. При равенстве решение не принимается." % [info["food"],info["water"]]))
	if not info["ready"]:
		if info.get("gatherable",false): v.add_child(UI.button("Собрать группу в центре убежища",_request_council_gather))
		v.add_child(UI.wrap_label("До следующего собрания: %d мин." % info["cooldown"] if int(info["cooldown"]) > 0 else "Выберите героя дома. Все живые товарищи должны находиться рядом, бодрствовать и быть в безопасности.",UI.AMBER))
	elif choice.is_empty():
		v.add_child(UI.wrap_label("Выберите вопрос для обсуждения. Голоса ниже — предварительная оценка; окончательное решение после 10 игровых минут.",UI.MUTED))
		for p in info["options"]:
			var title := _council_title(p["proposal"],names)
			v.add_child(UI.button(title+" · %d/%d за" % [p["yes"],p["total"]],show_council.bind(info,str(p["proposal"]))))
	else:
		for p in info["options"]:
			if p["proposal"] != choice: continue
			v.add_child(UI.label(_council_title(choice,names),23,UI.AMBER))
			for vote in p["votes"]:
				v.add_child(UI.wrap_label(str(names.get(vote["id"],vote["id"]))+" · "+("ЗА" if vote["yes"] else "ПРОТИВ"),UI.AMBER,19))
				v.add_child(UI.wrap_label(str(vote["reason"]),UI.TEXT,19))
			if not p["allocation"].is_empty():
				var recipients: Array[String] = []
				for id in p["allocation"]: recipients.append(str(names.get(id,id)))
				v.add_child(UI.wrap_label("Порции получат: "+", ".join(recipients)))
			v.add_child(UI.button("Вынести на голосование · 10 мин",_dialogue_action.bind(str(info["actor"]),"home:council:vote:"+choice)))
			if p["force_allowed"]: v.add_child(UI.button("Продавить решение · потеря доверия",_dialogue_action.bind(str(info["actor"]),"home:council:force:"+choice)))
		v.add_child(UI.button("Вернуться к повестке",show_council.bind(info,"")))
	v.add_child(HSeparator.new())
	if not info["history"].is_empty():
		var entry: Dictionary = info["history"].back()
		v.add_child(UI.wrap_label("Последнее решение: "+_council_title(entry["proposal"],names)+" · "+("принято вопреки голосам" if entry["forced"] else ("принято" if entry["passed"] else "отклонено"))+" (%d/%d)." % [entry["yes"],entry["total"]]))
		for vote in entry["votes"]:
			v.add_child(UI.wrap_label(str(names.get(vote["id"],vote["id"]))+" · "+("ЗА" if vote["yes"] else "ПРОТИВ")+": "+str(vote["reason"]),UI.TEXT,18))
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

func show_construction(sites: Array,entries: Dictionary,stock: Dictionary,actor: String,message: String = "") -> void:
	var v := _open_window("construction","СТРОИТЕЛЬСТВО")
	v.add_child(UI.wrap_label("Исполнитель: "+actor+". Материалы резервируются при размещении. Незаконченные этапы можно продолжить или отменить.",UI.MUTED))
	if not message.is_empty(): v.add_child(UI.wrap_label(message,UI.AMBER))
	for entry in sites:
		var slot := str(entry["slot"])
		var site: Dictionary = entry["site"]
		var panel := UI.panel(v)
		panel.add_child(UI.label("Место "+slot.trim_prefix("build_").to_upper()+" · "+str(entry["title"]),20,UI.AMBER))
		if site.is_empty():
			var choice := OptionButton.new()
			var ids: Array = entries.keys()
			for id in ids:
				var def: Dictionary = entries[id]
				var cost: Array[String] = []
				for item in def["cost"]: cost.append("%s %d/%d" % [Catalog.ITEMS[item],stock.get(item,0),def["cost"][item]])
				choice.add_item(str(def["title"])+" · "+", ".join(cost))
			panel.add_child(choice)
			panel.add_child(UI.button("Разместить чертёж",func(): construction_command.emit("place",slot,str(ids[choice.selected])),actor.is_empty()))
		else:
			var bar := ProgressBar.new()
			bar.max_value = float(entry["total"])
			bar.value = float(site["progress"])
			panel.add_child(bar)
			panel.add_child(UI.label("Готово" if site["complete"] else "%d / %d ед. работы" % [site["progress"],entry["total"]]))
			if not site["complete"]:
				panel.add_child(UI.button("Назначить выбранного героя",func(): construction_command.emit("work",slot,""),actor.is_empty()))
				panel.add_child(UI.button("Отменить и вернуть материалы",func(): construction_command.emit("cancel",slot,""),actor.is_empty()))
	v.add_child(UI.button("Обновить",func(): construction_requested.emit()))

func show_personal_inventory(actor: String,info: Dictionary,message: String = "") -> void:
	var v := _open_window("personal_inventory","ЛИЧНЫЕ ВЕЩИ / "+str(info.get("name","")))
	v.add_child(UI.label("Вес: %.2f / %.2f кг" % [float(info["weight"])/1000.0,float(info["capacity"])/1000.0],20,UI.AMBER))
	if not message.is_empty(): v.add_child(UI.wrap_label(message,UI.AMBER))
	var gear: Dictionary = info["equipment"]
	v.add_child(UI.label("ЭКИПИРОВКА",20,UI.AMBER))
	for slot in ["back","body","hand"]:
		var item := str(gear.get(slot,""))
		var row := HBoxContainer.new()
		v.add_child(row)
		row.add_child(UI.label(str({"back":"Спина","body":"Одежда","hand":"Руки"}[slot])+": "+str(Catalog.ITEMS.get(item,"Пусто"))))
		if not item.is_empty():
			row.add_child(UI.button("Снять",_personal_command.bind(actor,"unequip",slot,1,""),not bool(info["at_home"])))
	var items: Dictionary = info["items"]
	v.add_child(UI.label("В РЮКЗАКЕ И КАРМАНАХ",20,UI.AMBER))
	if items.is_empty(): v.add_child(UI.label("Пусто",16,UI.MUTED))
	for item in items:
		var row := HBoxContainer.new()
		v.add_child(row)
		row.add_child(UI.label("%s × %d" % [Catalog.ITEMS[item],items[item]]))
		if item == "meal": row.add_child(UI.button("Поесть · 5 мин",_personal_command.bind(actor,"use",item,1,""),not bool(info.get("usable",false)) or float(info.get("satiety",100.0)) >= 100.0))
		if item in ["water","dirty_water"]:
			row.add_child(UI.button("Пить · 3 мин" if item == "water" else "Пить грязную (болезнь!)",_personal_command.bind(actor,"use",item,1,""),not bool(info.get("usable",false)) or float(info.get("hydration",100.0)) >= 100.0))
		if item == "medicine":
			for condition in info.get("conditions",{}):
				if not info["conditions"][condition].get("treated",false):
					row.add_child(UI.button("Лечить · 15 мин: "+str(info["conditions"][condition]["kind"]),_personal_command.bind(actor,"use",item,1,str(condition)),not bool(info.get("usable",false)) or int(items.get("bandage",0)) < 1))
		if Catalog.EQUIPMENT.has(item): row.add_child(UI.button("Надеть",_personal_command.bind(actor,"equip",item,1,""),not bool(info["at_home"])))
		row.add_child(UI.button("На склад",_personal_command.bind(actor,"store",item,1,""),not bool(info["storage_access"])))
		for peer in info["peers"]:
			row.add_child(UI.button("Передать: "+str(peer["name"]),_personal_command.bind(actor,"transfer",item,1,str(peer["id"]))))
	v.add_child(UI.label("ЗАПАСЫ УБЕЖИЩА",20,UI.AMBER))
	if not bool(info["storage_access"]):
		v.add_child(UI.wrap_label("Для обмена со складом подведите персонажа к стеллажу (ПКМ по полу рядом с ним).",UI.MUTED))
	else:
		for item in info["stock"]:
			var row := HBoxContainer.new()
			v.add_child(row)
			row.add_child(UI.label("%s × %d" % [Catalog.ITEMS[item],info["stock"][item]]))
			row.add_child(UI.button("Взять 1",_personal_command.bind(actor,"take",item,1,""),int(Catalog.WEIGHTS[item]) > int(info["free"])))
	if info.has("cargo"):
		v.add_child(UI.label("ОБЩИЙ ГРУЗ ВЫЛАЗКИ",20,UI.AMBER))
		v.add_child(UI.label("%.2f / %.2f кг" % [float(info["cargo_weight"])/1000.0,float(info["cargo_capacity"])/1000.0]))
		for item in info["cargo"]: v.add_child(UI.label("%s × %d" % [Catalog.ITEMS[item],info["cargo"][item]]))
		if info.has("owned_cargo"):
			v.add_child(UI.label("НЕСЁТ ЭТОТ ПЕРСОНАЖ",18,UI.AMBER))
			for item in info["owned_cargo"]: v.add_child(UI.label("%s × %d" % [Catalog.ITEMS[item],info["owned_cargo"][item]]))
	v.add_child(UI.button("НАЗАД К ДОСЬЕ",func(): personal_inventory_requested.emit(actor+":back")))

func _personal_command(actor: String,verb: String,item: String,quantity: int,target: String) -> void:
	personal_inventory_command.emit(actor,verb,item,quantity,target)

func show_inventory(stock: Dictionary,title: String = "ЗАПАСЫ УБЕЖИЩА") -> void:
	# Open from a physical storage interaction; no permanent HUD inventory shortcut.
	var v := _open_window("inventory",title)
	var grid := GridContainer.new()
	grid.columns = 4
	v.add_child(grid)
	for id in Catalog.ITEMS:
		var cell := UI.panel(grid)
		cell.custom_minimum_size.x = 180
		cell.add_child(UI.label(str(Catalog.ITEMS[id]),15,UI.MUTED))
		cell.add_child(UI.label(str(stock.get(id,0)),25))
	v.add_child(UI.wrap_label("Общие запасы убежища. Личные вещи доступны через досье персонажа.",UI.MUTED))

func show_map(locations: Array,actors: Array,active: Dictionary = {}) -> void:
	var v := _open_window("map","КАРТА  /  ВЫЛАЗКА")
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation",16)
	v.add_child(row)
	_city_map = CityMap.new()
	_city_map.custom_minimum_size = Vector2(480,520)
	_city_map.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(_city_map)
	var side := VBoxContainer.new()
	side.custom_minimum_size.x = 340
	row.add_child(side)
	side.add_child(UI.label("ЛОКАЦИЯ",20,UI.AMBER))
	var picker := OptionButton.new()
	picker.add_item("Выберите здание")
	var ids: Array[String] = [""]
	for loc in CityData.locations():
		ids.append(str(loc["id"]))
		picker.add_item(str(loc["name"]))
	side.add_child(picker)
	var title := UI.wrap_label("Выберите здание на карте",UI.AMBER,24)
	side.add_child(title)
	var detail := UI.wrap_label("ЛКМ по контуру здания или жилого района.",UI.MUTED,18)
	side.add_child(detail)
	var members: Array[String] = []
	var known: Dictionary = {}
	for loc in locations:
		if bool(loc.get("discovered",false)):
			known[str(loc.get("id",""))] = loc
	var state := {"runtime_id":""}
	if not active.is_empty():
		var phase := str(active.get("phase",""))
		side.add_child(UI.wrap_label("Текущая вылазка: "+str(active.get("title",""))+" · "+str({"outbound":"В пути","returning":"Возвращение","on_site":"На месте","awaiting_entry":"Прибытие","missing":"Нет связи","awaiting_return":"У убежища","preparing":"Сбор группы"}.get(phase,phase)),UI.AMBER))
		if phase in ["outbound","returning"]: side.add_child(UI.label("Осталось %d мин" % int(active.get("remaining",0))))
	side.add_child(UI.label("ГРУППА",20,UI.AMBER))
	var feedback := UI.wrap_label("Выберите хотя бы одного участника.",UI.MUTED,18)
	var depart := UI.button("Отправить группу",func(): _request_expedition(str(state["runtime_id"]),members),true)
	var refresh := func():
		var runtime_id: String = str(state["runtime_id"])
		var runtime: Dictionary = known.get(runtime_id,{})
		depart.disabled = members.is_empty() or members.size() > 4 or runtime.is_empty() or not bool(runtime.get("reachable",false)) or bool(runtime.get("busy",false))
		feedback.text = "Участников: %d / 4" % members.size() if not members.is_empty() else "Выберите хотя бы одного участника."
	for a in actors:
		var id: String = str(a.get("id",""))
		if id.is_empty(): continue
		var b := CheckBox.new()
		b.text = str(a.get("name",id))
		b.disabled = not bool(a.get("available",false))
		b.toggled.connect(func(on):
			if on and id not in members: members.append(id)
			elif not on: members.erase(id)
			refresh.call())
		side.add_child(b)
	side.add_child(feedback)
	side.add_child(depart)
	var choose := func(id: String):
		_city_map.set_selected(id)
		picker.select(maxi(0,ids.find(id)))
		var loc := CityData.find(id)
		state["runtime_id"] = ""
		if loc.is_empty():
			title.text = "Выберите здание на карте"
			detail.text = "ЛКМ по контуру здания или жилого района."
		else:
			title.text = str(loc["name"])
			var runtime_id := CityData.runtime_id(id,known)
			var runtime: Dictionary = known.get(runtime_id,{})
			state["runtime_id"] = runtime_id if not runtime.is_empty() else ""
			var lines: Array[String] = [str(CityData.CATEGORY_LABELS.get(loc["type"],loc["type"]))]
			if loc["type"] == "shelter":
				lines.append("Дом группы. Здесь начинается вылазка.")
			else:
				lines.append("Опасность по карте: "+str(CityData.DANGER_LABELS.get(loc["danger"],"Неизвестно")))
				if runtime.is_empty(): lines.append("Сцена локации ещё не подключена.")
				elif not bool(runtime.get("reachable",false)): lines.append("Маршрут недоступен.")
				else:
					lines.append("Путь (оценка): %d мин. в одну сторону" % int(runtime.get("estimate_minutes",runtime.get("travel_minutes",0))))
					lines.append("Обыскано: %d / %d контейнеров" % [runtime.get("searched",0),runtime.get("containers",0)])
					var known_stock: Dictionary = runtime.get("known_stock",{})
					if not known_stock.is_empty():
						var loot: Array[String] = []
						for item in known_stock: loot.append("%s × %d" % [Catalog.ITEMS.get(item,item),known_stock[item]])
						lines.append("Разведанные остатки: "+", ".join(loot))
					elif int(runtime.get("searched",0)) > 0: lines.append("В обысканных контейнерах пусто.")
					if runtime.get("busy",false): lines.append("Дождитесь возвращения текущей группы.")
			if not str(loc.get("description","")).is_empty(): lines.append(str(loc["description"]))
			detail.text = "\n".join(lines)
		refresh.call()
	_city_map.location_selected.connect(choose)
	picker.item_selected.connect(func(index): choose.call(ids[index]))
	v.add_child(UI.wrap_label("Зелёный — низкая опасность   /   янтарный — средняя   /   красный — высокая   /   серый — неизвестно   /   голубой — убежище",UI.MUTED,16))
	# Keep other known runtime locations accessible if not yet assigned to a map region.
	var mapped: Dictionary = {}
	for loc in CityData.locations():
		mapped[CityData.runtime_id(str(loc["id"]),known)] = true
	for runtime_id in known:
		if mapped.has(runtime_id): continue
		var runtime: Dictionary = known[runtime_id]
		v.add_child(UI.button("%s  /  путь %d мин" % [runtime.get("title",runtime_id),runtime.get("travel_minutes",0)],_request_expedition.bind(runtime_id,members),not bool(runtime.get("reachable",false))))
	refresh.call()

func _request_expedition(id: String,members: Array[String]) -> void:
	if not members.is_empty(): expedition_requested.emit(id,members.duplicate())

func show_journal(events: Array) -> void:
	var v := _open_window("journal","ЖУРНАЛ СОБЫТИЙ")
	if events.is_empty(): v.add_child(UI.label("Нет известных событий",18,UI.MUTED))
	for event in events:
		var p := UI.panel(v)
		p.add_child(UI.label(str(event.get("time","")),14,UI.AMBER))
		p.add_child(UI.wrap_label(str(event.get("text",""))))

func show_pause(can_save: bool = false,can_load: bool = false,message: String = "") -> void:
	var v := _open_window("pause","ПАУЗА")
	if not message.is_empty(): v.add_child(UI.wrap_label(message,UI.RED))
	var resume := UI.button("ПРОДОЛЖИТЬ",func(): close_window(); resume_requested.emit())
	UI.accent(resume)
	v.add_child(resume)
	v.add_child(UI.button("СОХРАНИТЬ",func(): save_requested.emit(),not can_save))
	v.add_child(UI.button("ЗАГРУЗИТЬ",func(): load_requested.emit(),not can_load))
	v.add_child(UI.button("НАСТРОЙКИ",func(): settings_requested.emit()))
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

func show_dialogue(actor: String,actor_name: String,graph: Dictionary,page_id: String = "root",history: Array = []) -> void:
	var pages: Dictionary = graph.get("pages",{})
	if not pages.has(page_id): return
	var v := _open_window("dialogue",str(graph["title"]))
	var speaker := HBoxContainer.new()
	v.add_child(speaker)
	var portrait: String = str(graph.get("portrait",""))
	if not portrait.is_empty(): Portraits.view(speaker,portrait,Vector2(112,112))
	var meta := VBoxContainer.new()
	meta.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	speaker.add_child(meta)
	meta.add_child(UI.label(str(graph.get("subtitle","")),18,UI.AMBER))
	if not actor_name.is_empty(): meta.add_child(UI.wrap_label("Разговаривает: "+actor_name,UI.MUTED))
	meta.add_child(UI.wrap_label("Время остановлено для чтения. Решение будет выполнено обычным игровым приказом.",UI.MUTED))
	var page: Dictionary = pages[page_id]
	if not history.is_empty():
		var prior := str(history.back())
		v.add_child(UI.wrap_label("Предыдущая реплика: "+prior,UI.MUTED,16))
	if not str(page["question"]).is_empty():
		v.add_child(UI.label(actor_name,18))
		v.add_child(UI.wrap_label(str(page["question"]),UI.TEXT,19))
	v.add_child(UI.label(str(graph["title"]),19,UI.AMBER))
	for line in page["lines"]:
		v.add_child(UI.wrap_label(str(line),UI.TEXT,20))
	v.add_child(HSeparator.new())
	for c in page["choices"]:
		var title := str(c["label"])
		if c.has("action"):
			title += "  ·  %d мин" % int(c["minutes"])
			var b := UI.button(title,_dialogue_action.bind(actor,str(c["action"])),not bool(c["enabled"]))
			b.alignment = HORIZONTAL_ALIGNMENT_LEFT
			v.add_child(b)
			if not str(c.get("detail","")).is_empty(): v.add_child(UI.wrap_label(str(c["detail"]),UI.MUTED))
			if not c["enabled"]: v.add_child(UI.wrap_label("Сейчас недоступно: не выполнены игровые условия.",UI.MUTED))
		elif c.has("next"):
			var next_history: Array = history.duplicate()
			next_history.append(str(page["lines"].back()) if not page["lines"].is_empty() else "")
			if next_history.size() > 8: next_history.pop_front()
			v.add_child(UI.button(title,show_dialogue.bind(actor,actor_name,graph,str(c["next"]),next_history)))
	v.add_child(UI.button("Продолжить" if page["choices"].is_empty() else "Закончить разговор без решения",close_window))

func _dialogue_action(actor: String,action: String) -> void:
	close_window()
	action_requested.emit(actor,action,false)

func show_context(actor: String,title: String,actions: Array,at: Vector2,dialogue: String = "") -> void:
	close_context()
	_context = PanelContainer.new()
	add_child(_context)
	_context.custom_minimum_size.x = 320
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(minf(440.0,size.x*0.9),minf(size.y*0.8,maxf(100.0,55.0+actions.size()*54.0+(145.0 if not dialogue.is_empty() else 0.0))))
	_context.add_child(scroll)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(v)
	v.add_child(UI.label(title,20))
	if not dialogue.is_empty(): v.add_child(UI.wrap_label(dialogue,UI.AMBER))
	for action in actions:
		var id: String = str(action.get("id",""))
		if id.is_empty(): continue
		var text: String = str(action.get("label",id))
		var duration: int = int(action.get("minutes",0))
		if duration > 0: text += "   %d мин" % duration
		var b := UI.button(text,_request_action.bind(actor,id),not bool(action.get("enabled",false)))
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.tooltip_text = str(action.get("reason",""))
		v.add_child(b)
	_context.position = at
	_clamp_context.call_deferred()

func _clamp_context() -> void:
	if not is_instance_valid(_context): return
	_context.position = Vector2(clampf(_context.position.x,0.0,maxf(0.0,size.x-_context.size.x)),clampf(_context.position.y,0.0,maxf(0.0,size.y-_context.size.y)))

func _request_action(actor: String,id: String) -> void:
	action_requested.emit(actor,id,Input.is_key_pressed(KEY_SHIFT))
	close_context()
