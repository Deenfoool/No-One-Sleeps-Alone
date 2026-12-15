extends RefCounted
const UI = preload("res://scripts/ui/survival_theme.gd")
const Art = preload("res://scripts/ui/item_art.gd")
const Catalog = preload("res://scripts/inventory/item_catalog.gd")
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
	root.add_child(UI.wrap_label("Исполнитель: "+(actor if not actor.is_empty() else "не выбран"),UI.TEXT,20))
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
		button.tooltip_text = str(entry["title"])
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
	var site: Dictionary = entry["site"]
	var reachable: bool = bool(entry.get("reachable",true))
	if not reachable and not actor.is_empty():
		content.add_child(UI.wrap_label("Выбранный персонаж не может добраться до этого места.",UI.RED,17))
	if not site.is_empty():
		var card := UI.panel(content)
		card.add_child(_illustration(str(site.get("blueprint",""))))
		card.add_child(UI.label(str(entry["title"]),24))
		var bar := ProgressBar.new()
		bar.max_value = maxf(1,float(entry["total"]))
		bar.value = float(site["progress"])
		bar.custom_minimum_size.y = 12
		card.add_child(bar)
		card.add_child(UI.label("Готово" if site["complete"] else "%d / %d ед. работы" % [site["progress"],entry["total"]],18,UI.GREEN if site["complete"] else UI.TEXT))
		if not site["complete"]:
			card.add_child(UI.button("Продолжить работу",command.bind("work",slot,""),actor.is_empty() or not reachable or not blocker.is_empty()))
			var cancel := UI.button("Отменить и вернуть материалы",command.bind("cancel",slot,""),actor.is_empty())
			UI.danger(cancel)
			card.add_child(cancel)
		return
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
		caption.add_child(UI.label("%d ед. работы" % int(def["work"]),16,UI.MUTED))
		var enough := true
		for item in def["cost"]:
			var available := int(stock.get(item,0))
			var needed := int(def["cost"][item])
			var ok := available>=needed
			enough = enough and ok
			var cost := HBoxContainer.new()
			card.add_child(cost)
			cost.add_child(Art.image(str(item),Vector2(24,22)))
			var name := UI.label(str(Catalog.ITEMS.get(item,item)),16)
			name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			cost.add_child(name)
			cost.add_child(UI.label("%d / %d" % [available,needed],17,UI.GREEN if ok else UI.RED))
		var action := UI.button("Разместить" if enough else "Не хватает материалов",command.bind("place",slot,str(id)),not enough or actor.is_empty() or not reachable or not blocker.is_empty())
		action.tooltip_text = blocker
		action.name = "Build_"+str(id)
		if enough: UI.accent(action)
		card.add_child(action)
