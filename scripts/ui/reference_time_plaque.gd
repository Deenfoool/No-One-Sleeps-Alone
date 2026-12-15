extends Control
func _ready()->void:mouse_filter=Control.MOUSE_FILTER_IGNORE;resized.connect(queue_redraw)
func _draw()->void:
	var points:=PackedVector2Array([Vector2(0,size.y),Vector2(0,size.y*.65),Vector2(24,0),Vector2(size.x-24,0),Vector2(size.x,size.y*.65),size])
	draw_colored_polygon(points,Color("1e292f"));points.append(points[0]);draw_polyline(points,Color("53666e"),1.5,true)
	draw_line(Vector2(24,3),Vector2(size.x-24,3),Color("cfa36b"),1,true)
	for x in [18.0,size.x-18]:draw_circle(Vector2(x,size.y-10),2,Color("0d100d"));draw_circle(Vector2(x-.5,size.y-10.5),.7,Color("81765b"))
