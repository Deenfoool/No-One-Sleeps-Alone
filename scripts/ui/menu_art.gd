extends RefCounted
## Original user-uploaded images kept in root without recompression.
const BACKGROUND := "res://Тёплый приют среди снежной пустоши.png"
const LOGO := "res://Никто не спит один_ мрачный логотип.png"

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
