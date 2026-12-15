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

static func condition(id: String) -> String:
	if id.ends_with("_broken"):return "Сломано"
	if id.ends_with("_worn"):return "Изношено"
	if Catalog.WEAR_NEXT.has(id):return "Исправно"
	return ""

static func condition_color(id: String) -> Color:
	if id.ends_with("_broken"):return UI.RED
	if id.ends_with("_worn"):return UI.AMBER
	return UI.GREEN

static func item_tooltip(id: String,count: int) -> String:
	var grams:int=int(Catalog.WEIGHTS.get(id,0))
	var value: String="%s\nКоличество: %d · %.2f кг/шт.\nОбщий вес: %.2f кг" % [Catalog.ITEMS.get(id,id),count,grams/1000.0,grams*count/1000.0]
	if not condition(id).is_empty():value+="\nСостояние: "+condition(id)
	return value

static func image(id: String,dimensions: Vector2) -> TextureRect:
	var result := TextureRect.new()
	result.texture = texture(id)
	if id.ends_with("_broken") or id.ends_with("_worn"):result.modulate=condition_color(id)
	result.custom_minimum_size = dimensions
	result.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	result.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	result.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return result

static func tile(id: String,count: int) -> Button:
	var button := Button.new()
	button.custom_minimum_size = Vector2(120,126)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	button.tooltip_text = item_tooltip(id,count)
	button.clip_contents=true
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
	var picture:=image(id,Vector2(48,44))
	column.add_child(picture)
	var label := UI.wrap_label(str(Catalog.ITEMS.get(id,id)),UI.TEXT if count>0 else UI.MUTED,15)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(label)
	var number := UI.label("×"+str(count),17,UI.TEXT if count>0 else UI.MUTED)
	number.name="ItemCount"
	number.add_theme_font_override("font",UI.numeric_font())
	number.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	number.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(number)
	if not condition(id).is_empty():
		var badge:=UI.label(condition(id),13,condition_color(id))
		badge.name="ItemCondition"
		badge.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		badge.mouse_filter=Control.MOUSE_FILTER_IGNORE
		column.add_child(badge)
	return button
