extends RefCounted
const UI = preload("res://scripts/ui/survival_theme.gd")

static func navigation_style(state: String) -> StyleBoxFlat:
	var fill := Color(0.10,0.14,0.17,0.15)
	var edge := Color.TRANSPARENT
	if state == "hover":
		fill = Color(0.18,0.24,0.28,0.72)
		edge = UI.MUTED
	elif state == "active":
		fill = Color(0.20,0.18,0.14,0.86)
		edge = UI.AMBER
	var box := UI.style(fill,edge,12)
	box.set_border_width_all(0)
	box.border_width_left = 3
	box.content_margin_left = 18
	box.content_margin_right = 14
	box.set_corner_radius_all(2)
	return box

static func navigation(button: Button,selected: bool = false) -> void:
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.add_theme_stylebox_override("normal",navigation_style("active" if selected else "normal"))
	button.add_theme_stylebox_override("hover",navigation_style("hover"))
	button.add_theme_stylebox_override("pressed",navigation_style("active"))
	button.add_theme_stylebox_override("hover_pressed",navigation_style("active"))
	button.add_theme_stylebox_override("disabled",navigation_style("disabled"))
	button.add_theme_color_override("font_disabled_color",Color("#7a878c"))
	if selected: button.add_theme_color_override("font_color",UI.AMBER)

static func settings_tab(id: String,title: String,selected: bool,callback: Callable) -> Button:
	var button := UI.button(title,callback)
	button.name = "SettingsTab_"+id
	button.custom_minimum_size = Vector2(214,58)
	button.add_theme_font_size_override("font_size",22)
	button.icon = load("res://assets/ui/icons/settings/"+id+".svg") as Texture2D
	button.add_theme_constant_override("icon_max_width",27)
	button.add_theme_constant_override("h_separation",14)
	button.expand_icon = false
	navigation(button,selected)
	return button

static func setting_row(parent: VBoxContainer,title: String,control: Control,detail: String = "") -> void:
	var row := HBoxContainer.new()
	row.custom_minimum_size.y = 58
	row.add_theme_constant_override("separation",20)
	parent.add_child(row)
	var text := VBoxContainer.new()
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	text.add_theme_constant_override("separation",3)
	row.add_child(text)
	text.add_child(UI.wrap_label(title,UI.TEXT,20))
	if not detail.is_empty(): text.add_child(UI.wrap_label(detail,UI.MUTED,15))
	control.custom_minimum_size.x = 225
	control.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(control)
	var line := ColorRect.new()
	line.color = UI.BORDER
	line.custom_minimum_size.y = 1
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(line)
