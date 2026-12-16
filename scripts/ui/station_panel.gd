extends RefCounted
## Pure presentation. Recipe definitions and available orders are supplied by the existing simulation.
const UI = preload("res://scripts/ui/survival_theme.gd")
const Rows = preload("res://scripts/ui/context_actions.gd")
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
	image.texture = load(path) as Texture2D if ResourceLoader.exists(path) else Art.texture("")
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	image.custom_minimum_size = Vector2(50,48)
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	header.add_child(image)
	var description := VBoxContainer.new()
	description.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(description)
	var integrity := float(info.get("integrity",0))
	var integrity_color:=UI.GREEN if integrity>=65 else UI.RED
	description.add_child(UI.label("Состояние: %.0f%%" % integrity,16,integrity_color))
	var health := ProgressBar.new()
	health.max_value = 100
	health.value = integrity
	health.show_percentage = false
	health.custom_minimum_size.y = 8
	health.add_theme_stylebox_override("fill",UI.style(integrity_color,Color.TRANSPARENT,0))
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
	for action in Rows.unique_actions(actions):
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
	

static func _metric(parent: HBoxContainer,title: String,value: String,color: Color) -> void:
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation",2)
	parent.add_child(column)
	column.add_child(UI.label(title,15,UI.MUTED))
	column.add_child(UI.label(value,21,color))

static func _recipe(parent: VBoxContainer,action: Dictionary,stock: Dictionary,request: Callable) -> void:
	var id:=str(action["id"])
	var recipe_id:=id.get_slice("|",1).trim_prefix("recipe:")
	var recipe:=Recipes.entry(recipe_id)
	if recipe.is_empty():
		_operation(parent,action,request)
		return
	var model:Dictionary=action.duplicate()
	model["label"]=str(action.get("label",recipe_id)).get_slice("\n",0)
	var products:Array[String]=[]
	for item in recipe["output"]:products.append("%s × %d" % [Items.ITEMS.get(item,item),recipe["output"][item]])
	model["detail"]="Результат: "+", ".join(products)
	var ingredients:Array[String]=[]
	var enough:=true
	var batches:int=1000000000
	for item in recipe["cost"]:
		var have:int=int(stock.get(item,0))
		var need:int=int(recipe["cost"][item])
		enough=enough and have>=need
		batches=mini(batches,floori(float(have)/maxf(1.0,float(need))))
		ingredients.append("%s %d/%d" % [Items.ITEMS.get(item,item),have,need])
	model["cost_text"]=", ".join(ingredients)
	if not recipe["cost"].is_empty():model["detail"]+=" · По сырью: %d циклов" % batches
	if recipe.get("power",false):model["detail"]+=" · Нужно питание"
	model["enabled"]=bool(action.get("enabled",false)) and enough
	if not enough:
		var missing:Array[String]=[]
		for item in recipe["cost"]:
			var deficit:=int(recipe["cost"][item])-int(stock.get(item,0))
			if deficit>0:missing.append("%s × %d" % [Items.ITEMS.get(item,item),deficit])
		var original:=str(model.get("reason",""))
		model["reason"]="Не хватает: "+", ".join(missing)+("\n"+original if not original.is_empty() else "")
	Rows.row(parent,model,request,"Recipe_"+recipe_id)

static func _operation(parent: VBoxContainer,action: Dictionary,request: Callable) -> void:
	var id:=str(action.get("id",""))
	if id.is_empty():return
	var verb:=id.get_slice("|",1)
	var model:Dictionary=action.duplicate()
	model["label"]=str(VERBS.get(verb,action.get("label",id)))
	Rows.row(parent,model,request,"StationAction_"+verb.validate_node_name() if not verb.is_empty() else "StationAction")
