extends RefCounted
const ROOT="res://assets/ui/reference_hud/"
const UI=preload("res://scripts/ui/survival_theme.gd")
static var styles:Dictionary={}
static func box(kind:String)->StyleBoxFlat:
	if not styles.has(kind):
		var fill:Color={"panel":Color(0.06,0.075,0.085,.94),"button":Color("#202628"),"button_hover":Color("#30393c"),"selected":Color("#3b3426")}.get(kind,Color("#202628"))
		var edge:Color=UI.AMBER if kind=="selected" else Color("#41484a")
		var style:=UI.style(fill,edge,0)
		style.set_corner_radius_all(3)
		if kind=="selected":style.set_border_width_all(2)
		styles[kind]=style
	return styles[kind]
static func icon(kind:String)->Texture2D:
	return load(ROOT+kind+".svg") as Texture2D
static func button(button:Button,selected:bool=false)->void:
	button.add_theme_stylebox_override("normal",box("selected" if selected else "button"))
	button.add_theme_stylebox_override("hover",box("button_hover"))
	button.add_theme_stylebox_override("pressed",box("selected"))
	button.add_theme_stylebox_override("disabled",box("panel"))
