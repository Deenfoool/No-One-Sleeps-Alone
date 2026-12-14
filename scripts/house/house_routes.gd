extends RefCounted
## Authored walkable portals follow this particular Blender house, not a 2D preview grid.
const FLOORS := [-2.9,0.0,3.3,6.6]
var nodes: Dictionary = {}
var links: Dictionary = {}
var room_nodes: Dictionary = {}
var door_rooms: Dictionary = {}

func add(id: String, p: Vector3, room: String) -> void:
	nodes[id] = {"position":p,"room":room}
	links[id] = []
	if not room_nodes.has(room): room_nodes[room] = []
	room_nodes[room].append(id)

func connect_nodes(a: String,b: String,door: String = "",climb: bool = false) -> void:
	links[a].append({"to":b,"door":door,"climb":climb})
	links[b].append({"to":a,"door":door,"climb":climb})

func room_at(p: Vector3) -> String:
	if p.x < -13.0:
		return "shed" if p.x < -28 and p.z < 2.0 and p.z > -2.0 else "yard"
	if p.x > 13: return "garage"
	var floor_id: int = 0
	for i in range(FLOORS.size()):
		if absf(p.y-FLOORS[i]) < absf(p.y-FLOORS[floor_id]): floor_id = i
	if floor_id == 3: return "attic"
	if floor_id == 0: return "basement_hall" if p.x > 7.2 else "basement"
	if floor_id == 1:
		if p.x < -2.5: return "living"
		if p.x < 4: return "kitchen"
		if p.x < 7.2: return "utility"
		return "hall_l1"
	if p.x < 1.0: return "bedroom1"
	if p.x < 7.2: return "bedroom2"
	return "hall_l2"

func build(doors: Array) -> void:
	nodes.clear();links.clear();room_nodes.clear();door_rooms.clear()
	for d in doors:
		var p := Vector3(d.position[0],d.position[1],d.position[2])
		var id: String = d.id
		if str(d.label).contains("рольставня"): continue # Vehicle gate is not a pedestrian route.
		var a := p-Vector3(.60,0,0)
		var b := p+Vector3(.60,0,0)
		if str(d.label).contains("калитка"):
			a = Vector3(-15.7,0,2.50); b = Vector3(-15.7,0,3.85)
		elif str(d.label).contains("Сарай"):
			a = Vector3(-30.5,.12,2.60);b = Vector3(-30.5,.12,1.35)
		else:
			# Door slab center is one metre above the authored floor in the manifest.
			var y: float = FLOORS[0]
			for f in FLOORS:
				if absf(p.y-f) < absf(p.y-y): y=f
			a.y=y;b.y=y
		var ra := room_at(a);var rb := room_at(b)
		add(id+"_a",a,ra);add(id+"_b",b,rb)
		connect_nodes(id+"_a",id+"_b",id)
		door_rooms[id]=[ra,rb]
	for data in [["b1","basement_hall",-2.9,2.9,"hall_l1"],["l1","hall_l1",0.0,3.3,"hall_l2"]]:
		var prefix: String = data[0];var z: float = data[2];var rise: float=data[3]
		var pts := [Vector3(7.7,z,1.925),Vector3(8.1,z,1.925),Vector3(11.9,z+rise/2,1.925),Vector3(12.25,z+rise/2,1.925),Vector3(12.25,z+rise/2,.125),Vector3(11.9,z+rise/2,.125),Vector3(8.1,z+rise,.125),Vector3(7.7,z+rise,.125)]
		for i in range(pts.size()):
			add(prefix+str(i),pts[i],str(data[1]) if i==0 else str(data[4]) if i==pts.size()-1 else "transit_"+prefix)
			if i>0:connect_nodes(prefix+str(i-1),prefix+str(i))
	add("ladder_bottom",Vector3(7.95,3.3,-1.55),"hall_l2")
	add("ladder_top",Vector3(7.95,6.65,-1.55),"transit_ladder")
	add("ladder_exit",Vector3(8.75,6.65,-1.55),"attic")
	connect_nodes("ladder_bottom","ladder_top","",true)
	connect_nodes("ladder_top","ladder_exit","",true)
	# Within each rectangular room the portals are mutually visible. Hall paths use a safe spine.
	for room in room_nodes.keys():
		if str(room).begins_with("transit_"):continue
		var ns: Array=room_nodes[room].duplicate()
		for i in range(ns.size()):
			for j in range(i+1,ns.size()):
				if str(room).contains("hall"):
					var p: Vector3=nodes[ns[i]].position;var q: Vector3=nodes[ns[j]].position
					var mid1: String="spine_"+ns[i]+ns[j];var mid2:=mid1+"b"
					add(mid1,Vector3(7.7,p.y,p.z),"transit_spine");add(mid2,Vector3(7.7,q.y,q.z),"transit_spine")
					connect_nodes(ns[i],mid1);connect_nodes(mid1,mid2);connect_nodes(mid2,ns[j])
				else:connect_nodes(ns[i],ns[j])

func route(from: Vector3,target: Vector3,blocked: Dictionary = {}) -> Array:
	if not from.is_finite() or not target.is_finite():return []
	var start_room:=room_at(from);var end_room:=room_at(target)
	if start_room==end_room:
		if start_room.contains("hall"):return [{"position":Vector3(7.7,from.y,from.z)},{"position":Vector3(7.7,target.y,target.z)},{"position":target}]
		return [{"position":target}]
	if not room_nodes.has(start_room) or not room_nodes.has(end_room):return []
	var dist: Dictionary={};var previous:Dictionary={};var open:Array=[]
	for id in room_nodes[start_room]:dist[id]=from.distance_to(nodes[id].position);open.append(id)
	var goal: String="";var best:float=INF
	while not open.is_empty():
		open.sort_custom(func(a,b):return float(dist[a])<float(dist[b]))
		var id: String=open.pop_front()
		if float(dist[id])>best:continue
		if nodes[id].room==end_room:
			var total:float=float(dist[id])+target.distance_to(nodes[id].position)
			if total<best:best=total;goal=id
		for edge in links[id]:
			if not str(edge.door).is_empty() and blocked.get(edge.door,false):continue
			var next: String=edge.to
			var cost:float=float(dist[id])+nodes[id].position.distance_to(nodes[next].position)
			if cost<float(dist.get(next,INF)):
				dist[next]=cost;previous[next]={"from":id,"door":edge.door,"climb":edge.climb};open.append(next)
	if goal.is_empty():return []
	var result:Array=[];var cursor:=goal
	while previous.has(cursor):
		var edge:Dictionary=previous[cursor]
		result.push_front({"position":nodes[cursor].position,"door":edge.door,"climb":edge.climb})
		cursor=edge.from
	result.push_front({"position":nodes[cursor].position})
	result.append({"position":target})
	return result
