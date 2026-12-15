extends Control
func _ready()->void:
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)

func _draw()->void:
	var cut := minf(18.0,size.x*.045)
	var points:=PackedVector2Array([Vector2(0,size.y),Vector2(0,size.y*.40),Vector2(cut,0),Vector2(size.x-cut,0),Vector2(size.x,size.y*.40),size])
	draw_colored_polygon(points,Color("#1c282e"))
	points.append(points[0])
	draw_polyline(points,Color("#52636b"),1.2,true)
	draw_line(Vector2(cut+3,2),Vector2(size.x-cut-3,2),Color("#cfa36b"),1,true)
