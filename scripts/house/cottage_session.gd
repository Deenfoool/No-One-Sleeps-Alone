extends "res://scripts/house/house_session.gd"
const CottageRoutes=preload("res://scripts/house/cottage_routes.gd")
const CottageLighting=preload("res://scripts/house/cottage_lighting.gd")
const FIXTURES={
	"cottage_cooker":{"kind":"stove","label":"Кухня · приготовить еду","point":Vector3(-5.10,.60,-2.35),"face":PI/2},
	"cottage_fridge":{"kind":"storage","label":"Холодильник · продукты","point":Vector3(-7.12,.60,-1.7),"face":PI},
	"cottage_heater":{"kind":"heater","label":"Дровяная печь","point":Vector3(.80,.60,-1.85),"face":PI/2},
	"cottage_bed_left":{"kind":"bed","label":"Левая кровать","point":Vector3(3.55,.60,-1.0),"face":-PI/2,"sleep":Vector3(2.83,1.12,-1.50),"seat":Vector3(3.12,.60,-1.10),"side_yaw":PI/2},
	"cottage_bed_right":{"kind":"bed","label":"Правая кровать","point":Vector3(4.45,.60,-1.0),"face":PI/2,"sleep":Vector3(5.17,1.12,-1.50),"seat":Vector3(4.88,.60,-1.10),"side_yaw":-PI/2},
	"cottage_sofa":{"kind":"chair","label":"Гостиная · отдых","point":Vector3(-2.4,.60,-.65),"face":0.0,"seat":Vector3(-2.4,.60,-1.7)}
}
var point_modes:Dictionary={}
var presentation_states:Dictionary={}
func _init()->void:
	manifest=JSON.parse_string(FileAccess.get_file_as_string("res://assets/environment/cottage/cottage_manifest.json"))
	routes=CottageRoutes.new()

func setup(data:Dictionary)->bool:
	if not super.setup(data):return false
	home.shelter._objects.clear();home.shelter._rooms.clear();object_points.clear();object_labels.clear()
	for room in ["porch","kitchen","living","bedroom","bathroom","cellar","attic","outside","room"]:home.shelter.add_room(room,10,.8,.55)
	_sync_structural_objects()
	for id in FIXTURES:
		var f:Dictionary=FIXTURES[id];var obj:=Obj.new();obj.id=id;obj.kind=f.kind;obj.room_id=routes.room_at(f.point)
		home.shelter.add_object(obj);object_points[id]=f.point;object_labels[id]=f.label
	_register_lights()
	_configure_build_sockets()
	for i in range(profiles.size()):
		var id:String=profiles[i].id;positions3d[id]=Vector3(-3.3+i*.65,.62,.5);positions[id]=Vector2(positions3d[id].x,.5)
		home.actions.set_location(id,"living");_refresh(id)
	return true

func _fixture_floor(bounds: AABB,id: String = "") -> float:
	if id=="cottage_pantry":return -1.64
	if not id.is_empty():return .60
	var best:=.60
	for y in [-1.64,.60,3.435]:
		if absf(bounds.position.y-y)<absf(bounds.position.y-best):best=y
	return best

func structural_kind(id: String) -> String:
	if id.begins_with("Partition_") or id in ["Entrance_Left_Door","Cellar_Hatch","Attic_Hatch"]:return "door"
	if id.begins_with("Window_") and id.ends_with("_Наружная_Leaf_0"):return "window"
	return ""

func _sync_structural_objects() -> void:
	for d in manifest.doors:
		var id:=str(d.id)
		var kind:=structural_kind(id)
		if kind.is_empty():
			# Imported cupboard/oven/fridge leaves are animated props, not exterior openings.
			home.shelter._objects.erase(id)
			home.shelter._burn.erase(id)
			object_points.erase(id)
			object_labels.erase(id)
			continue
		var p:=Vector3(d.position[0],.60,d.position[2])
		if kind=="window":p.z=.5
		else:p.x-=.4
		var room:String=routes.room_at(p)
		var obj=home.shelter.get_object(id)
		if obj==null:
			obj=Obj.new();obj.id=id;obj.kind=kind;obj.room_id=room
			home.shelter.add_object(obj)
		else:
			obj.kind=kind;obj.room_id=room
		object_points[id]=p
		object_labels[id]="Окно · "+id.split("_")[1] if kind=="window" else str(d.label)

func _register_lights() -> void:
	for i in range(CottageLighting.FIXTURES.size()):
		var id: String="cottage_light_"+str(i)
		var center:Vector3=CottageLighting.FIXTURES[i][0]
		var p:=Vector3(center.x,-1.64 if i==5 else (3.435 if i==6 else .60),.5)
		var room:String=routes.room_at(p)
		var obj=home.shelter.get_object(id)
		if obj==null:
			obj=Obj.new();obj.id=id;obj.kind="lamp";obj.room_id=room
			obj.electric=true;obj.switched_on=true
			home.shelter.add_object(obj)
		object_points[id]=p
		object_labels[id]="Свет · "+str(["Прихожая","Кухня","Гостиная","Спальня","Санузел","Погреб","Чердак"][i])

func _council_center() -> Vector3:
	return Vector3(-2.2,.60,.65)

func _home_exit_position() -> Vector3:
	# Indoor threshold in the clear porch corridor. Road travel begins here.
	return Vector3(-9.1,.60,.5)

func request_move_mode(id:String,p:Vector3,append:bool,mode:String)->bool:
	if mode not in ["walk","run","crouch"]:return false
	var target:String="walk_"+str(_point_serial+1);point_modes[target]=mode
	var ok:bool=request_move(id,p,append)
	if not ok:point_modes.erase(target)
	return ok

func _routes(where:String)->Array:
	var offers:Array=super._routes(where)
	for offer in offers:
		if point_modes.get(offer.target_id,"walk")=="run":offer.activity="run"
	return offers

func _refresh(id:String)->void:
	super._refresh(id)
	if home.actions==null or group.get_state(id)==null:return
	var offers:Array=group.ai.available_offers(id)
	for offer in offers:
		if offer.id=="cottage_heater|switch_on|0":offer.duration_minutes=6
	group.ai.set_offers(id,offers)

func _travel(id:String,token:String,target:String)->void:
	super._travel(id,token,target)
	if travel3d.has(id):
		for p in travel3d[id].path:p["mode"]=point_modes.get(target,"walk")

func save_data()->Dictionary:
	var d:Dictionary=super.save_data();d.house="village_cottage";d.house_state["point_modes"]=point_modes.duplicate();d.house_state["presentation"]=presentation_states.duplicate(true);return d

func restore(data:Dictionary)->bool:
	var house_data:Variant=data.get("house_state",{})
	if not house_data is Dictionary:return false
	var modes:Variant=house_data.get("point_modes",{})
	if not modes is Dictionary:return false
	for key in modes:
		if not key is String or modes[key] not in ["walk","run","crouch"]:return false
	point_modes=modes.duplicate()
	var saved:Variant=house_data.get("presentation",{})
	if not saved is Dictionary:return false
	for id in saved:
		var p:Variant=saved[id]
		if not id is String or not p is Dictionary:return false
		if p.is_empty():continue
		if p.get("phase") not in ["enter","lie","hold","exit","stand"] or p.get("kind") not in ["bed","cook","fuel"]:return false
		for key in ["elapsed","cycle","start_yaw","yaw","clip_time"]:
			if not p.get(key) is float or not is_finite(p[key]):return false
		for key in ["origin","offset"]:
			if not p.get(key) is Vector3 or not p[key].is_finite():return false
		if not p.get("plan") is Dictionary or not p.plan.get("token") is String or p.plan.get("kind")!=p.kind:return false
		var required:Array=["seat","bed"] if p.kind=="bed" else ["pot"] if p.kind=="cook" else ["wood"]
		for key in required:
			if not p.plan.get(key) is Vector3 or not p.plan[key].is_finite():return false
		if p.kind=="bed" and (not p.plan.get("side_yaw") is float or not is_finite(p.plan.side_yaw)):return false
		if p.get("clip") not in ["sleep","rest","sit_enter","sit_exit","idle","kneel"] or p.elapsed<0 or p.cycle<0 or p.clip_time<0:return false
	if not super.restore(data):return false
	_sync_structural_objects()
	_register_lights()
	for p in profiles:_refresh(str(p.id))
	for id in saved:
		if not positions3d.has(id):return false
	presentation_states=saved.duplicate(true)
	return true

func _defense_tick(minute:int)->void:
	# The old preview window/2D attack entry does not belong to this authored house.
	defense.site.site.combat.current_minute=minute
