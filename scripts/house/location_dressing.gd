extends RefCounted
## Pure scene presentation. Authored simulation coordinates and picking remain unchanged.
const Surface = preload("res://scripts/house/weathered_surface.gdshader")
const City = preload("res://scripts/world/city_locations.gd")
const Data = preload("res://scripts/ui/city_map_data.gd")
const THEMES := {
	"supermarket":["#77776d","#66665b","#a9a38d"],
	"hospital":["#667978","#81918a","#b5c2b9"],
	"warehouse":["#6b6b66","#695c50","#8b7662"],
	"garage":["#626568","#515b60","#7e8991"],
	"gas_station":["#767775","#5c6869","#829394"],
	"residential":["#897a68","#756b5a","#a59881"],
	"school":["#8b8068","#686f62","#a7ae91"],
	"police":["#696e72","#59636c","#8694a0"],
	"military":["#6a7068","#626b55","#89947c"]
}
var root: Node3D
var materials: Dictionary = {}
var rng := RandomNumberGenerator.new()

static func category(id: String) -> String:
	if id==City.SHOP_RUNTIME: return "supermarket"
	return str(Data.find(id).get("type","warehouse"))

func _material(hex: String) -> StandardMaterial3D:
	if not materials.has(hex):
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(hex)
		mat.roughness = 0.88
		materials[hex] = mat
	return materials[hex]

func _mesh(parent: Node3D,name: String,mesh: Mesh,pos: Vector3,material: Material) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.name = name
	node.mesh = mesh
	node.material_override = material
	parent.add_child(node)
	node.position = pos
	return node

func _box(parent: Node3D,name: String,pos: Vector3,dimensions: Vector3,hex: String) -> MeshInstance3D:
	var cube := BoxMesh.new()
	cube.size = dimensions
	return _mesh(parent,name,cube,pos,_material(hex))

func _cylinder(parent: Node3D,name: String,pos: Vector3,radius: float,height: float,hex: String,top: float = -1.0) -> MeshInstance3D:
	var cylinder := CylinderMesh.new()
	cylinder.top_radius = radius if top<0.0 else top
	cylinder.bottom_radius = radius
	cylinder.height = height
	cylinder.radial_segments = 8
	return _mesh(parent,name,cylinder,pos,_material(hex))

func _surface(parent: Node3D,name: String,pos: Vector3,dimensions: Vector3,base: String,stain: String,pattern: int) -> void:
	var mesh := BoxMesh.new()
	mesh.size = dimensions
	var material := ShaderMaterial.new()
	material.shader = Surface
	material.set_shader_parameter("base_color",Color(base))
	material.set_shader_parameter("stain_color",Color(stain))
	material.set_shader_parameter("pattern",pattern)
	_mesh(parent,name,mesh,pos,material)

func build_site(parent: Node3D,location_id: String,objects: Dictionary) -> Node3D:
	root = Node3D.new()
	root.name = "LocationDressing"
	parent.add_child(root)
	var kind := category(location_id)
	root.set_meta("category",kind)
	rng.seed = hash(location_id)
	var colors: Array = THEMES.get(kind,THEMES["warehouse"])
	_surface(root,"WornFloor",Vector3(0,-0.1,0),Vector3(11,0.2,9),colors[0],"#343b3c",0)
	var brick := kind in ["warehouse","garage"]
	_surface(root,"RearWall",Vector3(0,1.3,-4.5),Vector3(11,2.6,.2),colors[1],"#353b38",2 if brick else 1)
	for side in [-1,1]:
		_surface(root,"SideWall",Vector3(side*5.5,1.3,-2.75),Vector3(.2,2.6,3.5),colors[1],"#353b38",2 if brick else 1)
		_box(root,"Skirting",Vector3(side*5.38,.09,-2.75),Vector3(.06,.18,3.4),"#343635")
	_box(root,"RearSkirting",Vector3(0,.09,-4.36),Vector3(10.7,.18,.07),"#343635")
	_box(root,"CeilingBeam",Vector3(0,2.53,-4.32),Vector3(10.8,.14,.17),"#454b4d")
	for x in [-3.6,0.0,3.6]:
		_window(Vector3(x,1.65,-4.37),colors[2])
	for id in objects:
		var obj: Array = objects[id]
		var point: Vector2 = obj[2]
		var anchor := Node3D.new()
		anchor.name = "Fixture_"+str(id).validate_node_name()
		anchor.set_meta("presentation_object_id",id)
		root.add_child(anchor)
		anchor.position = Vector3(point.x,0,point.y)
		_fixture(anchor,kind,str(id)=="shop_shelf")
	# Low edge debris never crosses the playable interior or exit.
	for i in range(18):
		var x := rng.randf_range(-4.9,4.9)
		var z := rng.randf_range(-4.14,-3.88)
		var piece := _box(root,"EdgeDebris",Vector3(x,.035,z),Vector3(rng.randf_range(.07,.22),.05,rng.randf_range(.08,.22)),["#68645b","#969184","#464b49"][i%3])
		piece.rotation.y = rng.randf_range(-PI,PI)
	_exterior(root,Vector2(7.0,5.5),0.0)
	return root

func _window(pos: Vector3,trim: String) -> void:
	_box(root,"WindowRecess",pos,Vector3(1.55,1.03,.035),"#202c35")
	_box(root,"FrozenPane",pos+Vector3(0,0,.025),Vector3(1.39,.88,.025),"#627580")
	for x in [-.73,0.0,.73]:
		_box(root,"WindowMullion",pos+Vector3(x,0,.065),Vector3(.07,1.02,.08),trim)
	for y in [-.49,0.0,.49]:
		_box(root,"WindowCrossbar",pos+Vector3(0,y,.065),Vector3(1.55,.06,.08),trim)
	_box(root,"Sill",pos+Vector3(0,-.55,.09),Vector3(1.68,.09,.19),trim)

func _fixture(p: Node3D,kind: String,first: bool) -> void:
	match kind:
		"hospital":
			_cabinet(p,"#b0b9ad",first)
		"garage","gas_station":
			if first: _workbench(p)
			else: _crate(p,"#59636a",true)
		"residential":
			if first: _cabinet(p,"#78644e",false)
			else: _crate(p,"#8b755c",false)
		"police","military":
			_cabinet(p,"#59655c",first)
		"school":
			if first: _workbench(p)
			else: _cabinet(p,"#81745c",false)
		_:
			if first: _shelf(p)
			else: _crate(p,"#857057",false)

func _cabinet(p: Node3D,color: String,glass: bool) -> void:
	_box(p,"CabinetBody",Vector3(0,.55,0),Vector3(1.02,1.10,.66),color)
	for x in [-.255,.255]:
		_box(p,"CabinetDoor",Vector3(x,.60,.34),Vector3(.48,.91,.035),"#61747b" if glass else color)
		_box(p,"DoorHandle",Vector3(x+(.17 if x<0 else -.17),.61,.375),Vector3(.035,.18,.035),"#272d30")
	_box(p,"CabinetTop",Vector3(0,1.12,0),Vector3(1.07,.05,.69),color)

func _workbench(p: Node3D) -> void:
	_box(p,"WorkTop",Vector3(0,.85,0),Vector3(1.10,.10,.80),"#80705b")
	for x in [-.46,.46]:
		for z in [-.30,.30]: _box(p,"BenchLeg",Vector3(x,.40,z),Vector3(.09,.80,.09),"#555b5b")
	_box(p,"LowerShelf",Vector3(0,.20,0),Vector3(.99,.06,.68),"#63594a")
	_box(p,"Toolbox",Vector3(-.25,.98,0),Vector3(.37,.16,.28),"#5d655b")
	_box(p,"ToolboxHandle",Vector3(-.25,1.08,0),Vector3(.14,.04,.05),"#252d30")
	_cylinder(p,"OilCan",Vector3(.28,.99,.04),.08,.20,"#7e7560")

func _shelf(p: Node3D) -> void:
	for x in [-.49,.49]:
		for z in [-.32,.32]: _box(p,"Upright",Vector3(x,.64,z),Vector3(.055,1.28,.055),"#515b5c")
	for level in [0.12,.52,.92,1.25]:
		_box(p,"ShelfBoard",Vector3(0,level,0),Vector3(1.03,.045,.72),"#777d75")
	for i in range(5):
		_cylinder(p,"EmptyTin",Vector3(-.39+i*.18,.62,-.13),.055,.15,["#77766b","#625f51"][i%2])
	for i in range(3):
		_box(p,"OldCarton",Vector3(-.32+i*.31,.99,.10),Vector3(.19,.12,.19),"#95846a")

func _crate(p: Node3D,color: String,metal: bool) -> void:
	_box(p,"CrateBody",Vector3(0,.31,0),Vector3(1.08,.62,.78),color)
	_box(p,"CrateLid",Vector3(0,.64,0),Vector3(1.12,.06,.82),color)
	for x in [-.38,.38]:
		_box(p,"CrateBrace",Vector3(x,.32,.40),Vector3(.11,.62,.045),"#444c4b" if metal else "#5a493a")
		_box(p,"LidBrace",Vector3(x,.68,0),Vector3(.10,.025,.78),"#444c4b" if metal else "#5a493a")

func dress_house(parent: Node3D,cottage: bool) -> Node3D:
	root = Node3D.new()
	root.name = "WinterExteriorDressing"
	parent.add_child(root)
	rng.seed = 1042 if cottage else 1043
	if cottage:
		_exterior(root,Vector2(12,7),-.12)
	else:
		# House yard extends to x=-34 and +23: keep decoration behind the authored structures.
		for i in range(10):
			_tree(root,Vector3(-37.0+i*7.0,-.10,-11.5-rng.randf_range(0,4)),rng.randf_range(3.1,5.0))
	return root

func _exterior(parent: Node3D,extent: Vector2,y: float) -> void:
	# Distant background only: no new colliders or gameplay objects.
	for i in range(9):
		var x := lerpf(-extent.x-5.0,extent.x+5.0,float(i)/8.0)
		_tree(parent,Vector3(x,y,-extent.y-rng.randf_range(1.2,5.2)),rng.randf_range(2.6,4.7))
	for side in [-1,1]:
		for i in range(3):
			_tree(parent,Vector3(side*(extent.x+2.6+rng.randf_range(0,2)),y,-1.8-i*2.7),rng.randf_range(2.4,4.0))

func _tree(parent: Node3D,at: Vector3,height: float) -> void:
	var tree := Node3D.new()
	tree.name = "WinterTree"
	parent.add_child(tree)
	tree.position = at
	_cylinder(tree,"Trunk",Vector3(0,height*.44,0),height*.038,height*.88,"#45413c",height*.015)
	for i in range(3):
		var radius := height*(.24-.045*i)
		var level := height*(.40+.21*i)
		_cylinder(tree,"Needles",Vector3(0,level,0),radius,height*.43,"#394a49",0.0)
		_cylinder(tree,"SnowCap",Vector3(0,level+height*.065,0),radius*.82,height*.34,"#a3b0b6",0.0)
