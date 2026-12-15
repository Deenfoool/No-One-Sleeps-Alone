extends Node3D
## Binds scene furniture by actual imported mesh bounds; builds small missing portable props.
var picks: Dictionary = {}
var bound: Dictionary = {}

static func mesh_bounds(node: Node3D) -> AABB:
	var meshes: Array[Node] = node.find_children("*","MeshInstance3D",true,false)
	if node is MeshInstance3D: meshes.push_front(node)
	var result := AABB()
	var found := false
	for child in meshes:
		var mesh := child as MeshInstance3D
		if mesh.mesh==null:continue
		var b: AABB=mesh.global_transform*mesh.get_aabb()
		if not b.position.is_finite() or not b.size.is_finite() or b.size.length()<.025:continue
		result=b if not found else result.merge(b)
		found=true
	return result

func build(session,lookup: Dictionary) -> void:
	var definitions: Dictionary=session.fixture_definitions()
	for id in definitions:
		var def: Dictionary=definitions[id]
		var node: Node3D=lookup.get(def["source"]) as Node3D
		if node==null:continue
		var bounds := mesh_bounds(node)
		if bounds.size.length()<.05:continue
		var approach = session.fixture_approach(bounds,str(id))
		if approach==null:continue
		if not session.bind_authored_fixture(str(id),approach):continue
		var center:=bounds.get_center()
		if def.has("prop"):
			center=Vector3(center.x+float(def["offset"]),bounds.end.y+.08,center.z)
			_portable(str(id),str(def["prop"]),center)
		picks[id]=center
		bound[id]=bounds
	for profile in session.profiles:session._refresh(str(profile["id"]))

func _box(parent: Node3D,at: Vector3,size: Vector3,color: Color) -> void:
	var mesh:=BoxMesh.new()
	mesh.size=size
	var m:=StandardMaterial3D.new()
	m.albedo_color=color
	m.roughness=.86
	var instance:=MeshInstance3D.new()
	instance.mesh=mesh
	instance.material_override=m
	parent.add_child(instance)
	instance.position=at

func _portable(id: String,kind: String,at: Vector3) -> void:
	var prop:=Node3D.new()
	prop.name=id
	add_child(prop)
	prop.global_position=at
	if kind=="radio":
		_box(prop,Vector3.ZERO,Vector3(.32,.16,.13),Color("#565e50"))
		_box(prop,Vector3(-.07,0,.071),Vector3(.14,.11,.015),Color("#252c2b"))
		for i in range(4):_box(prop,Vector3(-.12+i*.027,0,.082),Vector3(.009,.09,.009),Color("#858b75"))
		_box(prop,Vector3(.07,.035,.075),Vector3(.10,.035,.014),Color("#c6b57d"))
		_box(prop,Vector3(.13,.21,-.04),Vector3(.012,.28,.012),Color("#999e94"))
	else:
		_box(prop,Vector3.ZERO,Vector3(.27,.16,.20),Color("#a8aba0"))
		_box(prop,Vector3(0,.085,0),Vector3(.08,.02,.025),Color("#a04d48"))
		_box(prop,Vector3(0,.085,0),Vector3(.025,.02,.08),Color("#a04d48"))
		_box(prop,Vector3(0,.02,.109),Vector3(.08,.025,.02),Color("#5b605b"))

func pick(camera: Camera3D,at: Vector2,extra: Dictionary={}) -> String:
	var candidates:=picks.duplicate()
	candidates.merge(extra,true)
	var best:=34.0
	var nearest:=""
	for id in candidates:
		var point: Vector3=candidates[id]
		if camera.is_position_behind(point):continue
		var distance:=camera.unproject_position(point).distance_to(at)
		if distance<best:
			best=distance
			nearest=str(id)
	return nearest
