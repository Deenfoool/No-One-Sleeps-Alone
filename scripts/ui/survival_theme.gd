extends RefCounted
## One palette and theme shared by menu, HUD and in-game windows.
const BG := Color("#12181c")
const SMALL := 16
const BODY := 22
const HEADING := 32
const TARGET := 44
const BODY_FONT = preload("res://assets/ui/fonts/RobotoCondensed.ttf")
const TITLE_FONT = preload("res://assets/ui/fonts/Oswald.ttf")
const CLICK = preload("res://assets/ui/audio/click.ogg")
const SWITCH = preload("res://assets/ui/audio/switch.ogg")
static var _font: FontFile
static var _heading_font: FontVariation
static var _styles: Dictionary = {}
static var _numeric_font: FontVariation
const PANEL := Color("#222c32")
const BORDER := Color("#46545c")
const TEXT := Color("#e5e3db")
const MUTED := Color("#a8b4b8")
const RED := Color("#b9685e")
const AMBER := Color("#cfa36b")
const GREEN := Color("#8dab90")
const COLD := Color("#87a9c5")

static func style(fill: Color,border: Color = BORDER,padding: int = 12) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = fill
	s.border_color = border
	s.set_border_width_all(1)
	s.content_margin_left = padding
	s.content_margin_right = padding
	s.content_margin_top = padding
	s.content_margin_bottom = padding
	return s

static func window_style() -> StyleBoxFlat:
	var s := style(Color(0.078,0.102,0.118,0.98),BORDER,20)
	s.set_corner_radius_all(3)
	s.shadow_color = Color(0,0,0,0.6)
	s.shadow_size = 16
	s.shadow_offset = Vector2(0,8)
	s.border_width_top = 2
	return s

static func card_style() -> StyleBoxFlat:
	var s := style(PANEL,Color("#303e45"),12)
	s.set_corner_radius_all(3)
	return s

static func control_style(kind: String = "normal",padding: int = 9) -> StyleBoxFlat:
	var fill: Color = {"normal":Color("#232d33"),"hover":Color("#324149"),"active":Color("#55432e"),"disabled":Color("#1a2226"),"danger":Color("#492c2a")}.get(kind,PANEL)
	var edge: Color = AMBER if kind == "active" else Color("#39484f")
	var s := style(fill,edge,padding)
	s.set_corner_radius_all(3)
	if kind == "active":
		s.border_width_bottom = 2
	return s

static func section(parent: Node,value: String) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation",10)
	parent.add_child(row)
	var title := label(value,18,AMBER)
	title.add_theme_font_override("font",heading_font())
	row.add_child(title)
	var rule := ColorRect.new()
	rule.color = BORDER
	rule.custom_minimum_size.y = 1
	rule.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rule.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(rule)

static func font() -> FontFile:
	if _font == null:
		_font = BODY_FONT.duplicate() as FontFile
		_font.multichannel_signed_distance_field = true
		_font.msdf_size = 64
		_font.msdf_pixel_range = 12
		_font.generate_mipmaps = true
	return _font

static func heading_font() -> FontVariation:
	if _heading_font == null:
		var file := TITLE_FONT.duplicate() as FontFile
		file.multichannel_signed_distance_field = true
		file.msdf_size = 64
		file.msdf_pixel_range = 12
		file.generate_mipmaps = true
		_heading_font = FontVariation.new()
		_heading_font.base_font = file
		_heading_font.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): 600}
	return _heading_font

static func numeric_font() -> FontVariation:
	if _numeric_font == null:
		_numeric_font=FontVariation.new()
		_numeric_font.base_font=font()
		_numeric_font.opentype_features={TextServerManager.get_primary_interface().name_to_tag("tnum"):1}
	return _numeric_font

static func metal(kind: String = "normal",padding: int = 12) -> StyleBoxTexture:
	var key := "%s:%d" % [kind,padding]
	if not _styles.has(key):
		var s := StyleBoxTexture.new()
		s.texture = load("res://assets/ui/themes/metal_"+kind+".svg") as Texture2D
		for side in [SIDE_LEFT,SIDE_TOP,SIDE_RIGHT,SIDE_BOTTOM]:
			s.set_texture_margin(side,8)
			s.set_content_margin(side,padding)
		s.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_STRETCH
		s.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_STRETCH
		_styles[key] = s
	return _styles[key]

static func sound(stream: AudioStream,volume: float = -18.0) -> void:
	if DisplayServer.get_name() == "headless": return
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null: return
	var player := tree.root.get_node_or_null("SurvivalUISound") as AudioStreamPlayer
	if player == null:
		player = AudioStreamPlayer.new()
		player.name = "SurvivalUISound"
		player.process_mode = Node.PROCESS_MODE_ALWAYS
		if AudioServer.get_bus_index("Effects") >= 0: player.bus = "Effects"
		tree.root.add_child(player)
	player.stream = stream
	player.volume_db = volume
	player.play()

static func build() -> Theme:
	var t := Theme.new()
	t.default_font = font()
	t.default_font_size = 22
	for type in ["Label","Button","CheckButton","OptionButton","LineEdit","ItemList","RichTextLabel","TabBar","TabContainer"]:
		t.set_color("font_color",type,TEXT)
	for type in ["Button","CheckButton","OptionButton"]:
		t.set_color("font_hover_color",type,Color.WHITE)
		t.set_color("font_pressed_color",type,TEXT)
		t.set_color("font_disabled_color",type,Color("#89969b"))
		t.set_stylebox("normal",type,control_style("normal"))
		t.set_stylebox("hover",type,control_style("hover"))
		t.set_stylebox("pressed",type,control_style("active"))
		t.set_stylebox("hover_pressed",type,control_style("active"))
		t.set_stylebox("disabled",type,control_style("disabled"))
		var focus := style(Color.TRANSPARENT,AMBER,0)
		focus.set_border_width_all(2)
		focus.set_corner_radius_all(3)
		t.set_stylebox("focus",type,focus)
	t.set_stylebox("panel","PanelContainer",card_style())
	t.set_stylebox("panel","Panel",window_style())
	t.set_stylebox("embedded_border","Window",window_style())
	t.set_stylebox("tab_selected","TabContainer",control_style("active",8))
	t.set_stylebox("tab_unselected","TabContainer",control_style("normal",8))
	t.set_stylebox("panel","TabContainer",window_style())
	t.set_stylebox("normal","LineEdit",control_style("disabled",10))
	var field_focus:=style(Color.TRANSPARENT,AMBER,10)
	field_focus.set_border_width_all(2)
	t.set_stylebox("focus","LineEdit",field_focus)
	t.set_stylebox("background","ProgressBar",style(BG,BORDER,0))
	t.set_stylebox("fill","ProgressBar",style(GREEN,GREEN,0))
	t.set_stylebox("panel","PopupMenu",card_style())
	t.set_stylebox("hover","PopupMenu",control_style("hover",5))
	t.set_color("font_hover_color","PopupMenu",Color.WHITE)
	t.set_color("font_disabled_color","PopupMenu",MUTED)
	t.set_stylebox("panel","ItemList",card_style())
	t.set_stylebox("selected","ItemList",control_style("active",4))
	t.set_stylebox("selected_focus","ItemList",control_style("active",4))
	t.set_stylebox("slider","HSlider",style(BG,BORDER,4))
	t.set_stylebox("grabber_area","HSlider",control_style("active",4))
	t.set_stylebox("grabber_area_highlight","HSlider",control_style("hover",4))
	for type in ["VScrollBar","HScrollBar"]:
		t.set_stylebox("scroll",type,style(BG,Color.TRANSPARENT,3))
		t.set_stylebox("grabber",type,style(BORDER,Color.TRANSPARENT,4))
		t.set_stylebox("grabber_highlight",type,style(MUTED,Color.TRANSPARENT,4))
		t.set_stylebox("grabber_pressed",type,style(AMBER,Color.TRANSPARENT,4))
	t.set_color("font_color","PopupMenu",TEXT)
	t.set_color("font_color","TooltipLabel",TEXT)
	t.set_font_size("font_size","TooltipLabel",18)
	t.set_stylebox("panel","TooltipPanel",window_style())
	t.set_constant("h_separation","Button",10)
	t.set_constant("separation","VBoxContainer",10)
	t.set_constant("separation","HBoxContainer",12)
	t.set_constant("margin_left","MarginContainer",16)
	t.set_constant("margin_right","MarginContainer",16)
	return t

static func label(value: String,size: int = 18,color: Color = TEXT) -> Label:
	var l := Label.new()
	l.text = value
	l.add_theme_font_size_override("font_size",size)
	l.add_theme_color_override("font_color",color)
	return l

static func button(value: String,callback: Callable = Callable(),disabled: bool = false) -> Button:
	var b := Button.new()
	b.text = value
	b.custom_minimum_size.y = TARGET
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.disabled = disabled
	b.pressed.connect(func(): sound(CLICK))
	if callback.is_valid(): b.pressed.connect(callback)
	return b

static func panel(parent: Node) -> VBoxContainer:
	var p := PanelContainer.new()
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p.size_flags_vertical = Control.SIZE_EXPAND_FILL
	parent.add_child(p)
	var v := VBoxContainer.new()
	p.add_child(v)
	return v

static func wrap_label(value: String,color: Color = TEXT,size: int = 16) -> Label:
	var l := label(value,size,color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l

static func accent(b: Button) -> void:
	b.add_theme_stylebox_override("normal",control_style("active"))
	var hover:=control_style("active")
	hover.bg_color=hover.bg_color.lightened(.12)
	b.add_theme_stylebox_override("hover",hover)
	b.add_theme_stylebox_override("pressed",control_style("active"))

static func danger(b: Button) -> void:
	b.add_theme_stylebox_override("normal",control_style("danger"))
	var hover:=control_style("danger")
	hover.bg_color=hover.bg_color.lightened(.12)
	b.add_theme_stylebox_override("hover",hover)
	b.add_theme_stylebox_override("pressed",control_style("danger"))
	b.add_theme_color_override("font_color",Color("#e0aaa1"))
