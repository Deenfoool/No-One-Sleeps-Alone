extends VBoxContainer
## Map presentation: selection, team manifest and live public expedition data.
const UI = preload("res://scripts/ui/survival_theme.gd")
const Map = preload("res://scripts/ui/city_map.gd")
const Data = preload("res://scripts/ui/city_map_data.gd")
const City = preload("res://scripts/world/city_locations.gd")
const Catalog = preload("res://scripts/inventory/item_catalog.gd")
const Art = preload("res://scripts/ui/item_art.gd")
const Portraits = preload("res://scripts/ui/portrait_library.gd")
const PHASES := {"preparing":"Сбор у выхода","outbound":"В пути","awaiting_entry":"Прибытие","on_site":"На локации","returning":"Возвращение","awaiting_return":"У убежища","missing":"Нет связи"}
var map: Map
var known: Dictionary = {}
var actors: Array = []
var active: Dictionary = {}
var members: Array[String] = []
var selected_id := ""
var request: Callable
var picker: OptionButton
var picker_ids: Array[String] = []
var details: VBoxContainer
var team: VBoxContainer
var trip: VBoxContainer
var feedback: Label
var depart: Button
var _actor_rows: Dictionary = {}
var departure_blocker: String = ""

func build(locations: Array,people: Array,current: Dictionary,callback: Callable,initial: Array[String],width: float,blocker: String = "") -> void:
	departure_blocker = blocker
	request = callback
	members.assign(initial)
	var split := BoxContainer.new()
	split.vertical = width<1000
	split.add_theme_constant_override("separation",16)
	add_child(split)
	var map_column := VBoxContainer.new()
	map_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	split.add_child(map_column)
	UI.section(map_column,"Город")
	map = Map.new()
	map.custom_minimum_size = Vector2(300,clampf(width*0.32,300,480))
	map.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	map_column.add_child(map)
	map.location_selected.connect(_choose)
	var legend := HFlowContainer.new()
	legend.add_theme_constant_override("h_separation",12)
	map_column.add_child(legend)
	for pair in [["Убежище",UI.COLD],["Низкая",UI.GREEN],["Средняя",UI.AMBER],["Высокая",UI.RED],["Неизвестно",UI.MUTED]]:
		var entry := HBoxContainer.new()
		legend.add_child(entry)
		var dot := ColorRect.new()
		dot.color = pair[1]
		dot.custom_minimum_size = Vector2(8,8)
		dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		entry.add_child(dot)
		entry.add_child(UI.label(pair[0],14,UI.MUTED))
	map_column.add_child(UI.wrap_label("Опасность по карте ориентировочная. Пунктир показывает направление, а не точный путь по улицам.",UI.MUTED,15))
	var side := VBoxContainer.new()
	side.custom_minimum_size.x = 320
	side.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	map_column.size_flags_stretch_ratio=2.0
	split.add_child(side)
	UI.section(side,"Место назначения")
	picker = OptionButton.new()
	picker.name = "MapLocationPicker"
	side.add_child(picker)
	picker.item_selected.connect(func(index: int): _choose(picker_ids[index]))
	details = VBoxContainer.new()
	side.add_child(details)
	UI.section(side,"Состав вылазки")
	team = VBoxContainer.new()
	team.add_theme_constant_override("separation",5)
	side.add_child(team)
	feedback = UI.wrap_label("",UI.MUTED,16)
	side.add_child(feedback)
	depart = UI.button("Отправить группу",_depart,true)
	depart.name = "MapDepart"
	UI.accent(depart)
	side.add_child(depart)
	trip = UI.panel(map_column)
	trip.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	resized.connect(func():
		if size.x>0: split.vertical=size.x<1000)
	update_data(locations,people,current)
	if not active.is_empty():
		var marker := _map_id(str(active.get("location","")))
		if not marker.is_empty(): _choose(marker)

func _clear(node: Node) -> void:
	for child in node.get_children():
		node.remove_child(child)
		child.queue_free()

func _map_id(runtime_id: String) -> String:
	if runtime_id.is_empty(): return ""
	for loc in Data.locations():
		var id := str(loc["id"])
		if Data.runtime_id(id,known)==runtime_id: return id
	return ""

func update_data(locations: Array,people: Array,current: Dictionary) -> void:
	var next_known := {}
	for loc in locations:
		if loc.get("discovered",false): next_known[str(loc["id"])] = loc
	var locations_changed := known!=next_known or picker_ids.is_empty()
	known = next_known
	var actors_changed := actors!=people or (_actor_rows.is_empty() and not people.is_empty())
	actors = people.duplicate(true)
	var allowed: Array[String] = []
	for person in actors:
		if person.get("available",false): allowed.append(str(person["id"]))
	for id in members.duplicate():
		if id not in allowed: members.erase(id)
	if locations_changed:
		_rebuild_picker()
		_render_details()
	if actors_changed: _render_team()
	if active!=current or trip.get_child_count()==0:
		active = current.duplicate(true)
		_render_trip()
	map.set_expedition(_map_id(str(active.get("location",""))),str(active.get("phase","")),float(active.get("progress",-1.0)))
	_refresh()

func _rebuild_picker() -> void:
	picker.clear()
	picker_ids = [""]
	picker.add_item("Выберите локацию")
	var mapped := {}
	for loc in Data.locations():
		var id := str(loc["id"])
		picker_ids.append(id)
		picker.add_item(str(loc["name"]))
		mapped[Data.runtime_id(id,known)] = true
	for id in known:
		if mapped.has(id): continue
		picker_ids.append(str(id))
		picker.add_item(str(known[id].get("title",id)))
	picker.select(maxi(0,picker_ids.find(selected_id)))

func _choose(id: String) -> void:
	selected_id = id
	map.set_selected(id if not Data.find(id).is_empty() else "")
	picker.select(maxi(0,picker_ids.find(id)))
	_render_details()
	_refresh()

func _runtime() -> Dictionary:
	return known.get(Data.runtime_id(selected_id,known),{})

func _render_details() -> void:
	_clear(details)
	if selected_id.is_empty():
		details.add_child(UI.wrap_label("Выберите здание на карте или в списке.",UI.MUTED,19))
		return
	var loc := Data.find(selected_id)
	var runtime := _runtime()
	details.add_child(UI.wrap_label(str(loc.get("name",runtime.get("title",selected_id))),UI.TEXT,25))
	if loc.get("type","")=="shelter":
		details.add_child(UI.wrap_label("Ваше убежище. Отсюда группа отправляется за припасами.",UI.COLD,17))
		return
	var danger := str(loc.get("danger","unknown"))
	var tint: Color = {"low":UI.GREEN,"medium":UI.AMBER,"high":UI.RED}.get(danger,UI.MUTED)
	details.add_child(UI.wrap_label(str(Data.CATEGORY_LABELS.get(loc.get("type",runtime.get("category","")),"Локация"))+" · Риск: "+str(Data.DANGER_LABELS.get(danger,"Неизвестно")),tint,17))
	if not str(loc.get("description","")).is_empty(): details.add_child(UI.wrap_label(str(loc["description"]),UI.MUTED))
	if runtime.is_empty():
		details.add_child(UI.wrap_label("Маршрут пока не подключён.",UI.MUTED,17))
		return
	if not runtime.get("reachable",false): details.add_child(UI.wrap_label("Маршрут недоступен.",UI.RED,17))
	else:
		var minutes := int(runtime.get("estimate_minutes",runtime.get("travel_minutes",0)))
		details.add_child(UI.label("В одну сторону: ~%d мин" % minutes,20))
		details.add_child(UI.label("Дорога туда и обратно: ~%d мин" % (minutes*2),16,UI.MUTED))
	var searched := int(runtime.get("searched",0))
	var total := int(runtime.get("containers",0))
	details.add_child(UI.label("Разведка: %d / %d контейнеров" % [searched,total],17,UI.MUTED))
	var bar := ProgressBar.new()
	bar.max_value = maxi(1,total)
	bar.value = searched
	bar.show_percentage = false
	bar.custom_minimum_size.y = 6
	details.add_child(bar)
	var stock: Dictionary = runtime.get("known_stock",{})
	if stock.is_empty():
		details.add_child(UI.wrap_label("Разведанных припасов нет." if searched>0 else "Содержимое ещё неизвестно.",UI.MUTED,16))
	else:
		UI.section(details,"Разведанные остатки")
		var grid := HFlowContainer.new()
		grid.add_theme_constant_override("h_separation",10)
		details.add_child(grid)
		for item in stock:
			var row := HBoxContainer.new()
			grid.add_child(row)
			row.add_child(Art.image(str(item),Vector2(24,24)))
			row.add_child(UI.label("%s × %d" % [Catalog.ITEMS.get(item,item),stock[item]],15))

func _render_team() -> void:
	_clear(team)
	_actor_rows.clear()
	for person in actors:
		var id := str(person.get("id",""))
		if id.is_empty(): continue
		var card := UI.panel(team)
		card.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		var row := HBoxContainer.new()
		card.add_child(row)
		var portrait := Portraits.view(row,str(person.get("portrait_id","")),Vector2(42,42))
		if person.get("portrait") is Texture2D: portrait.texture = person["portrait"]
		var caption := VBoxContainer.new()
		caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(caption)
		caption.add_child(UI.wrap_label(str(person.get("name",id)),UI.TEXT,18))
		caption.add_child(UI.wrap_label("Здоровье %d%% · %.1f кг свободно" % [roundi(float(person.get("health",0))),float(person.get("free",0))/1000.0],UI.MUTED,14))
		var check := CheckBox.new()
		check.name = "MapMember_"+id.validate_node_name()
		check.disabled = not bool(person.get("available",false))
		check.button_pressed = id in members
		check.tooltip_text = str(person.get("reason","")) if check.disabled else "Включить в вылазку"
		check.toggled.connect(_toggle.bind(id))
		row.add_child(check)
		_actor_rows[id] = check
		if check.disabled: caption.add_child(UI.wrap_label(str(person.get("reason","Недоступен")),UI.RED,14))

func _toggle(on: bool,id: String) -> void:
	if on and id not in members:
		if members.size()>=4:
			_actor_rows[id].set_pressed_no_signal(false)
		else: members.append(id)
	elif not on: members.erase(id)
	_refresh()

func _refresh() -> void:
	var free := 0
	for person in actors:
		if str(person.get("id","")) in members: free += int(person.get("free",0))
	var runtime := _runtime()
	var reason:=departure_blocker
	if reason.is_empty():
		if not active.is_empty():reason="Группа уже в вылазке"
		elif runtime.is_empty():reason="Выберите доступное место назначения"
		elif bool(runtime.get("busy",false)):reason="Локация занята"
		elif not bool(runtime.get("reachable",false)):reason="Маршрут недоступен"
		elif members.is_empty():reason="Выберите хотя бы одного участника"
		elif members.size()>4:reason="Не более четырёх участников"
	depart.disabled=not reason.is_empty()
	feedback.text="%d / 4 участников · %.1f кг свободно\n%s" % [members.size(),float(free)/1000.0,"Группа готова к отправлению" if reason.is_empty() else reason]
	feedback.add_theme_color_override("font_color",UI.GREEN if reason.is_empty() else UI.AMBER)
	depart.tooltip_text=reason

func _depart() -> void:
	if depart.disabled: return
	request.call(Data.runtime_id(selected_id,known),members.duplicate())

func _render_trip() -> void:
	_clear(trip)
	UI.section(trip,"Текущая экспедиция")
	if active.is_empty():
		trip.add_child(UI.label("Нет активных вылазок",16,UI.MUTED))
		return
	var phase := str(active.get("phase",""))
	trip.add_child(UI.wrap_label(str(active.get("title",""))+" · "+str(PHASES.get(phase,phase)),UI.TEXT,20))
	var names: Array[String] = []
	for person in actors:
		if person.get("id","") in active.get("members",[]): names.append(str(person.get("name","")))
	if not names.is_empty(): trip.add_child(UI.wrap_label(", ".join(names),UI.MUTED,16))
	if phase in ["outbound","returning"]:
		trip.add_child(UI.label("Осталось %d мин" % int(active.get("remaining",0)),18,UI.AMBER))
		var bar := ProgressBar.new()
		bar.max_value = 1.0
		bar.value = clampf(float(active.get("progress",0)),0,1)
		bar.show_percentage = false
		bar.custom_minimum_size.y = 7
		bar.add_theme_stylebox_override("fill",UI.style(UI.COLD,Color.TRANSPARENT,0))
		trip.add_child(bar)
	if active.has("cargo_weight"):
		trip.add_child(UI.label("Груз: %.1f / %.1f кг" % [float(active["cargo_weight"])/1000.0,float(active.get("cargo_capacity",0))/1000.0],17,UI.MUTED))
