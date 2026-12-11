extends RefCounted
## One palette and theme shared by menu, HUD and in-game windows.
const BG := Color("#151615")
static var _font: SystemFont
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

static func font() -> SystemFont:
	if _font == null:
		_font = SystemFont.new()
		_font.font_names = PackedStringArray(["Roboto Condensed","PT Sans","Segoe UI","Arial","DejaVu Sans"])
		_font.font_weight = 500
		_font.multichannel_signed_distance_field = true
		_font.msdf_size = 64
	return _font

static func build() -> Theme:
	var t := Theme.new()
	t.default_font = font()
	t.default_font_size = 22
	for type in ["Label","Button","CheckButton","OptionButton","LineEdit","ItemList","RichTextLabel","TabBar","TabContainer"]:
		t.set_color("font_color",type,TEXT)
	for type in ["Button","CheckButton","OptionButton"]:
		t.set_color("font_hover_color",type,Color.WHITE)
		t.set_color("font_pressed_color",type,TEXT)
		t.set_color("font_disabled_color",type,Color("#687075"))
		t.set_stylebox("normal",type,style(PANEL))
		t.set_stylebox("hover",type,style(Color("#343b40"),MUTED))
		t.set_stylebox("pressed",type,style(BG,AMBER))
		t.set_stylebox("disabled",type,style(Color("#171b20"),Color("#282e32")))
		var focus := style(Color.TRANSPARENT,AMBER,0)
		t.set_stylebox("focus",type,focus)
	t.set_stylebox("panel","PanelContainer",style(Color("#20272cf2"),BORDER,18))
	t.set_stylebox("normal","LineEdit",style(BG))
	t.set_stylebox("focus","LineEdit",style(BG,AMBER))
	t.set_stylebox("background","ProgressBar",style(BG,BORDER,0))
	t.set_stylebox("fill","ProgressBar",style(GREEN,GREEN,0))
	t.set_stylebox("panel","PopupMenu",style(BG,BORDER,5))
	t.set_stylebox("hover","PopupMenu",style(PANEL,AMBER,5))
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
	b.custom_minimum_size.y = 48
	b.disabled = disabled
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
	var s := style(Color("#373027"),AMBER)
	s.set_border_width_all(2)
	b.add_theme_stylebox_override("normal",s)

static func danger(b: Button) -> void:
	b.add_theme_stylebox_override("normal",style(Color("#34201f"),RED))
	b.add_theme_color_override("font_color",Color("#e0aaa1"))
