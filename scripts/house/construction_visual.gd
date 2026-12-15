extends Node3D
## Presentation of construction. Work and resource accounting live in ConstructionState.
const Catalog=preload("res://scripts/construction/build_catalog.gd")
var sockets: Dictionary = {}
var nodes: Dictionary = {}
var signatures: Dictionary = {}
var lamps: Dictionary = {}

func configure(defs: Dictionary) -> void:
	sockets=defs.duplicate(true)

func _box(parent: Node3D,at: Vector3,dimensions: Vector3,color: Color) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size=dimensions
	var material := StandardMaterial3D.new()
	material.albedo_color=color
	material.roughness=.88
	var instance := MeshInstance3D.new()
	instance.mesh=mesh
	instance.material_override=material
	parent.add_child(instance)
	instance.position=at
	return instance

func _label(parent: Node3D,value: String,at: Vector3,color: Color) -> void:
	var label := Label3D.new()
	label.text=value
	label.font_size=24
	label.pixel_size=.007
	label.billboard=BaseMaterial3D.BILLBOARD_ENABLED
	label.modulate=color
	label.outline_size=8
	parent.add_child(label)
	label.position=at

func sync(sites: Dictionary,shelter) -> void:
	for slot in sockets:
		var site: Dictionary=sites.get(slot,{})
		if signatures.has(slot) and signatures[slot]==site: continue
		signatures[slot]=site.duplicate(true)
		if nodes.has(slot):
			remove_child(nodes[slot])
			nodes[slot].queue_free()
		lamps.erase(slot)
		var stage := Node3D.new()
		stage.name=slot
		add_child(stage)
		stage.position=sockets[slot]["position"]
		nodes[slot]=stage
		if site.is_empty():
			var tint:=Color("#758784")
			for x in [-.66,.66]:_box(stage,Vector3(x,.025,0),Vector3(.035,.035,1.50),tint)
			for z in [-.75,.75]:_box(stage,Vector3(0,.025,z),Vector3(1.32,.035,.035),tint)
			_label(stage,"Место строительства",Vector3(0,.18,0),tint)
		elif not site["complete"]:
			_box(stage,Vector3(0,.06,0),Vector3(1.20,.12,1.05),Color("#77644d"))
			var total: float=float(Catalog.entry(site["blueprint"])["work"])
			var ratio: float=float(site["progress"])/maxf(1.0,total)
			for i in range(3):_box(stage,Vector3(-.34+i*.34,.16,-.12),Vector3(.24,.18+ratio*.25,.74),Color("#a29477"))
			_label(stage,"%s · %d%%" % [Catalog.entry(site["blueprint"])["title"],roundi(ratio*100)],Vector3(0,.70,0),Color("#d6b485"))
		else:
			_fixture(stage,str(site["blueprint"]),slot)
			_label(stage,str(Catalog.entry(site["blueprint"])["title"]),Vector3(0,1.15,0),Color("#c6d1d1"))
	for slot in lamps:
		var light: OmniLight3D=lamps[slot]
		var obj=shelter.get_object(slot)
		light.light_energy=1.05*shelter.power_fraction(slot) if obj!=null and obj.switched_on else 0.0

func _fixture(stage: Node3D,blueprint: String,slot: String) -> void:
	var timber:=Color("#74614c")
	var steel:=Color("#424b4d")
	match blueprint:
		"bed":
			_box(stage,Vector3(0,.22,0),Vector3(.95,.18,1.85),timber)
			_box(stage,Vector3(0,.37,0),Vector3(.90,.20,1.78),Color("#93928a"))
			_box(stage,Vector3(0,.51,.22),Vector3(.88,.08,1.22),Color("#596a69"))
			_box(stage,Vector3(0,.52,-.65),Vector3(.64,.13,.34),Color("#c1bba7"))
			for x in [-.39,.39]:
				for z in [-.78,.78]:_box(stage,Vector3(x,.11,z),Vector3(.10,.22,.10),timber)
		"heater":
			_box(stage,Vector3(0,.48,0),Vector3(.62,.85,.66),steel)
			_box(stage,Vector3(0,.46,.35),Vector3(.45,.32,.045),Color("#272d2e"))
			_box(stage,Vector3(.14,.46,.39),Vector3(.12,.035,.06),Color("#a08b65"))
			_box(stage,Vector3(0,.96,-.12),Vector3(.14,.22,.14),steel)
		"workbench":
			_box(stage,Vector3(0,.81,0),Vector3(1.15,.10,.65),timber)
			_box(stage,Vector3(0,.25,0),Vector3(1.00,.055,.52),timber)
			for x in [-.49,.49]:
				for z in [-.24,.24]:_box(stage,Vector3(x,.40,z),Vector3(.08,.80,.08),steel)
			_box(stage,Vector3(-.30,.95,0),Vector3(.35,.18,.26),steel)
		"generator":
			_box(stage,Vector3(0,.32,0),Vector3(.84,.55,.60),steel)
			_box(stage,Vector3(0,.62,0),Vector3(.76,.11,.52),Color("#786d46"))
			for x in [-.48,.48]:
				for z in [-.34,.34]:_box(stage,Vector3(x,.34,z),Vector3(.045,.68,.045),steel)
			for z in [-.34,.34]:_box(stage,Vector3(0,.68,z),Vector3(1.0,.045,.045),steel)
			_box(stage,Vector3(.18,.37,.31),Vector3(.34,.20,.035),Color("#242a2c"))
			for x in [.07,.24]:_box(stage,Vector3(x,.37,.34),Vector3(.05,.07,.025),Color("#b8b7a5"))
		"lamp":
			_box(stage,Vector3(0,.055,0),Vector3(.40,.11,.40),steel)
			_box(stage,Vector3(0,.46,0),Vector3(.055,.90,.055),steel)
			_box(stage,Vector3(0,.95,0),Vector3(.32,.23,.32),Color("#c9bea4"))
			var light:=OmniLight3D.new()
			light.light_color=Color("#ffe0ae")
			light.omni_range=4.5
			light.light_energy=0.0
			stage.add_child(light)
			light.position=Vector3(0,1.05,0)
			lamps[slot]=light

func pick(camera: Camera3D,at: Vector2) -> String:
	var nearest := ""
	var best := 26.0
	for slot in nodes:
		var stage: Node3D=nodes[slot]
		var point:=stage.global_position+Vector3.UP*(.20 if signatures[slot].is_empty() else .65)
		if camera.is_position_behind(point):continue
		var distance:=camera.unproject_position(point).distance_to(at)
		if distance<best:
			best=distance
			nearest=slot
	return nearest
