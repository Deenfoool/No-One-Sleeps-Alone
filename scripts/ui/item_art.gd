extends RefCounted
const Catalog = preload("res://scripts/inventory/item_catalog.gd")
const UI = preload("res://scripts/ui/survival_theme.gd")
const FALLBACK := "res://assets/ui/icons/items/empty.svg"
static var _textures:Dictionary={}

static func texture(id: String) -> Texture2D:
	if _textures.has(id):return _textures[id]
	var base := id.trim_suffix("_worn").trim_suffix("_broken")
	var path := "res://assets/ui/icons/items/"+base+".svg"
	if not ResourceLoader.exists(path):
		path = "res://assets/ui/icons/resources/"+id+".svg"
	if not ResourceLoader.exists(path): path = FALLBACK
	_textures[id]=load(path) as Texture2D
	return _textures[id]

static func image(id: String,dimensions: Vector2) -> TextureRect:
	var result := TextureRect.new()
	result.texture = texture(id)
	result.custom_minimum_size = dimensions
	result.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	result.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	result.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return result

static func tile(id: String,count: int) -> Button:
	var button := Button.new()
	button.custom_minimum_size = Vector2(108,96)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	button.tooltip_text = "%s · %d г/шт." % [Catalog.ITEMS.get(id,id),Catalog.WEIGHTS.get(id,0)]
	button.pressed.connect(func(): UI.sound(UI.CLICK))
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left","right","top","bottom"]: margin.add_theme_constant_override("margin_"+side,6)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(margin)
	var column := VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_theme_constant_override("separation",2)
	margin.add_child(column)
	var picture:=image(id,Vector2(43,38))
	if id.ends_with("_broken"):picture.modulate=Color("#b9685e")
	elif id.ends_with("_worn"):picture.modulate=Color("#cfa36b")
	column.add_child(picture)
	var label := UI.wrap_label(str(Catalog.ITEMS.get(id,id)),UI.TEXT if count>0 else UI.MUTED,15)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(label)
	var number := UI.label("×"+str(count),17,UI.TEXT if count>0 else UI.MUTED)
	number.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	number.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(number)
	return button
