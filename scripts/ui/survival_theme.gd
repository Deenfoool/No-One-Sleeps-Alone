extends RefCounted
## One palette and theme shared by menu, HUD and in-game windows.
const BG := Color("#151615")
const BODY_FONT = preload("res://assets/ui/fonts/RobotoCondensed.ttf")
const TITLE_FONT = preload("res://assets/ui/fonts/Oswald.ttf")
const CLICK = preload("res://assets/ui/audio/click.ogg")
const SWITCH = preload("res://assets/ui/audio/switch.ogg")
static var _font: FontFile
static var _heading_font: FontVariation
static var _styles: Dictionary = {}
const PANEL := Color("#292925")
const BORDER := Color("#514b41")
const TEXT := Color("#dad9d0")
const MUTED := Color("#969d9f")
const RED := Color("#a4473d")
const AMBER := Color("#d1a462")
const GREEN := Color("#849377")
const COLD := Color("#809eb9")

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
	var s:=style(Color(0.075,0.085,0.095,.97),Color("#45484a"),16)
	s.set_corner_radius_all(5)
	s.shadow_color=Color(0,0,0,.4)
	s.shadow_size=8
	s.shadow_offset=Vector2(0,4)
	return s

static func control_style(kind:String="normal",padding:int=9)->StyleBoxFlat:
	var fill:Color={"normal":Color("#24282a"),"hover":Color("#343a3c"),"active":Color("#443c2d"),"disabled":Color("#191c1e"),"danger":Color("#432a29")}.get(kind,Color("#24282a"))
	var edge:Color=AMBER if kind=="active" else Color("#4c5153")
	var s:=style(fill,edge,padding)
	s.set_corner_radius_all(3)
	return s

static func font() -> FontFile:
	if _font == null:
		_font = BODY_FONT.duplicate() as FontFile
		_font.multichannel_signed_distance_field = true
		_font.msdf_size = 64
	return _font

static func heading_font() -> FontVariation:
	if _heading_font == null:
		var file := TITLE_FONT.duplicate() as FontFile
		file.multichannel_signed_distance_field = true
		file.msdf_size = 64
		_heading_font = FontVariation.new()
		_heading_font.base_font = file
		_heading_font.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): 600}
	return _heading_font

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
	t.default_font_size = 20
	for type in ["Label","Button","CheckButton","OptionButton","LineEdit","ItemList","RichTextLabel","TabBar","TabContainer"]:
		t.set_color("font_color",type,TEXT)
	for type in ["Button","CheckButton","OptionButton"]:
		t.set_color("font_hover_color",type,Color.WHITE)
		t.set_color("font_pressed_color",type,TEXT)
		t.set_color("font_disabled_color",type,Color("#687075"))
		t.set_stylebox("normal",type,control_style("normal"))
		t.set_stylebox("hover",type,control_style("hover"))
		t.set_stylebox("pressed",type,control_style("active"))
		t.set_stylebox("hover_pressed",type,control_style("active"))
		t.set_stylebox("disabled",type,control_style("disabled"))
		var focus := style(Color.TRANSPARENT,AMBER,0)
		t.set_stylebox("focus",type,focus)
	t.set_stylebox("panel","PanelContainer",window_style())
	t.set_stylebox("panel","Panel",window_style())
	t.set_stylebox("embedded_border","Window",metal("panel",12))
	t.set_stylebox("tab_selected","TabContainer",metal("active",8))
	t.set_stylebox("tab_unselected","TabContainer",metal("normal",8))
	t.set_stylebox("panel","TabContainer",metal("panel",12))
	t.set_stylebox("normal","LineEdit",metal("disabled",10))
	t.set_stylebox("focus","LineEdit",style(BG,AMBER))
	t.set_stylebox("background","ProgressBar",style(BG,BORDER,0))
	t.set_stylebox("fill","ProgressBar",style(GREEN,GREEN,0))
	t.set_stylebox("panel","PopupMenu",metal("panel",5))
	t.set_stylebox("hover","PopupMenu",metal("hover",5))
	t.set_stylebox("panel","ItemList",metal("panel",6))
	t.set_stylebox("selected","ItemList",metal("active",4))
	t.set_stylebox("selected_focus","ItemList",metal("active",4))
	t.set_stylebox("slider","HSlider",metal("disabled",4))
	t.set_stylebox("grabber_area","HSlider",metal("active",4))
	t.set_stylebox("grabber_area_highlight","HSlider",metal("hover",4))
	t.set_color("font_color","PopupMenu",TEXT)
	t.set_constant("separation","VBoxContainer",10)
	t.set_constant("separation","HBoxContainer",12)
	t.set_constant("margin_left","MarginContainer",16)
	t.set_constant("margin_right","MarginContainer",16)
	return t

static func label(value: String,size: int = 18,color: Color = TEXT) -> Label:
	var l := Label.new()
	l.text = value
	l.add_theme_font_size_override("font_size",size + 4 if size < 20 else size)
	l.add_theme_color_override("font_color",color)
	return l

static func button(value: String,callback: Callable = Callable(),disabled: bool = false) -> Button:
	var b := Button.new()
	b.text = value
	b.custom_minimum_size.y = 42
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

static func danger(b: Button) -> void:
	b.add_theme_stylebox_override("normal",control_style("danger"))
	b.add_theme_color_override("font_color",Color("#e0aaa1"))
