extends SceneTree

const Models = preload("res://scripts/characters/civilian_models.gd")

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	assert(Models.outfit({}) == 0)
	assert(Models.outfit({"appearance":{"outfit_variant":-1}}) == 5)
	var count := 0
	for sex in ["male","female"]:
		for face in 4:
			for outfit in 6:
				var profile := {"sex":sex,"appearance":{"face_variant":face,"outfit_variant":outfit,"height_cm":150+face*16,"body_width":.85+.11*face}}
				var model := Models.create(profile)
				root.add_child(model)
				var rig := model.find_child("Skeleton3D", true, false) as Skeleton3D
				assert(rig.get_bone_count()==65)
				var body := model.find_children("*","MeshInstance3D",true,false)[0] as MeshInstance3D
				assert(body.find_blend_shape_by_name("Grip")>=0)
				var wool := false
				var eyes := false
				for surface in body.mesh.get_surface_count():
					var source := body.mesh.surface_get_material(surface)
					if source.resource_name.begins_with("Wool_"):
						wool = true
					if source.resource_name.begins_with("Eyes"):
						eyes = true
						assert(body.get_active_material(surface) != source)
				assert(wool and eyes)
				assert(model.find_children("*","MeshInstance3D",true,false).size()==1+Models.SETS[outfit].size())
				for piece in Models.SETS[outfit]:
					var item := rig.get_node("Gear_%d"%piece) as MeshInstance3D
					assert(item.get_node(item.skeleton)==rig)
					assert(item.skin != null and item.skin.get_bind_count()>0)
					for j in item.skin.get_bind_count():
						var bone := rig.find_bone(item.skin.get_bind_name(j))
						assert(bone>=0)
						var t := rig.get_bone_global_rest(bone)*item.skin.get_bind_pose(j)
						assert(t.origin.length()<.001)
				model.free()
				count+=1
	print("Winter wardrobe passed ",count," combinations")
	quit()
