extends RefCounted
## Presentation only; drag and click use the exact same transaction interface.
const UI=preload("res://scripts/ui/survival_theme.gd")
const Art=preload("res://scripts/ui/item_art.gd")
const Icons=preload("res://scripts/ui/reference_hud_skin.gd")
const Catalog=preload("res://scripts/inventory/item_catalog.gd")
const Rules=preload("res://scripts/ui/inventory_rules.gd")
const SLOT_NAMES:={"back":"Рюкзак","body":"Одежда","hand":"Руки"}
const CATEGORIES:={"all":"Все","food":"Еда и вода","gear":"Экипировка","materials":"Материалы","medical":"Медицина"}
const FOOD:=["meal","raw_food","water","dirty_water"]
const MEDICAL:=["medicine","bandage"]

static func load_color(weight: float,capacity: float) -> Color:
	if capacity<=0:return UI.MUTED if weight<=0 else UI.RED
	if weight>=capacity:return UI.RED
	if weight>=capacity*0.8:return UI.AMBER
	return UI.GREEN

static func build(root: VBoxContainer,info: Dictionary,state: Dictionary,command: Callable,back: Callable,message: String) -> void:
	var weight:=float(info.get("weight",0))
	var capacity:=float(info.get("capacity",0))
	var header:=UI.panel(root)
	header.size_flags_vertical=Control.SIZE_SHRINK_BEGIN
	var headline:=HBoxContainer.new()
	header.add_child(headline)
	var tint:=load_color(weight,capacity)
	var load_text:=UI.label("Нагрузка  %.2f / %.2f кг" % [weight/1000.0,capacity/1000.0],23,tint)
	load_text.name="InventoryLoad"
	load_text.add_theme_font_override("font",UI.numeric_font())
	headline.add_child(load_text)
	var free:=UI.label("Свободно %.2f кг" % (float(info.get("free",0))/1000.0),18,tint)
	free.add_theme_font_override("font",UI.numeric_font())
	free.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	free.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	headline.add_child(free)
	var bar:=ProgressBar.new()
	bar.name="InventoryLoadBar"
	bar.max_value=maxf(1,capacity);bar.value=weight;bar.show_percentage=false;bar.custom_minimum_size.y=9
	bar.add_theme_stylebox_override("fill",UI.style(tint,Color.TRANSPARENT,0))
	bar.tooltip_text="Использовано %.0f%% вместимости" % (weight/capacity*100.0) if capacity>0 else "Нет доступной вместимости"
	header.add_child(bar)
	if int(info.get("reserved_weight",0))>0:header.add_child(UI.label("Личные вещи %.2f кг · добыча %.2f кг" % [float(info.get("personal_weight",0))/1000.0,float(info["reserved_weight"])/1000.0],16,UI.MUTED))
	if not message.is_empty():root.add_child(UI.wrap_label(message,UI.AMBER,17))
	UI.section(root,"Экипировка")
	var gear:Dictionary=info.get("equipment",{})
	var equipment:=HBoxContainer.new()
	root.add_child(equipment)
	for slot in SLOT_NAMES:
		var id:=str(gear.get(slot,""))
		var card:=UI.panel(equipment)
		card.size_flags_vertical=Control.SIZE_SHRINK_BEGIN
		var row:=HBoxContainer.new()
		card.add_child(row)
		row.add_child(Art.image(id,Vector2(52,52)))
		var description:=VBoxContainer.new()
		description.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		row.add_child(description)
		description.add_child(UI.label(SLOT_NAMES[slot],16,UI.MUTED))
		description.add_child(UI.wrap_label(str(Catalog.ITEMS.get(id,"Пусто")),UI.MUTED if id.is_empty() else UI.TEXT,18))
		if not id.is_empty():
			description.add_child(UI.label("%.2f кг" % (float(Catalog.WEIGHTS.get(id,0))/1000.0),15,UI.MUTED))
			if not Art.condition(id).is_empty():description.add_child(UI.label(Art.condition(id),15,Art.condition_color(id)))
		var allowed:bool=not id.is_empty() and bool(info.get("usable",false)) and bool(info.get("at_home",false)) and bool(info.get("can_unequip",{}).get(slot,true))
		var remove:=UI.button("Снять",command.bind("unequip",slot,1,""),not allowed)
		remove.name="Unequip_"+slot
		remove.tooltip_text="Снять в личные вещи" if allowed else ("Менять экипировку можно в убежище, если хватает места." if not id.is_empty() else "Слот свободен")
		card.add_child(remove)
		_wire_drop(remove,info,state,command,"equipment",slot)
		var source_drag:=Callable()
		if allowed:source_drag=_drag_data.bind(row,state,"equipment",slot,id)
		_wire_drop(row,info,state,command,"equipment",slot,source_drag)
		description.mouse_filter=Control.MOUSE_FILTER_IGNORE
		row.mouse_filter=Control.MOUSE_FILTER_STOP
		row.tooltip_text=("Свободный слот" if id.is_empty() else Art.item_tooltip(id,1))+"\nПеретащите подходящую вещь на слот."
	var tabs:=HBoxContainer.new()
	root.add_child(tabs)
	var content:=VBoxContainer.new()
	var sources:=["items","stock"]
	if info.has("cargo"):sources.append("cargo")
	if str(state.get("source","items")) not in sources:state["source"]="items"
	var group:=ButtonGroup.new()
	for source in sources:
		var tab:=UI.button(str({"items":"Личные вещи","stock":"Склад","cargo":"Груз вылазки"}[source]))
		tab.name="InventoryTab_"+source
		tab.icon=Icons.icon("pack" if source=="items" else "inventory")
		tab.expand_icon=true
		tab.add_theme_constant_override("icon_max_width",20)
		tab.toggle_mode=true;tab.button_group=group;tab.button_pressed=source==state.get("source","items")
		tab.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		tab.pressed.connect(_switch.bind(content,info,state,command,source))
		tabs.add_child(tab)
		if source!="cargo":_wire_drop(tab,info,state,command,source)
	var filters:=HBoxContainer.new()
	root.add_child(filters)
	var category:=OptionButton.new()
	category.custom_minimum_size=Vector2(166,40)
	for key in CATEGORIES:category.add_item(CATEGORIES[key]);category.set_item_metadata(category.item_count-1,key)
	category.select(maxi(0,CATEGORIES.keys().find(str(state.get("category","all")))))
	filters.add_child(category)
	var search:=LineEdit.new()
	search.name="InventorySearch"
	search.placeholder_text="Найти предмет…"
	search.text=str(state.get("search",""))
	search.custom_minimum_size.y=40
	search.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	filters.add_child(search)
	root.add_child(content)
	category.item_selected.connect(func(index:int):
		state["category"]=category.get_item_metadata(index);_render(content,info,state,command))
	search.text_changed.connect(func(value:String):
		state["search"]=value;_render(content,info,state,command))
	_render(content,info,state,command)
	var footer:=HBoxContainer.new()
	root.add_child(footer)
	var hint:=UI.wrap_label("Перетащите предмет на вкладку склада, личных вещей, слот экипировки или кнопку передачи. Количество задаётся справа.",UI.MUTED,15)
	hint.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	footer.add_child(hint)
	footer.add_child(UI.button("К досье",back))

static func _clear(node: Node) -> void:
	for child in node.get_children():node.remove_child(child);child.queue_free()

static func _switch(content: VBoxContainer,info: Dictionary,state: Dictionary,command: Callable,source: String) -> void:
	state["source"]=source;state["item"]="";state["quantity"]=1
	_render(content,info,state,command)

static func _matches(id: String,state: Dictionary) -> bool:
	var filter:=str(state.get("category","all"))
	if filter=="food" and id not in FOOD:return false
	if filter=="gear" and not Catalog.EQUIPMENT.has(id):return false
	if filter=="medical" and id not in MEDICAL:return false
	if filter=="materials" and (id in FOOD or id in MEDICAL or Catalog.EQUIPMENT.has(id)):return false
	var search:=str(state.get("search","")).strip_edges().to_lower()
	return search.is_empty() or search in str(Catalog.ITEMS.get(id,id)).to_lower()

static func _render(content: VBoxContainer,info: Dictionary,state: Dictionary,command: Callable) -> void:
	_clear(content)
	var source:=str(state.get("source","items"))
	if source=="stock" and not info.get("storage_access",false):
		content.add_child(UI.wrap_label("Склад недоступен. Подведите персонажа к месту хранения.",UI.AMBER,18))
		return
	if source=="cargo":content.add_child(UI.wrap_label("Груз группы: %.2f / %.2f кг · сбор и выгрузка через действия на локации." % [float(info.get("cargo_weight",0))/1000.0,float(info.get("cargo_capacity",0))/1000.0],18))
	var items:Dictionary=info.get(source,{})
	var available:Array[String]=[]
	for id in items:
		if int(items[id])>0 and _matches(str(id),state):available.append(str(id))
	available.sort_custom(func(a,b):return str(Catalog.ITEMS.get(a,a))<str(Catalog.ITEMS.get(b,b)))
	if available.is_empty():
		state["item"]=""
		content.add_child(UI.wrap_label("Нет подходящих предметов." if not items.is_empty() else "Здесь пока нет предметов.",UI.MUTED,18))
		return
	if str(state.get("item","")) not in available:state["item"]=available[0];state["quantity"]=1
	var split:=HBoxContainer.new()
	split.add_theme_constant_override("separation",12)
	content.add_child(split)
	var grid:=GridContainer.new()
	grid.columns=3;grid.size_flags_horizontal=Control.SIZE_EXPAND_FILL;grid.size_flags_vertical=Control.SIZE_SHRINK_BEGIN
	grid.add_theme_constant_override("h_separation",6);grid.add_theme_constant_override("v_separation",6)
	split.add_child(grid)
	var detail:=UI.panel(split)
	detail.size_flags_horizontal=Control.SIZE_SHRINK_BEGIN
	detail.custom_minimum_size.x=270
	var group:=ButtonGroup.new()
	for id in available:
		var tile:=Art.tile(id,int(items[id]))
		tile.name="Item_"+id
		tile.toggle_mode=true;tile.button_group=group;tile.button_pressed=id==state["item"]
		tile.pressed.connect(_choose.bind(detail,info,state,command,id))
		grid.add_child(tile)
		if source!="cargo" and info.get("usable",false):_wire_source(tile,state,source,id,id)
	_details(detail,info,state,command)

static func _choose(detail: VBoxContainer,info: Dictionary,state: Dictionary,command: Callable,id: String) -> void:
	if state.get("item")!=id:state["quantity"]=1
	state["item"]=id
	_details(detail,info,state,command)

static func _action(parent: VBoxContainer,title: String,verb: String,item: String,target: String,command: Callable,disabled: bool = false,quantity: int = 1) -> Button:
	var button:=UI.button(title,command.bind(verb,item,quantity,target),disabled)
	button.name="Action_"+verb+"_"+item+("_"+target.validate_node_name() if not target.is_empty() else "")
	parent.add_child(button)
	return button

static func _quantity_action(parent: VBoxContainer,title: String,verb: String,id: String,target: String,info: Dictionary,state: Dictionary,command: Callable) -> void:
	var maximum:=Rules.limit(info,str(state["source"]),id,verb,target)
	var amount:=int(state.get("quantity",1))
	var button:=_action(parent,title+" × "+str(amount),verb,id,target,command,maximum<amount,amount)
	button.tooltip_text="Доступно: "+str(maximum)
	if maximum<amount:button.tooltip_text+=" · проверьте доступ к месту хранения, запас и свободный вес."
	if verb=="transfer":_wire_drop(button,info,state,command,"peer",target)

static func _details(detail: VBoxContainer,info: Dictionary,state: Dictionary,command: Callable) -> void:
	_clear(detail)
	var source:=str(state["source"])
	var id:=str(state["item"])
	var items:Dictionary=info.get(source,{})
	var count:int=int(items.get(id,0))
	var top:=HBoxContainer.new()
	detail.add_child(top)
	top.add_child(Art.image(id,Vector2(66,66)))
	var desc:=VBoxContainer.new()
	desc.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	top.add_child(desc)
	desc.add_child(UI.wrap_label(str(Catalog.ITEMS.get(id,id)),UI.TEXT,23))
	desc.add_child(UI.wrap_label("%d шт. · %.2f кг/шт." % [count,float(Catalog.WEIGHTS.get(id,0))/1000.0],UI.MUTED,16))
	if not Art.condition(id).is_empty():detail.add_child(UI.label("Состояние: "+Art.condition(id).to_lower(),17,Art.condition_color(id)))
	if Catalog.EQUIPMENT.has(id):
		var def:Dictionary=Catalog.EQUIPMENT[id]
		if def.has("capacity"):detail.add_child(UI.label("Доп. вместимость: %.1f кг" % (float(def["capacity"])/1000.0),17,UI.GREEN))
		if def.has("insulation"):detail.add_child(UI.label("Теплоизоляция: %.2f" % float(def["insulation"]),17,UI.COLD))
	if source=="cargo":
		detail.add_child(UI.wrap_label("Несёт персонаж: "+str(info.get("owned_cargo",{}).get(id,0)),UI.MUTED,17))
		return
	state["quantity"]=clampi(int(state.get("quantity",1)),1,maxi(1,count))
	var qty:=HBoxContainer.new()
	detail.add_child(qty)
	qty.add_child(UI.label("Количество",16,UI.MUTED))
	var amount:=SpinBox.new()
	amount.name="InventoryQuantity"
	amount.min_value=1;amount.max_value=maxi(1,count);amount.step=1;amount.value=state["quantity"]
	amount.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	qty.add_child(amount)
	var max_count:int=Rules.limit(info,source,id,"take") if source=="stock" else count
	var maximum:=UI.button("Макс.",func():amount.value=max_count,max_count<=0)
	maximum.tooltip_text="Максимальное количество с учётом свободного веса" if source=="stock" else "Выбрать весь запас предмета"
	qty.add_child(maximum)
	var total:=UI.label("",16,UI.MUTED)
	total.name="InventorySelectedWeight"
	var grams:float=float(Catalog.WEIGHTS.get(id,0))
	total.text="Выбрано: %.2f кг" % (grams*float(amount.value)/1000.0)
	detail.add_child(total)
	var actions:=VBoxContainer.new()
	detail.add_child(actions)
	_render_actions(actions,info,state,command)
	amount.value_changed.connect(func(value:float):
		state["quantity"]=roundi(value)
		total.text="Выбрано: %.2f кг" % (grams*value/1000.0)
		_render_actions(actions,info,state,command))

static func _render_actions(parent: VBoxContainer,info: Dictionary,state: Dictionary,command: Callable) -> void:
	_clear(parent)
	var source:=str(state["source"])
	var id:=str(state["item"])
	var items:Dictionary=info.get(source,{})
	if source=="stock":
		_quantity_action(parent,"Взять","take",id,"",info,state,command)
		return
	if id=="meal":
		_action(parent,"Поесть · 5 мин","use",id,"",command,not bool(info.get("usable",false)) or float(info.get("satiety",100.0))>=100.0)
	if id in ["water","dirty_water"]:
		_action(parent,"Пить · 3 мин" if id=="water" else "Пить грязную (риск болезни)","use",id,"",command,not bool(info.get("usable",false)) or float(info.get("hydration",100.0))>=100.0)
	if id=="medicine":
		for condition in info.get("conditions",{}):
			if not info["conditions"][condition].get("treated",false):
				_action(parent,"Лечить · 15 мин: "+str(info["conditions"][condition]["kind"]),"use",id,str(condition),command,not bool(info.get("usable",false)) or int(items.get("bandage",0))<1)
	if Catalog.EQUIPMENT.has(id):
		var equip:=_action(parent,"Надеть","equip",id,"",command,Rules.limit(info,source,id,"equip")==0)
		equip.tooltip_text="Сменить экипировку можно в убежище, если хватает места для снятой вещи."
	_quantity_action(parent,"На склад","store",id,"",info,state,command)
	for peer in info.get("peers",[]):_quantity_action(parent,"Передать: "+str(peer["name"]),"transfer",id,str(peer["id"]),info,state,command)

static func _drag_data(_at: Vector2,control: Control,state: Dictionary,source: String,item: String,art_id: String) -> Variant:
	var count:int=1 if source=="equipment" or state.get("item")!=item else maxi(1,int(state.get("quantity",1)))
	var preview:=PanelContainer.new()
	preview.mouse_filter=Control.MOUSE_FILTER_IGNORE
	preview.add_theme_stylebox_override("panel",UI.window_style())
	var row:=HBoxContainer.new()
	row.mouse_filter=Control.MOUSE_FILTER_IGNORE
	preview.add_child(row)
	row.add_child(Art.image(art_id,Vector2(48,48)))
	var caption:=VBoxContainer.new()
	caption.mouse_filter=Control.MOUSE_FILTER_IGNORE
	row.add_child(caption)
	caption.add_child(UI.label(str(Catalog.ITEMS.get(art_id,art_id))+" × "+str(count),18))
	caption.add_child(UI.label("%.2f кг" % (float(Catalog.WEIGHTS.get(art_id,0))*count/1000.0),16,UI.MUTED))
	control.set_drag_preview(preview)
	return {"type":"nosa_inventory","actor":str(state.get("actor","")),"source":source,"item":item,"quantity":count}

static func _wire_source(control: Control,state: Dictionary,source: String,item: String,art_id: String) -> void:
	control.set_drag_forwarding(_drag_data.bind(control,state,source,item,art_id),Callable(),Callable())

static func _wire_drop(control: Control,info: Dictionary,state: Dictionary,command: Callable,destination: String,target: String="",source_drag: Callable=Callable()) -> void:
	control.set_drag_forwarding(source_drag,
		func(_at:Vector2,data:Variant):return not Rules.drop_command(info,str(state.get("actor","")),data,destination,target).is_empty(),
		func(_at:Vector2,data:Variant):
			var order:=Rules.drop_command(info,str(state.get("actor","")),data,destination,target)
			if not order.is_empty():command.call(order["verb"],order["item"],order["quantity"],order["target"]))
