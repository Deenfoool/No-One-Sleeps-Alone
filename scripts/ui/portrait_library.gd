extends RefCounted
## Independent AtlasTexture per portrait. No runtime image processing or duplicated textures.
const Catalog = preload("res://scripts/characters/portrait_catalog.gd")
static var _cache: Dictionary = {}

static func texture(id: String) -> Texture2D:
	if _cache.has(id): return _cache[id] as Texture2D
	var cell := Catalog.cell(id)
	if cell.x < 0: return null
	var sex: String = id.get_slice("/",0)
	var path: String = "res://assets/ui/portraits/atlases/"+sex+".png"
	if not ResourceLoader.exists(path): return null
	var atlas := load(path) as Texture2D
	if atlas == null or atlas.get_width()%4 != 0 or atlas.get_height()%6 != 0: return null
	var dimensions := Vector2(float(atlas.get_width())/4.0,float(atlas.get_height())/6.0)
	var portrait := AtlasTexture.new()
	portrait.atlas = atlas
	portrait.region = Rect2(Vector2(cell)*dimensions,dimensions)
	portrait.filter_clip = true
	_cache[id] = portrait
	return portrait

static func view(parent: Control,id: String,minimum: Vector2 = Vector2(64,64)) -> TextureRect:
	var rect := TextureRect.new()
	rect.texture = texture(id)
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	rect.custom_minimum_size = minimum
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(rect)
	return rect
