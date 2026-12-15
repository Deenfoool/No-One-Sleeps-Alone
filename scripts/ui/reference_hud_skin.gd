extends RefCounted
const ROOT="res://assets/ui/reference_hud/"
const UI=preload("res://scripts/ui/survival_theme.gd")
static var styles:Dictionary={}
static var icons:Dictionary={}
const LUCIDE={"meal":"utensils","water":"droplets","wood":"flame","medicine":"cross","fuel":"fuel","hammer":"hammer","map":"map","journal":"book-open","tasks":"clipboard-list","clock":"clock","temperature":"thermometer","bus":"bus","bed":"bed-double","pause":"pause","play":"play","guard":"shield","drink":"cup-soda","pack":"backpack","work":"wrench","idle":"hourglass","walk":"footprints","close":"x","radio":"radio","settings":"settings","warning":"triangle-alert","inventory":"package"}
static func box(kind:String)->StyleBoxFlat:
	if not styles.has(kind):
		var fill:Color={"panel":Color(0.078,0.102,0.118,.96),"button":UI.PANEL,"button_hover":Color("#324149"),"selected":Color("#55432e")}.get(kind,UI.PANEL)
		var edge:Color=UI.AMBER if kind=="selected" else UI.BORDER
		var style:=UI.style(fill,edge,0)
		style.set_corner_radius_all(2)
		if kind=="panel":style.border_width_top=2
		if kind=="selected":
			style.set_border_width_all(2)
			style.border_width_bottom=3
		styles[kind]=style
	return styles[kind]
static func health_fill(injured: bool) -> StyleBoxFlat:
	var key := "health_low" if injured else "health_ok"
	if not styles.has(key):
		var color := UI.RED if injured else UI.GREEN
		styles[key] = UI.style(color,color,0)
	return styles[key]

static func icon(kind:String)->Texture2D:
	if not icons.has(kind):
		var path:String="res://assets/ui/icons/lucide/"+str(LUCIDE[kind])+".svg" if LUCIDE.has(kind) else ROOT+kind+".svg"
		icons[kind]=load(path) as Texture2D
	return icons[kind]
static func button(button:Button,selected:bool=false)->void:
	button.add_theme_stylebox_override("normal",box("selected" if selected else "button"))
	button.add_theme_stylebox_override("hover",box("button_hover"))
	button.add_theme_stylebox_override("pressed",box("selected"))
	button.add_theme_stylebox_override("hover_pressed",box("selected"))
	button.add_theme_stylebox_override("disabled",box("panel"))
	button.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
