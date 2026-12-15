extends RefCounted
## Inventory presentation only. All transactions go through the existing controller.
const UI = preload("res://scripts/ui/survival_theme.gd")
const Art = preload("res://scripts/ui/item_art.gd")
const Catalog = preload("res://scripts/inventory/item_catalog.gd")

static func build(root: VBoxContainer,info: Dictionary,state: Dictionary,command: Callable,back: Callable,message: String) -> void:
	var weight := float(info.get("weight",0))
	var capacity := float(info.get("capacity",0))
	var header := UI.panel(root)
	header.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	header.add_child(UI.label("Нагрузка   %.2f / %.2f кг" % [weight/1000.0,capacity/1000.0],22,UI.AMBER if weight>=capacity and capacity>0 else UI.TEXT))
	var bar := ProgressBar.new()
	bar.max_value = maxf(1,capacity)
	bar.value = weight
	bar.show_percentage = false
	bar.custom_minimum_size.y = 7
	header.add_child(bar)
	if not message.is_empty(): root.add_child(UI.wrap_label(message,UI.AMBER,17))
	UI.section(root,"Экипировка")
	var gear: Dictionary = info.get("equipment",{})
	var equipment := HBoxContainer.new()
	root.add_child(equipment)
	for slot in ["back","body","hand"]:
		var id := str(gear.get(slot,""))
		var card := UI.panel(equipment)
		card.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		card.add_child(UI.label(str({"back":"Спина","body":"Одежда","hand":"Руки"}[slot]),16,UI.MUTED))
		card.add_child(Art.image(id,Vector2(64,54)))
		card.add_child(UI.wrap_label(str(Catalog.ITEMS.get(id,"Пусто")),UI.TEXT,17))
		var remove := UI.button("Снять",command.bind("unequip",slot,1,""),id.is_empty() or not bool(info.get("at_home",false)))
		remove.name = "Unequip_"+slot
		card.add_child(remove)
	var tabs := HBoxContainer.new()
	root.add_child(tabs)
	var content := VBoxContainer.new()
	root.add_child(content)
	var sources := ["items","stock"]
	if info.has("cargo"): sources.append("cargo")
	if str(state.get("source","items")) not in sources: state["source"] = "items"
	var group := ButtonGroup.new()
	for source in sources:
		var tab := UI.button(str({"items":"Личные вещи","stock":"Склад","cargo":"Груз вылазки"}[source]))
		tab.name = "InventoryTab_"+source
		tab.toggle_mode = true
		tab.button_group = group
		tab.button_pressed = source == state.get("source","items")
		tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tab.pressed.connect(_switch.bind(content,info,state,command,source))
		tabs.add_child(tab)
	_render(content,info,state,command)
	root.add_child(UI.button("К досье персонажа",back))

static func _clear(node: Node) -> void:
	for child in node.get_children():
		node.remove_child(child)
		child.queue_free()

static func _switch(content: VBoxContainer,info: Dictionary,state: Dictionary,command: Callable,source: String) -> void:
	state["source"] = source
	state["item"] = ""
	_render(content,info,state,command)

static func _render(content: VBoxContainer,info: Dictionary,state: Dictionary,command: Callable) -> void:
	_clear(content)
	var source := str(state.get("source","items"))
	if source == "stock" and not bool(info.get("storage_access",false)):
		content.add_child(UI.wrap_label("Склад недоступен. Подведите персонажа к стеллажу.",UI.AMBER,18))
		return
	if source == "cargo":
		content.add_child(UI.label("Общий груз  %.2f / %.2f кг" % [float(info.get("cargo_weight",0))/1000.0,float(info.get("cargo_capacity",0))/1000.0],20))
	var items: Dictionary = info.get(source,{})
	var available: Array[String] = []
	for id in items:
		if int(items[id])>0: available.append(str(id))
	available.sort()
	if available.is_empty():
		state["item"] = ""
		content.add_child(UI.wrap_label("Здесь пока нет предметов.",UI.MUTED,18))
		return
	if str(state.get("item","")) not in available: state["item"] = available[0]
	var split := HBoxContainer.new()
	content.add_child(split)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	grid.add_theme_constant_override("h_separation",6)
	grid.add_theme_constant_override("v_separation",6)
	split.add_child(grid)
	var detail := UI.panel(split)
	detail.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	detail.custom_minimum_size.x = 258
	var group := ButtonGroup.new()
	for id in available:
		var tile := Art.tile(id,int(items[id]))
		tile.name = "Item_"+id
		tile.toggle_mode = true
		tile.button_group = group
		tile.button_pressed = id == state["item"]
		tile.pressed.connect(_choose.bind(detail,info,state,command,id))
		grid.add_child(tile)
	_details(detail,info,state,command)

static func _choose(detail: VBoxContainer,info: Dictionary,state: Dictionary,command: Callable,id: String) -> void:
	state["item"] = id
	_details(detail,info,state,command)

static func _action(parent: VBoxContainer,title: String,verb: String,item: String,target: String,command: Callable,disabled: bool = false) -> void:
	var button := UI.button(title,command.bind(verb,item,1,target),disabled)
	button.name = "Action_"+verb+"_"+item+("_"+target.validate_node_name() if not target.is_empty() else "")
	parent.add_child(button)

static func _details(detail: VBoxContainer,info: Dictionary,state: Dictionary,command: Callable) -> void:
	_clear(detail)
	var source := str(state["source"])
	var id := str(state["item"])
	var items: Dictionary = info.get(source,{})
	detail.add_child(Art.image(id,Vector2(100,78)))
	detail.add_child(UI.wrap_label(str(Catalog.ITEMS.get(id,id)),UI.TEXT,22))
	detail.add_child(UI.wrap_label("%d шт. · %.2f кг/шт." % [int(items.get(id,0)),float(Catalog.WEIGHTS.get(id,0))/1000.0],UI.MUTED,16))
	if source == "stock":
		_action(detail,"Взять 1","take",id,"",command,int(Catalog.WEIGHTS.get(id,0))>int(info.get("free",0)))
		return
	if source == "cargo":
		detail.add_child(UI.wrap_label("Несёт персонаж: "+str(info.get("owned_cargo",{}).get(id,0)),UI.MUTED,17))
		return
	if id == "meal":
		_action(detail,"Поесть · 5 мин","use",id,"",command,not bool(info.get("usable",false)) or float(info.get("satiety",100.0))>=100.0)
	if id in ["water","dirty_water"]:
		_action(detail,"Пить · 3 мин" if id=="water" else "Пить грязную (риск болезни)","use",id,"",command,not bool(info.get("usable",false)) or float(info.get("hydration",100.0))>=100.0)
	if id == "medicine":
		for condition in info.get("conditions",{}):
			if not info["conditions"][condition].get("treated",false):
				_action(detail,"Лечить · 15 мин: "+str(info["conditions"][condition]["kind"]),"use",id,str(condition),command,not bool(info.get("usable",false)) or int(items.get("bandage",0))<1)
	if Catalog.EQUIPMENT.has(id): _action(detail,"Надеть","equip",id,"",command,not bool(info.get("at_home",false)))
	_action(detail,"На склад","store",id,"",command,not bool(info.get("storage_access",false)))
	for peer in info.get("peers",[]):
		_action(detail,"Передать: "+str(peer["name"]),"transfer",id,str(peer["id"]),command)
