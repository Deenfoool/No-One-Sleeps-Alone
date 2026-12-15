extends Control
## Image-space polygon hit testing uses the exact authored silhouette, not a bounding rectangle.
const Data = preload("res://scripts/ui/city_map_data.gd")
const Art = preload("res://scripts/ui/menu_art.gd")
const UI = preload("res://scripts/ui/survival_theme.gd")
const City = preload("res://scripts/world/city_locations.gd")
signal location_selected(id: String)
const COLORS := {"unknown":Color("#aeb6bf"),"low":Color("#97c5a1"),"medium":Color("#e4bd76"),"high":Color("#d98279")}
var selected_id: String = ""
var hovered_id: String = ""
var map_texture: Texture2D
var expedition_id := ""
var expedition_phase := ""
var expedition_progress := -1.0

func _ready() -> void:
	map_texture = Art.texture(Art.MAP)
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = true
	resized.connect(queue_redraw)
	mouse_exited.connect(_clear_hover)
	queue_redraw()

func image_rect() -> Rect2:
	var image_size := Vector2(float(Data.DATA["map"]["width"]),float(Data.DATA["map"]["height"]))
	var scale_factor := minf(size.x/image_size.x,size.y/image_size.y)
	var fitted := image_size*scale_factor
	return Rect2((size-fitted)*0.5,fitted)

static func normalized_polygon(loc: Dictionary) -> PackedVector2Array:
	var polygon := PackedVector2Array()
	for p in loc["silhouette"]:
		polygon.append(Vector2(float(p[0]),float(p[1])))
	return polygon

static func hit_at_normalized(at: Vector2) -> String:
	# If areas overlap, the smaller authored zone wins over a district.
	var best := ""
	var best_area := INF
	for loc in Data.locations():
		var poly := normalized_polygon(loc)
		if not Geometry2D.is_point_in_polygon(at,poly): continue
		var area := 0.0
		for i in range(poly.size()):
			area += poly[i].cross(poly[(i+1)%poly.size()])
		area = absf(area)
		if area < best_area:
			best_area = area
			best = str(loc["id"])
	return best

func hit_at(at: Vector2) -> String:
	var rect := image_rect()
	if rect.size.x <= 0.0 or rect.size.y <= 0.0 or not rect.has_point(at): return ""
	return hit_at_normalized((at-rect.position)/rect.size)

func set_selected(id: String) -> void:
	if not id.is_empty() and Data.find(id).is_empty(): return
	selected_id = id
	queue_redraw()

func set_expedition(id: String,phase: String,progress: float) -> void:
	if expedition_id==id and expedition_phase==phase and is_equal_approx(expedition_progress,progress): return
	expedition_id = id
	expedition_phase = phase
	expedition_progress = progress
	queue_redraw()

func _clear_hover() -> void:
	hovered_id = ""
	mouse_default_cursor_shape = Control.CURSOR_ARROW
	queue_redraw()

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var next := hit_at(event.position)
		if hovered_id != next:
			hovered_id = next
			mouse_default_cursor_shape = Control.CURSOR_ARROW if next.is_empty() else Control.CURSOR_POINTING_HAND
			queue_redraw()
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var id := hit_at(event.position)
		if not id.is_empty():
			set_selected(id)
			location_selected.emit(id)
		accept_event()

func _draw() -> void:
	var rect := image_rect()
	draw_rect(Rect2(Vector2.ZERO,size),Color("#14191e"))
	if map_texture == null or rect.size.x <= 0.0 or rect.size.y <= 0.0: return
	draw_texture_rect(map_texture,rect,false)
	for loc in Data.locations():
		var id: String = loc["id"]
		var active := id == selected_id or id == hovered_id
		var color: Color = COLORS.get(loc["danger"],COLORS["unknown"])
		if loc["type"] == "shelter": color = Color("#82d9d3")
		var points := PackedVector2Array()
		for p in normalized_polygon(loc):
			points.append(rect.position+p*rect.size)
		if points.size() < 3: continue
		var fill := Color(color,0.28 if active else 0.075)
		draw_colored_polygon(points,fill)
		points.append(points[0])
		draw_polyline(points,Color(color,0.95 if active else 0.50),2.6 if active else 1.1,true)
	if not selected_id.is_empty() and selected_id != City.HOME:
		# Straight estimate, not an authored street path.
		var start := rect.position+City.center(City.HOME)*rect.size
		var finish := rect.position+City.center(selected_id)*rect.size
		draw_dashed_line(start,finish,Color("#d6e0e3c9"),2.0,7.0,true)
	if not expedition_id.is_empty() and not Data.find(expedition_id).is_empty():
		var start := rect.position+City.center(City.HOME)*rect.size
		var finish := rect.position+City.center(expedition_id)*rect.size
		draw_dashed_line(start,finish,UI.AMBER,2.4,8.0,true)
		var progress := clampf(expedition_progress,0.0,1.0)
		var marker := finish
		match expedition_phase:
			"preparing","awaiting_return": marker = start
			"outbound": marker = start.lerp(finish,progress)
			"returning": marker = finish.lerp(start,progress)
		draw_circle(marker,8.0,Color("#172026"))
		draw_circle(marker,5.0,UI.AMBER)
	var label_id := hovered_id if not hovered_id.is_empty() else selected_id
	var loc := Data.find(label_id)
	if loc.is_empty(): return
	var center := Vector2.ZERO
	for p in normalized_polygon(loc): center += p
	center /= float(loc["silhouette"].size())
	var title: String = loc["name"]
	var font := UI.font()
	var extent := font.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,20)
	var box_size := extent+Vector2(20,12)
	var position := rect.position+center*rect.size-box_size*0.5
	position.x = clampf(position.x,rect.position.x,maxf(rect.position.x,rect.end.x-box_size.x))
	position.y = clampf(position.y,rect.position.y,maxf(rect.position.y,rect.end.y-box_size.y))
	draw_rect(Rect2(position,box_size),Color("#182024ed"))
	draw_string(font,position+Vector2(10,6+font.get_ascent(20)),title,HORIZONTAL_ALIGNMENT_LEFT,-1,20,Color.WHITE)
