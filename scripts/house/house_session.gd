extends "res://scripts/core/preview_session.gd"
const Routes=preload("res://scripts/house/house_routes.gd")
const Sockets=preload("res://scripts/house/construction_sockets.gd")
const Fixtures=preload("res://scripts/house/authored_fixture_catalog.gd")
var fixture_points: Dictionary = {}
var build_sockets: Dictionary = {}
var manifest:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://assets/environment/house/house_manifest.json"))
var routes:=Routes.new()
var points:Dictionary={}
var positions3d:Dictionary={}
var travel3d:Dictionary={}
var object_points:Dictionary={}
var object_labels:Dictionary={}
var _point_serial:int=0

func setup(data:Dictionary)->bool:
	if not super.setup(data):return false
	home.shelter._objects.clear();home.shelter._rooms.clear()
	for room in ["room","living","kitchen","utility","hall_l1","bedroom1","bedroom2","bathroom","hall_l2","basement","basement_hall","attic","garage","shed","yard"]:
		home.shelter.add_room(room,10.0,.8,.55)
	routes.build(manifest.doors)
	for d in manifest.doors:
		var obj:=Obj.new();obj.id=d.id;obj.kind="door"
		var p:=Vector3(d.position[0],d.position[1],d.position[2]);var y:float=0
		for f in Routes.FLOORS:
			if absf(p.y-f)<absf(p.y-y):y=f
		p.y=y
		obj.room_id=routes.room_at(p);home.shelter.add_object(obj)
		var r:String=obj.room_id
		var a:=p-Vector3(.85,0,0)
		if str(d.label).contains("калитка"):a=Vector3(-15.7,0,2.4)
		if str(d.label).contains("Сарай"):a=Vector3(-30.5,.12,2.6)
		obj.room_id=routes.room_at(a)
		object_points[d.id]=a;object_labels[d.id]=d.label
	for i in range(manifest.lights.size()):
		var light:Dictionary=manifest.lights[i];var p:=Vector3(light.position[0],light.position[1],light.position[2]);var y:float=0
		for f in Routes.FLOORS:
			if f<=p.y+.01 and f>y:y=f
		if p.y<0:y=-2.9
		if absf(p.x)>13.0:y=0.0
		p.y=y
		var obj:=Obj.new();obj.id="lamp_"+str(i);obj.kind="lamp";obj.room_id=routes.room_at(p);obj.switched_on=true;obj.electric=true
		home.shelter.add_object(obj);object_labels[obj.id]="Свет · "+obj.room_id
		# No path target is put in the stairwell void.
		if obj.room_id.contains("hall"):p.x=7.7
		object_points[obj.id]=p
	home.shelter.grid_power=true
	points["exit"]=_home_exit_position()
	_configure_build_sockets()
	for i in range(profiles.size()):
		var id:String=profiles[i].id;positions3d[id]=Vector3(-10+i*.9,.02,.7)
		positions[id]=Vector2(positions3d[id].x,positions3d[id].z)
		home.actions.set_location(id,"living");group.ai.configure(id,true,true);_refresh(id)
	return true

func _routes(where:String)->Array:
	if where!="home":return super._routes(where)
	var result:Array=[]
	for id in points:
		var offer:=Offer.new();offer.id="preview:move:"+id;offer.target_id=id;offer.kind="move";offer.autonomous=false;offer.duration_minutes=1;offer.travel_minutes=45;result.append(offer)
	return result

func point(where:String,target:String)->Variant:
	if where!="home":return super.point(where,target)
	var p:Vector3
	if points.has(target):p=points[target]
	elif object_points.has(target):p=object_points[target]
	else:return null
	return Vector2(p.x,p.z)

func _home_exit_position() -> Vector3:
	# Inner yard approach to the authored street gate, on the supported floor.
	return Vector3(-15.7,0.02,2.4)

func expedition_blocker() -> String:
	return "" if points.has("exit") else "Не размечен выход из убежища."

func _actor_at_exit(id: String,where: String) -> bool:
	if where!="home": return super._actor_at_exit(id,where)
	return actor_zone(id)=="home" and positions3d.has(id) and positions3d[id].distance_to(_home_exit_position())<.32

func _home_entry_room() -> String:
	return routes.room_at(_home_exit_position())

func _arrive_home(id: String) -> void:
	var p := _home_exit_position()
	positions3d[id]=p
	positions[id]=Vector2(p.x,p.z)
	home.actions.set_location(id,_home_entry_room())

func _blocked_doors() -> Dictionary:
	var blocked: Dictionary = {}
	for d in manifest.doors:
		var obj = home.shelter.get_object(d.id)
		if obj!=null: blocked[d.id]=obj.barricaded
	return blocked

func apply_command(cmd: Dictionary,record: bool = true) -> bool:
	if cmd.get("kind")=="order":
		var actor:=str(cmd.get("actor",""))
		if group.get_state(actor)!=null and actor_zone(actor)=="home":_refresh(actor)
	if cmd.get("kind")=="depart":
		for member in cmd.get("members",[]):
			var id := str(member)
			if not positions3d.has(id) or routes.route(positions3d[id],_home_exit_position(),_blocked_doors()).is_empty():
				_log("Вылазка недоступна: выход заблокирован или нет маршрута.")
				return false
			_refresh(id)
	return super.apply_command(cmd,record)

func fixture_definitions() -> Dictionary:
	return Fixtures.entries(str(manifest.get("location_id","family_house")))

func _fixture_floor(bounds: AABB,_id: String = "") -> float:
	var center:=bounds.get_center()
	if absf(center.x)>13.0:return .02
	var best:float=0.0
	for floor_y in Routes.FLOORS:
		if absf(bounds.position.y-float(floor_y))<absf(bounds.position.y-best):best=float(floor_y)
	return best+.02

func fixture_approach(bounds: AABB,id: String = "") -> Variant:
	if not bounds.position.is_finite() or not bounds.size.is_finite() or bounds.size.length()<.05:return null
	var center:=bounds.get_center()
	var y:=_fixture_floor(bounds,id)
	var room:String=routes.room_at(Vector3(center.x,y,center.z))
	if home.shelter.room(room).is_empty():return null
	var candidates:Array[Vector3]=[
		Vector3(center.x,y,bounds.end.z+.60),
		Vector3(bounds.position.x-.60,y,center.z),
		Vector3(bounds.end.x+.60,y,center.z),
		Vector3(center.x,y,bounds.position.z-.60)]
	for p in candidates:
		if absf(p.z)>2.7 or routes.room_at(p)!=room:continue
		if not routes.route(_home_exit_position(),p).is_empty():return p
	return null

func bind_authored_fixture(id: String,approach: Vector3) -> bool:
	var definitions:=fixture_definitions()
	if not definitions.has(id) or not approach.is_finite():return false
	var def: Dictionary=definitions[id]
	# Keep the saved work approach while an existing order is in flight.
	if fixture_points.has(id):approach=fixture_points[id]
	var room:String=routes.room_at(approach)
	if home.shelter.room(room).is_empty() or routes.route(_home_exit_position(),approach).is_empty():return false
	var obj=home.shelter.get_object(id)
	if obj==null:
		obj=Obj.new()
		obj.id=id
		obj.kind=def["kind"]
		obj.room_id=room
		# The radio is a portable receiver, not an always-on mains appliance.
		if not home.shelter.add_object(obj):return false
	elif obj.kind!=def["kind"] or obj.room_id!=room:return false
	fixture_points[id]=approach
	object_points[id]=approach
	object_labels[id]=def["label"]
	return true

func _configure_build_sockets() -> void:
	build_sockets=Sockets.for_house(str(manifest.get("location_id","family_house")))
	var definitions: Dictionary = {}
	for slot in build_sockets:
		var socket: Dictionary = build_sockets[slot]
		var room: String = routes.room_at(socket["approach"])
		definitions[slot]={"room":room,"label":socket["label"],"allowed":socket["allowed"]}
	construction.configure_anchors(definitions)

func construction_blocker() -> String:
	return "" if not build_sockets.is_empty() else "Нет размеченных строительных мест."

func _build_reachable(id: String,slot: String) -> bool:
	if not build_sockets.has(slot) or not positions3d.has(id) or not inventory_access(id) or actor_zone(id)!="home" or id in pending_departure.get("members",[]): return false
	return not routes.route(positions3d[id],build_sockets[slot]["approach"],_blocked_doors()).is_empty()

func construction_view(actor: String) -> Array:
	var view: Array = construction.view()
	for entry in view: entry["reachable"]=_build_reachable(actor,str(entry["slot"]))
	return view

func build_command(actor: String,verb: String,slot: String,blueprint: String = "") -> bool:
	if verb!="cancel" and not _build_reachable(actor,slot): return false
	return super.build_command(actor,verb,slot,blueprint)

func _at_build_site(id: String,slot: String) -> bool:
	return actor_zone(id)=="home" and positions3d.has(id) and build_sockets.has(slot) and positions3d[id].distance_to(build_sockets[slot]["approach"])<.32

func home_objects() -> Dictionary:
	var result: Dictionary={}
	for id in object_points:
		var obj=home.shelter.get_object(id)
		if obj==null:continue
		var p: Vector3=object_points[id]
		result[id]=[obj.kind,str(object_labels.get(id,id)),Vector2(p.x,p.z)]
	for slot in construction.sites:
		if not build_sockets.has(slot):continue
		var site: Dictionary=construction.sites[slot]
		var definition:=BuildCatalog.entry(site["blueprint"])
		var p: Vector3=build_sockets[slot]["position"]
		result[slot]=[definition["kind"] if site["complete"] else "construction",str(definition["title"]),Vector2(p.x,p.z)]
	return result

func _sync_build_targets() -> void:
	for slot in build_sockets:
		object_points.erase(slot)
		object_labels.erase(slot)
		if not construction.sites.has(slot): continue
		var site: Dictionary = construction.sites[slot]
		object_points[slot]=build_sockets[slot]["approach"]
		object_labels[slot]=str(BuildCatalog.entry(site["blueprint"]).get("title",slot))+("" if site["complete"] else " · стройка")

func storage_access(id: String) -> bool:
	if not inventory_access(id) or actor_zone(id)!="home" or not positions3d.has(id): return false
	if id in pending_departure.get("members",[]): return false
	var at: Vector3 = positions3d[id]
	for target in object_points:
		var obj = home.shelter.get_object(target)
		if obj==null or obj.kind!="storage" or not obj.usable(): continue
		var point3d: Vector3 = object_points[target]
		if absf(at.y-point3d.y)<=.4 and routes.room_at(at)==obj.room_id and at.distance_to(point3d)<=1.5: return true
	return false

func inventory_peers(id: String) -> Array:
	if actor_zone(id)!="home": return super.inventory_peers(id)
	var result: Array = []
	if not inventory_access(id) or not positions3d.has(id): return result
	var at: Vector3 = positions3d[id]
	for p in profiles:
		var other := str(p["id"])
		if other==id or not inventory_access(other) or actor_zone(other)!="home" or not positions3d.has(other): continue
		var other_at: Vector3 = positions3d[other]
		if absf(at.y-other_at.y)<=.4 and routes.room_at(at)==routes.room_at(other_at) and at.distance_to(other_at)<=1.5:
			result.append({"id":other,"name":str(p["first_name"])})
	return result

func guard_supported() -> bool:
	# The preview combat/window geometry has no physical equivalent here yet.
	return false

func _council_center() -> Vector3:
	return Vector3(-8.1,.02,.65)

func _council_target(actor: String) -> String:
	var index:=0
	for p in profiles:
		if p["id"]==actor:break
		index+=1
	var center:=_council_center()
	var target:="council_"+actor
	points[target]=center+Vector3((index%4-1.5)*.62,0,float(index/4)*.50)
	return target

func _same_room_near(a: String,b: String,distance: float) -> bool:
	if not positions3d.has(a) or not positions3d.has(b):return false
	var x:Vector3=positions3d[a]
	var y:Vector3=positions3d[b]
	return absf(x.y-y.y)<=.4 and routes.room_at(x)==routes.room_at(y) and x.distance_to(y)<=distance

func _social_near(a: String,b: String) -> bool:
	if not super._social_near(a,b):return false
	return actor_zone(a)!="home" or _same_room_near(a,b,1.5)

func _council_near(a: String,b: String) -> bool:
	return _same_room_near(a,b,3.5)

func _refresh(id:String)->void:
	if actor_zone(id)!="home":super._refresh(id);return
	if group.get_state(id)==null or not group.get_state(id).is_alive():return
	_sync_build_targets()
	var known:Dictionary={}
	var blocked:=_blocked_doors()
	for target in object_points:
		if home.shelter.get_object(target)==null:continue
		var path: Array=routes.route(positions3d[id],object_points[target],blocked) if positions3d.has(id) else []
		var length:=0.0
		if not path.is_empty():
			var prior:Vector3=positions3d[id]
			for step in path:
				var next:Vector3=step["position"]
				length+=prior.distance_to(next)
				prior=next
		known[target]={"travel":maxi(1,ceili(length/1.2)),"reachable":not path.is_empty()}
	home.actions.set_access(id,known)
	var offers:Array=home.actions.offers_for(id);offers.append_array(_routes("home"));offers.append_array(_personal_offers(id))
	offers.append_array(_social_offers(id))
	var gathering:Array=_council_offers(id)
	for offer in gathering:
		if offer.id=="home:council:gather":
			offer.reachable=positions3d.has(id) and not routes.route(positions3d[id],points[offer.target_id],blocked).is_empty()
			offer.travel_minutes=45
	offers.append_array(gathering)
	for offer in _build_offers(id):
		offer.reachable=_build_reachable(id,offer.target_id)
		offer.travel_minutes=45
		offers.append(offer)
	group.ai.set_offers(id,offers)

func request_move(id:String,p:Vector3,append:bool)->bool:
	if not p.is_finite() or not positions3d.has(id):return false
	_point_serial+=1
	var target:String="walk_"+str(_point_serial);points[target]=p;_refresh(id)
	return apply_command({"kind":"order","actor":id,"action":"preview:move:"+target,"append":append})

func _travel(id:String,token:String,target:String)->void:
	if actor_zone(id)!="home" or target=="personal:self":super._travel(id,token,target);return
	var p:Vector3
	if points.has(target):p=points[target]
	elif build_sockets.has(target) and construction.sites.has(target):p=build_sockets[target]["approach"]
	elif object_points.has(target):p=object_points[target]
	else:group.ai.report_arrival(id,token,false);return
	var path:Array=routes.route(positions3d[id],p,_blocked_doors())
	if path.is_empty():group.ai.report_arrival(id,token,false);return
	travel3d[id]={"token":token,"target":target,"point":p,"path":path,"issued":false}

func _finished(id:String,token:String,action:String,reason:String)->void:
	super._finished(id,token,action,reason)
	if travel3d.get(id,{}).get("token")==token:travel3d.erase(id)

func report_physical_arrival(id:String,success:bool)->void:
	if not travel3d.has(id):return
	var d:Dictionary=travel3d[id];travel3d.erase(id)
	success=success and positions3d[id].distance_to(d.point)<.32
	if success:
		home.actions.set_location(id,routes.room_at(positions3d[id]))
	group.ai.report_arrival(id,d.token,success)

func _result(id:String,token:String,action:String)->void:
	if action.begins_with("preview:move:"):
		var target:String=action.trim_prefix("preview:move:")
		group.ai.report_result(id,token,points.has(target) and positions3d[id].distance_to(points[target])<.32,"position_changed")
	else:super._result(id,token,action)

func _tick(minute:int)->void:
	# Base session still owns needs, AI, events and duties; no grid destinations are created.
	super._tick(minute)

func save_data()->Dictionary:
	var data:=super.save_data();data.house="family_house"
	data["house_state"]={"positions":positions3d.duplicate(),"points":points.duplicate(),"travel":travel3d.duplicate(true),"serial":_point_serial,"fixtures":fixture_points.duplicate()}
	return data

func restore(data:Dictionary)->bool:
	if not super.restore(data):return false
	if data.has("state"):
		var h=data.get("house_state")
		if not h is Dictionary or not h.get("positions") is Dictionary or not h.get("points") is Dictionary or not h.get("travel") is Dictionary:return false
		for p in profiles:
			if not h.positions.get(p.id) is Vector3 or not h.positions[p.id].is_finite():return false
		for key in h.points:
			if not h.points[key] is Vector3 or not h.points[key].is_finite():return false
		if typeof(h.get("serial",0))!=TYPE_INT or h.get("serial",0)<0:return false
		for id in h.travel:
			var d=h.travel[id]
			if not positions3d.has(id) or not d is Dictionary or not d.get("point") is Vector3 or not d["point"].is_finite() or not d.get("path") is Array:return false
			if not d.get("token") is String or not d.get("target") is String or not d.get("issued") is bool or d["path"].is_empty():return false
			var active:Dictionary=group.ai.snapshot(id).get("active",{})
			if actor_zone(id)!="home" or active.get("phase")!="travel" or active.get("token")!=d["token"] or active.get("target_id")!=d["target"]:return false
			for step in d["path"]:
				if not step is Dictionary or not step.get("position") is Vector3 or not step["position"].is_finite():return false
				for key in ["climb","hatch"]:
					if step.has(key) and not step[key] is bool:return false
				if step.has("door") and not step["door"] is String:return false
			if not d["path"].back()["position"].is_equal_approx(d["point"]):return false
		positions3d=h.positions.duplicate();points=h.points.duplicate();travel3d=h.travel.duplicate(true);_point_serial=int(h.get("serial",0))
		points["exit"]=_home_exit_position()
		var saved_fixtures = h.get("fixtures",{})
		if not saved_fixtures is Dictionary:return false
		for id in saved_fixtures:
			if not saved_fixtures[id] is Vector3 or not bind_authored_fixture(str(id),saved_fixtures[id]):return false
		for id in travel3d:travel3d[id].issued=false
		_sync_build_targets()
		for p in profiles:_refresh(p.id)
	return true
