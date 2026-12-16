extends RefCounted
const UI = preload("res://scripts/ui/survival_theme.gd")
const Art = preload("res://scripts/ui/item_art.gd")
const Catalog = preload("res://scripts/inventory/item_catalog.gd")
const Work=preload("res://scripts/construction/construction_state.gd")
const Preview=preload("res://scripts/ui/build_preview.gd")
const DESCRIPTIONS := {"bed":"Отдых и восстановление","heater":"Отопление помещения","workbench":"Изготовление предметов","generator":"Источник электричества","lamp":"Освещение помещения"}

static func _illustration(id: String) -> TextureRect:
	var result := TextureRect.new()
	var path := "res://assets/ui/icons/buildings/"+id+".svg"
	result.texture = load(path) as Texture2D if ResourceLoader.exists(path) else Art.texture("")
	result.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	result.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	result.custom_minimum_size = Vector2(90,72)
	result.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return result

static func build(root: VBoxContainer,sites: Array,entries: Dictionary,stock: Dictionary,actor: String,state: Dictionary,command: Callable,refresh: Callable,message: String,blocker: String = "") -> void:
	var summary:=UI.panel(root)
	summary.size_flags_vertical=Control.SIZE_SHRINK_BEGIN
	summary.add_child(UI.wrap_label("Исполнитель: "+(actor if not actor.is_empty() else "не выбран"),UI.TEXT,20))
	var finished:=0
	var underway:=0
	for entry in sites:
		if entry["site"].get("complete",false):finished+=1
		elif not entry["site"].is_empty():underway+=1
	summary.add_child(UI.label("Свободно %d · В работе %d · Готово %d" % [sites.size()-finished-underway,underway,finished],17,UI.MUTED))
	if not message.is_empty(): root.add_child(UI.wrap_label(message,UI.AMBER,17))
	if not blocker.is_empty(): root.add_child(UI.wrap_label(blocker,UI.AMBER,18))
	UI.section(root,"Место строительства")
	if sites.is_empty():
		root.add_child(UI.wrap_label("В этом убежище нет доступных строительных мест.",UI.MUTED))
		return
	var slots := HFlowContainer.new()
	root.add_child(slots)
	var content := VBoxContainer.new()
	root.add_child(content)
	var valid: Array[String] = []
	for entry in sites: valid.append(str(entry["slot"]))
	if str(state.get("slot","")) not in valid: state["slot"] = valid[0]
	var group := ButtonGroup.new()
	for entry in sites:
		var slot := str(entry["slot"])
		var site: Dictionary = entry["site"]
		var status := "Свободно" if site.is_empty() else ("Готово" if site.get("complete",false) else "В работе")
		var button := UI.button(str(entry.get("label",slot.trim_prefix("build_").to_upper()))+" · "+status)
		button.name = "BuildSlot_"+slot
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.toggle_mode = true
		button.button_group = group
		button.button_pressed = slot == state["slot"]
		button.tooltip_text = str(entry["title"])+("\nМаршрут недоступен" if not entry.get("reachable",true) else "")
		if not site.is_empty():button.tooltip_text+="\nПрогресс: %d / %d" % [site["progress"],entry["total"]]
		button.pressed.connect(_select.bind(content,entry,entries,stock,actor,state,command,blocker))
		slots.add_child(button)
		if slot == state["slot"]: _select(content,entry,entries,stock,actor,state,command,blocker)
	root.add_child(UI.button("Обновить состояние",refresh))

static func _select(content: VBoxContainer,entry: Dictionary,entries: Dictionary,stock: Dictionary,actor: String,state: Dictionary,command: Callable,blocker: String = "") -> void:
	for child in content.get_children():
		content.remove_child(child)
		child.queue_free()
	var slot := str(entry["slot"])
	state["slot"] = slot
	UI.section(content,str(entry.get("label","Место строительства")))
	var site: Dictionary = entry["site"]
	var reachable: bool = bool(entry.get("reachable",true))
	if not reachable and not actor.is_empty():
		content.add_child(UI.wrap_label("Выбранный персонаж не может добраться до этого места.",UI.RED,17))
	if not site.is_empty():
		var card := UI.panel(content)
		var top:=HBoxContainer.new();card.add_child(top)
		_preview_model(top,str(site.get("blueprint","")))
		var details:=VBoxContainer.new();details.size_flags_horizontal=Control.SIZE_EXPAND_FILL;top.add_child(details)
		details.add_child(UI.wrap_label(str(entry["title"]),UI.TEXT,24))
		details.add_child(UI.wrap_label(str(DESCRIPTIONS.get(site.get("blueprint",""),"")),UI.MUTED,17))
		if not site["complete"]:
			var estimate:=Work.estimated_work_minutes(int(entry["total"])-int(site["progress"]),float(entry.get("skill",0)))
			details.add_child(UI.label("Осталось ≈ %d мин работы" % estimate,19,UI.COLD))
			if not str(entry.get("worker","")).is_empty():details.add_child(UI.wrap_label("Исполнитель: "+str(entry["worker"]),UI.GREEN,17))
			else:details.add_child(UI.label("Ожидает строителя",17,UI.MUTED))
		var bar := ProgressBar.new()
		bar.name="BuildProgress"
		var tint:=UI.GREEN if site["complete"] else UI.COLD
		bar.add_theme_stylebox_override("fill",UI.style(tint,Color.TRANSPARENT,0))
		bar.max_value = maxf(1,float(entry["total"]))
		bar.value = float(site["progress"])
		bar.custom_minimum_size.y = 8
		bar.show_percentage=false
		card.add_child(bar)
		card.add_child(UI.label("Готово · объект доступен для использования" if site["complete"] else "%d%% · %d / %d ед. работы" % [roundi(100.0*float(site["progress"])/maxf(1.0,float(entry["total"]))),site["progress"],entry["total"]],18,UI.GREEN if site["complete"] else UI.TEXT))
		if not site["complete"]:
			var materials:Array[String]=[]
			for item in site.get("reserved",{}):materials.append("%s × %d" % [Catalog.ITEMS.get(item,item),site["reserved"][item]])
			card.add_child(UI.wrap_label("Зарезервировано: "+", ".join(materials),UI.MUTED,17))
			var assigned:bool=bool(entry.get("assigned",false))
			var work:=UI.button("Работа уже назначена" if assigned else "Продолжить работу",command.bind("work",slot,""),assigned or actor.is_empty() or not reachable or not blocker.is_empty())
			work.name="BuildWork";card.add_child(work)
			var cancel := UI.button("Отменить и вернуть материалы",command.bind("cancel",slot,""),actor.is_empty())
			UI.danger(cancel)
			card.add_child(cancel)
		return
	var allowed:Array=[]
	for id in entries:
		if not entry.has("allowed") or id in entry["allowed"]:allowed.append(id)
	if allowed.is_empty():
		content.add_child(UI.wrap_label("Для этого места нет подходящих чертежей.",UI.MUTED,17));return
	if state.get("blueprint","") not in allowed:state["blueprint"]=allowed[0]
	var preview:=UI.panel(content);preview.size_flags_vertical=Control.SIZE_SHRINK_BEGIN
	_render_preview(preview,str(state["blueprint"]),entries,float(entry.get("skill",0)))
	UI.section(content,"Доступные чертежи")
	content.add_child(UI.wrap_label("Материалы резервируются при размещении. Красным отмечена нехватка.",UI.MUTED,16))
	var grid := GridContainer.new()
	grid.columns = 2
	content.add_child(grid)
	for id in entries:
		if entry.has("allowed") and id not in entry["allowed"]: continue
		var def: Dictionary = entries[id]
		var card := UI.panel(grid)
		var heading := HBoxContainer.new()
		card.add_child(heading)
		heading.add_child(_illustration(str(id)))
		var caption := VBoxContainer.new()
		caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		heading.add_child(caption)
		caption.add_child(UI.wrap_label(str(def["title"]),UI.TEXT,21))
		caption.add_child(UI.wrap_label(str(DESCRIPTIONS.get(id,"")),UI.MUTED,15))
		caption.add_child(UI.label("≈ %d мин работы" % Work.estimated_work_minutes(int(def["work"]),float(entry.get("skill",0))),16,UI.MUTED))
		var enough := true
		for item in def["cost"]:
			var available := int(stock.get(item,0))
			var needed := int(def["cost"][item])
			var ok := available>=needed
			enough = enough and ok
			var cost := HBoxContainer.new()
			card.add_child(cost)
			cost.add_child(Art.image(str(item),Vector2(24,22)))
			var name := UI.wrap_label(str(Catalog.ITEMS.get(item,item)),UI.TEXT,16)
			name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			cost.add_child(name)
			var amount:=UI.label("%d / %d" % [available,needed],17,UI.GREEN if ok else UI.RED)
			amount.add_theme_font_override("font",UI.numeric_font())
			cost.add_child(amount)
			if not ok:card.add_child(UI.wrap_label("Не хватает: %s × %d" % [Catalog.ITEMS.get(item,item),needed-available],UI.RED,15))
		var preview_button:=UI.button("Предпросмотр",_choose_preview.bind(preview,state,str(id),entries,float(entry.get("skill",0))))
		preview_button.name="Preview_"+str(id);card.add_child(preview_button)
		var reason:=blocker if not blocker.is_empty() else ("Выберите строителя" if actor.is_empty() else ("Нет пути к месту" if not reachable else ("Не хватает материалов" if not enough else "")))
		var action := UI.button("Разместить" if reason.is_empty() else "Недоступно",command.bind("place",slot,str(id)),not reason.is_empty())
		if not reason.is_empty():card.add_child(UI.wrap_label(reason,UI.AMBER,15))
		action.tooltip_text = blocker if not blocker.is_empty() else ("Выберите строителя" if actor.is_empty() else ("Нет пути к месту" if not reachable else ("Не хватает материалов" if not enough else "Зарезервировать материалы и создать строительный проект")))
		action.name = "Build_"+str(id)
		if not action.disabled: UI.accent(action)
		card.add_child(action)

static func _preview_model(parent:Control,id:String)->void:
	# Headless tests exercise UI without requiring a GPU.
	if DisplayServer.get_name()=="headless":
		parent.add_child(_illustration(id))
		return
	var model:=Preview.new();parent.add_child(model);model.configure(id)

static func _choose_preview(parent:VBoxContainer,state:Dictionary,id:String,entries:Dictionary,skill:float)->void:
	state["blueprint"]=id
	_render_preview(parent,id,entries,skill)

static func _render_preview(parent:VBoxContainer,id:String,entries:Dictionary,skill:float)->void:
	for child in parent.get_children():parent.remove_child(child);child.queue_free()
	var row:=HBoxContainer.new();parent.add_child(row)
	_preview_model(row,id)
	var text:=VBoxContainer.new();text.size_flags_horizontal=Control.SIZE_EXPAND_FILL;row.add_child(text)
	var def:Dictionary=entries[id]
	text.add_child(UI.label(str(def["title"]),24))
	text.add_child(UI.wrap_label(str(DESCRIPTIONS.get(id,"")),UI.TEXT,19))
	text.add_child(UI.label("≈ %d мин работы · навык %d/20" % [Work.estimated_work_minutes(int(def["work"]),skill),roundi(skill)],17,UI.COLD))
	text.add_child(UI.wrap_label("Модель объекта · без учёта пути, отдыха и перерывов. Размещение только в размеченном месте.",UI.MUTED,16))
