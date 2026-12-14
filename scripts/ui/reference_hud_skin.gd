extends RefCounted
const ROOT="res://assets/ui/reference_hud/"
static var styles:Dictionary={}
static func box(kind:String)->StyleBoxTexture:
	if not styles.has(kind):
		var style:=StyleBoxTexture.new();style.texture=load(ROOT+kind+".svg")
		for side in [SIDE_LEFT,SIDE_TOP,SIDE_RIGHT,SIDE_BOTTOM]:style.set_texture_margin(side,10);style.set_content_margin(side,0)
		styles[kind]=style
	return styles[kind]
static func icon(kind:String)->Texture2D:
	return load(ROOT+kind+".svg") as Texture2D
static func button(button:Button,selected:bool=false)->void:
	button.add_theme_stylebox_override("normal",box("selected" if selected else "button"))
	button.add_theme_stylebox_override("hover",box("button_hover"));button.add_theme_stylebox_override("pressed",box("selected"))
	button.add_theme_stylebox_override("disabled",box("button"))
