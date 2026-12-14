"""Validate the saved v06 cutscene and its new staging."""
import bpy
from mathutils import Vector
from bpy_extras.object_utils import world_to_camera_view

s = bpy.context.scene
assert s["intro_storm_revision"] == 6
checkpoint = s.objects["КПП_Mint_CC0"]
assert checkpoint["license"] == "CC0-1.0"
assert any(obj.type == "MESH" for obj in checkpoint.children_recursive)
title = s.objects["ЗАСТАВКА_НАД_КПП"]
assert title.parent is None and not title.constraints
assert abs(title.location.x - checkpoint.location.x) < 1
assert title.location.z > checkpoint.location.z + 2
positions = []
for frame in [1200, 1290, 1318]:
    s.frame_set(frame)
    bpy.context.view_layer.update()
    assert s.camera.name == "01_ПАЗ_в_пурге"
    positions.append(title.matrix_world.translation.copy())
    position = world_to_camera_view(s, s.camera, positions[-1])
    assert 0 < position.x < 1 and 0 < position.y < 1 and position.z > 0
assert all((p - positions[0]).length < 0.001 for p in positions)
assert s.view_settings.exposure <= -1
assert sum(len(s.objects[f"Blizzard_Chase_Layer_{i}"].data.polygons) for i in range(3)) == 40700
fog = next(n for n in bpy.data.materials["INTRO_Метель_объём"].node_tree.nodes if n.type == "PRINCIPLED_VOLUME")
s.frame_set(260)
assert fog.inputs["Density"].default_value > .1
glass=bpy.data.materials["PAZ_Стекло_серое"]
assert sum(n.type == "BSDF_PRINCIPLED" for n in glass.node_tree.nodes) == 2

actors = [o for o in s.objects if o.get("escape_style")]
assert len(actors) == len({o["escape_style"] for o in actors}) == 6
for actor in actors:
    rig = next(o for o in actor.children if o.type == "ARMATURE")
    travel = next(st for track in rig.animation_data.nla_tracks for st in track.strips if st.frame_start == 1951)
    assert travel.use_animated_time and travel.use_animated_time_cyclic
for i, frame in enumerate([2983, 3020, 3050, 3090], 1):
    actor = s.objects[f"SURVIVOR_SLOT_{i}"]
    s.frame_set(frame)
    expected = Vector((*actor["entry_wait"], .015))
    assert (actor.location - expected).length < .02, (actor.name, actor.location, expected)
assert len({tuple(a["entry_wait"]) for a in actors if a.get("entry_wait")}) == 4
assert s.frame_end == 3300 and s.render.fps == 30
print("PASS: fixed title, checkpoint asset, snow, frost, six gaits and four doorway waits")
