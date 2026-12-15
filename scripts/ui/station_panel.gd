extends RefCounted
## Pure presentation. Recipe definitions and available orders are supplied by the existing simulation.
const UI = preload("res://scripts/ui/survival_theme.gd")
const Art = preload("res://scripts/ui/item_art.gd")
const Items = preload("res://scripts/inventory/item_catalog.gd")
const Recipes = preload("res://scripts/construction/recipe_catalog.gd")
const VERBS := {"refuel":"Подложить дрова","warm":"Погреться","switch_on":"Включить","switch_off":"Выключить","repair":"Отремонтировать","insulate":"Утеплить помещение"}
const ACTION_ART := {"refuel":"wood","warm":"wood","repair":"components","insulate":"cloth"}

static func build(root: VBoxContainer,info: Dictionary,actions: Array,request: Callable) -> void:
	var kind := str(info.get("kind",""))
	var summary := UI.panel(root)
	var header := HBoxContainer.new()
	summary.add_child(header)
	var image := TextureRect.new()
	var path := "res://assets/ui/icons/buildings/"+("heater" if kind=="stove" else kind)+".svg"
	image.texture = load(path) as Texture2D
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	image.custom_minimum_size = Vector2(76,68)
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	header.add_child(image)
	var description := VBoxContainer.new()
	description.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(description)
	description.add_child(UI.label(str(info.get("actor_name","")),20))
	var integrity := float(info.get("integrity",0))
	description.add_child(UI.label("Состояние: %.0f%%" % integrity,16,UI.GREEN if integrity>=65 else UI.RED))
	var health := ProgressBar.new()
	health.max_value = 100
	health.value = integrity
	health.show_percentage = false
	health.custom_minimum_size.y = 6
	description.add_child(health)
	if kind == "heater":
		var stats := HBoxContainer.new()
		summary.add_child(stats)
		_metric(stats,"В помещении","%+.1f °C" % float(info.get("temperature",0)),UI.COLD if float(info.get("temperature",0))<10 else UI.TEXT)
		_metric(stats,"Печь","Включена" if info.get("on",false) else "Выключена",UI.AMBER if info.get("on",false) else UI.MUTED)
		var fuel := HBoxContainer.new()
		summary.add_child(fuel)
		if info.get("electric",false):
			_metric(fuel,"Питание","%.0f%%" % (float(info.get("power",0))*100.0),UI.TEXT)
		else:
			_metric(fuel,"Остаток горения","%d мин" % int(info.get("burn",0)),UI.TEXT)
			_metric(fuel,"Дрова в запасе","%d шт." % int(info.get("stock",{}).get("wood",0)),UI.TEXT)
	elif info.get("electric",false):
		summary.add_child(UI.label("Электропитание: %.0f%%" % (float(info.get("power",0))*100.0),16,UI.MUTED))
	var recipes: Array = []
	var other: Array = []
	for action in actions:
		var id := str(action.get("id",""))
		var verb := id.get_slice("|",1)
		if verb.begins_with("recipe:"): recipes.append(action)
		else: other.append(action)
	if not recipes.is_empty():
		UI.section(root,"Рецепты")
		var stock: Dictionary = info.get("stock",{})
		for action in recipes: _recipe(root,action,stock,request)
	if not other.is_empty():
		UI.section(root,"Действия с оборудованием" if kind=="heater" else "Другие действия")
		for action in other: _operation(root,action,request)
	if recipes.is_empty() and other.is_empty():
		root.add_child(UI.wrap_label("Для выбранного персонажа сейчас нет доступных действий.",UI.MUTED,17))
	root.add_child(UI.wrap_label("Время указано для выбранного персонажа. Shift + нажатие добавляет приказ в очередь.",UI.MUTED,15))

static func _metric(parent: HBoxContainer,title: String,value: String,color: Color) -> void:
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation",2)
	parent.add_child(column)
	column.add_child(UI.label(title,15,UI.MUTED))
	column.add_child(UI.label(value,21,color))

static func _recipe(parent: VBoxContainer,action: Dictionary,stock: Dictionary,request: Callable) -> void:
	var id := str(action["id"])
	var recipe_id := id.get_slice("|",1).trim_prefix("recipe:")
	var recipe := Recipes.entry(recipe_id)
	if recipe.is_empty():
		_operation(parent,action,request)
		return
	var card := UI.panel(parent)
	var top := HBoxContainer.new()
	card.add_child(top)
	var output: Dictionary = recipe["output"]
	var output_id := str(output.keys()[0]) if not output.is_empty() else ""
	top.add_child(Art.image(output_id,Vector2(58,54)))
	var title := VBoxContainer.new()
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(title)
	title.add_child(UI.wrap_label(str(action.get("label",recipe_id)).get_slice("\n",0),UI.TEXT,21))
	var products: Array[String] = []
	for item in output: products.append("%s × %d" % [Items.ITEMS.get(item,item),output[item]])
	title.add_child(UI.wrap_label("Результат: "+", ".join(products),UI.GREEN,16))
	top.add_child(UI.label("%d мин" % int(action.get("minutes",recipe["minutes"])),17,UI.MUTED))
	var enough := true
	for item in recipe["cost"]:
		var have := int(stock.get(item,0))
		var need := int(recipe["cost"][item])
		var ok := have>=need
		enough = enough and ok
		var material := HBoxContainer.new()
		card.add_child(material)
		material.add_child(Art.image(str(item),Vector2(25,23)))
		var label := UI.label(str(Items.ITEMS.get(item,item)),16)
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		material.add_child(label)
		material.add_child(UI.label("%d / %d" % [have,need],17,UI.GREEN if ok else UI.RED))
	var enabled := bool(action.get("enabled",false)) and enough
	var reason := "Не хватает материалов" if not enough else ("Недоступно выбранному персонажу" if not enabled else "")
	if not reason.is_empty(): card.add_child(UI.wrap_label(reason,UI.AMBER,15))
	var button := UI.button("Изготовить" if enabled else "Недоступно",request.bind(id),not enabled)
	button.name = "Recipe_"+recipe_id
	button.tooltip_text = str(action.get("reason",reason))
	if enabled: UI.accent(button)
	card.add_child(button)

static func _operation(parent: VBoxContainer,action: Dictionary,request: Callable) -> void:
	var id := str(action.get("id",""))
	if id.is_empty(): return
	var verb := id.get_slice("|",1)
	var enabled := bool(action.get("enabled",false))
	var row := HBoxContainer.new()
	parent.add_child(row)
	if ACTION_ART.has(verb): row.add_child(Art.image(str(ACTION_ART[verb]),Vector2(28,28)))
	var description := VBoxContainer.new()
	description.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(description)
	description.add_child(UI.wrap_label(str(VERBS.get(verb,action.get("label",id))),UI.TEXT,18))
	var minutes := int(action.get("minutes",0))
	var reason := str(action.get("reason",""))
	if not enabled and reason.is_empty(): reason = "Действие недоступно"
	if not reason.is_empty(): description.add_child(UI.wrap_label(reason,UI.MUTED if enabled else UI.AMBER,15))
	var button := UI.button(("%d мин" % minutes) if minutes>0 else "Выбрать",request.bind(id),not enabled)
	button.name = "StationAction_"+verb.validate_node_name() if not verb.is_empty() else "StationAction"
	button.custom_minimum_size.x = 94
	row.add_child(button)
