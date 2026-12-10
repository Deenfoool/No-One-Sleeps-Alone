extends RefCounted
## Original user-uploaded images organized without recompression.
const BACKGROUND := "res://assets/ui/backgrounds/main_menu.png"
const LOGO := "res://assets/ui/logo/nosa_logo.png"

const MAP := "res://assets/ui/maps/winter_city.png"
const LOADING := {"bus":"res://assets/ui/loading/bus.jpg","city":"res://assets/ui/loading/city.jpg","forest":"res://assets/ui/loading/forest.jpg","checkpoint":"res://assets/ui/loading/checkpoint.jpg"}

static func texture(path: String) -> Texture2D:
	if ResourceLoader.exists(path):
		return load(path) as Texture2D
	return null

static func image(parent: Control,path: String,cover: bool = false) -> TextureRect:
	var rect := TextureRect.new()
	rect.texture = texture(path)
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED if cover else TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(rect)
	return rect
