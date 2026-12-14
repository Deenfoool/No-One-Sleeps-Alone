extends "res://scripts/house/house_routes.gd"
## The clear front corridor is authored at Blender Y=-0.5. Furniture stays behind it.
const ROOMS=["porch","kitchen","living","bedroom","bathroom"]
const CUTS=[-10.0,-7.8,-4.2,2.2,5.8,8.0]
func room_at(p:Vector3)->String:
	if p.y<-.3:return "cellar"
	if p.y>2.7:return "attic"
	for i in range(ROOMS.size()):
		if p.x>=CUTS[i] and p.x<=CUTS[i+1]:return ROOMS[i]
	return "outside"

func build(doors:Array)->void:
	nodes.clear();links.clear();room_nodes.clear();door_rooms.clear()
	for i in range(4):
		var x:float=CUTS[i+1];var id:String="Partition_"+str(i+1)+"_Door"
		add(id+"a",Vector3(x-.4,.60,.5),ROOMS[i]);add(id+"b",Vector3(x+.4,.60,.5),ROOMS[i+1])
		connect_nodes(id+"a",id+"b",id);door_rooms[id]=[ROOMS[i],ROOMS[i+1]]
	for room in ROOMS:
		var ns:Array=room_nodes.get(room,[])
		for i in range(ns.size()-1):connect_nodes(ns[i],ns[i+1])

func route(from:Vector3,target:Vector3,blocked:Dictionary={})->Array:
	if not from.is_finite() or not target.is_finite():return []
	var start:=room_at(from)
	var end:=room_at(target)
	var path:Array=[]
	if end in LEVELS:
		var limits:Vector2=LEVELS[end].bounds
		if target.x<limits.x or target.x>limits.y:return []
	# Reissuing an order mid-ladder must first reach a supported landing.
	for name in LEVELS:
		var link:Dictionary=LEVELS[name]
		if absf(from.x-link.inner.x)>.25 or from.z>-.12:continue
		if from.y<=minf(link.inner.y,link.outer.y)+.015 or from.y>=maxf(link.inner.y,link.outer.y)-.015:continue
		if blocked.get(link.id,false):return []
		from=link.outer if end==name else link.inner
		path.append(_cross(from,link.id))
		start=room_at(from)
		break
	if start==end and start in LEVELS:
		return path+[{"position":Vector3(from.x,target.y,.5)},{"position":target}]
	if start in LEVELS:
		var level:Dictionary=LEVELS[start]
		if blocked.get(level.id,false):return []
		path.append({"position":Vector3(from.x,level.outer.y,.5)})
		path.append({"position":Vector3(level.outer.x,level.outer.y,.5)})
		path.append({"position":level.outer,"door":level.id})
		path.append(_cross(level.inner,level.id))
		from=level.inner
	var middle:=_main_route(from,LEVELS[end].inner if end in LEVELS else target,blocked)
	if middle.is_empty():return []
	path.append_array(middle)
	if end in LEVELS:
		var level:Dictionary=LEVELS[end]
		if blocked.get(level.id,false):return []
		path[-1]["door"]=level.id
		path.append(_cross(level.outer,level.id))
		path.append({"position":Vector3(level.outer.x,level.outer.y,.5)})
		path.append({"position":target})
	return path

const LEVELS={
	"cellar":{"id":"Cellar_Hatch","inner":Vector3(-6.225,.61,-1.08),"outer":Vector3(-6.225,-1.64,-.35),"bounds":Vector2(-7.39,-4.91)},
	"attic":{"id":"Attic_Hatch","inner":Vector3(-.9,.61,-.48),"outer":Vector3(-.9,3.435,-.52),"bounds":Vector2(-3.6,4.0)}
}
func _cross(p:Vector3,id:String)->Dictionary:
	return {"position":p,"door":id,"climb":true,"hatch":true}

func _main_route(from:Vector3,target:Vector3,blocked:Dictionary)->Array:
	var a:int=ROOMS.find(room_at(from));var b:int=ROOMS.find(room_at(target))
	if a<0 or b<0 or target.x<CUTS[0]+.25 or target.x>CUTS[-1]-.25:return []
	# Deep-room targets must be explicit furniture markers; no walking into the back wall.
	var result:Array=[{"position":Vector3(from.x,.60,.5)}]
	var step:int=1 if b>a else -1
	while a!=b:
		var boundary:int=a+1 if step>0 else a
		var id:String="Partition_"+str(boundary)+"_Door"
		if blocked.get(id,false):return []
		var x:float=CUTS[boundary]
		result.append({"position":Vector3(x-step*.4,.60,.5)})
		result.append({"position":Vector3(x+step*.4,.60,.5),"door":id})
		a+=step
	result.append({"position":Vector3(target.x,.60,.5)})
	result.append({"position":target})
	return result
