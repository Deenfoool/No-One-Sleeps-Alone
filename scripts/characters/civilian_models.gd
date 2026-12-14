extends RefCounted

const Appearance = preload("res://scripts/characters/avatar_appearance.gd")
const CAST = [preload("res://assets/characters/winter/cast2.glb"), preload("res://assets/characters/winter/cast3.glb"), preload("res://assets/characters/winter/cast0.glb"), preload("res://assets/characters/winter/cast1.glb")]
const MALE = [
	preload("res://assets/characters/winter/male_0.glb"),
	preload("res://assets/characters/winter/male_1.glb"),
	preload("res://assets/characters/winter/male_2.glb"),
	preload("res://assets/characters/winter/male_3.glb"),
]
const FEMALE = [
	preload("res://assets/characters/winter/female_0.glb"),
	preload("res://assets/characters/winter/female_1.glb"),
	preload("res://assets/characters/winter/female_2.glb"),
	preload("res://assets/characters/winter/female_3.glb"),
]

const PIECES = [
	preload("res://assets/characters/winter/gear_0.glb"),
	preload("res://assets/characters/winter/gear_1.glb"),
	preload("res://assets/characters/winter/gear_2.glb"),
	preload("res://assets/characters/winter/gear_3.glb"),
	preload("res://assets/characters/winter/gear_4.glb"),
	preload("res://assets/characters/winter/gear_5.glb"),
	preload("res://assets/characters/winter/gear_6.glb"),
]
const SETS = [[0], [1,6], [2,5], [3], [4], [0,5,6]]
const LABELS = ["Бомбер", "Потёртая куртка и шапка", "Джинсовка и рюкзак", "Куртка Tommy Hilfiger", "Зелёная толстовка", "Бомбер, рюкзак и шапка"]

static func outfit(profile: Dictionary) -> int:
	return posmod(int(profile.get("appearance", {}).get("outfit_variant", 0)), SETS.size())

static func create(profile: Dictionary) -> Node3D:
	var female: bool = profile.get("sex") == "female"
	var appearance: Dictionary = profile.get("appearance", {})
	var variant := posmod(int(appearance.get("face_variant", 0)), 4)
	var scene: PackedScene = FEMALE[variant] if female else MALE[variant]
	var cast := int(appearance.get("cast_id", -1))
	if female == (cast == 2) and cast >= 0 and cast < CAST.size():
		scene = CAST[cast]
	var model := scene.instantiate() as Node3D
	var mesh := model.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
	for surface in mesh.mesh.get_surface_count():
		var original := mesh.mesh.surface_get_material(surface) as StandardMaterial3D
		if not original:
			continue
		var label := original.resource_name.get_slice(".", 0)
		if label not in ["Eyes","Eyelashes","Hair","Fatigue pants"]:
			continue
		var material := original.duplicate() as StandardMaterial3D
		match label:
			"Eyes":
				material.roughness = 0.36
				material.albedo_color = Color("#d6c9bf")
			"Eyelashes":
				material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				material.albedo_color.a = 0.42
			"Hair":
				var grey := clampf((float(profile.get("age",30))-39.0)/40.0,0.0,0.8)
				material.albedo_color = material.albedo_color.lerp(Color("#aaa7a1"),grey)
				material.alpha_scissor_threshold = 0.32
			"Fatigue pants":
				material.albedo_color = Color("#887e74")
		mesh.set_surface_override_material(surface, material)
	var bounds := mesh.get_aabb()
	var base_height := 1.808 if female else 1.829
	model.scale = Appearance.proportions(profile) * (base_height / bounds.size.y)
	var skeleton := model.find_child("Skeleton3D", true, false) as Skeleton3D
	for piece in SETS[outfit(profile)]:
		var source := (PIECES[piece] as PackedScene).instantiate()
		var item := source.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
		item.owner = null
		item.get_parent().remove_child(item)
		item.name = "Gear_%d" % piece
		skeleton.add_child(item)
		item.skeleton = NodePath("..")
		source.free()
	return model


