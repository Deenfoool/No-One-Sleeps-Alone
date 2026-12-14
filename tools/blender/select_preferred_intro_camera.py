"""Owner revision: retain camera 01 shot and extend it through crash/title."""
import bpy
from mathutils import Vector, Matrix
s=bpy.data.scenes['NOSA_INTRO_REVIEW_110s'];bus=s.objects['PAZ_STAGING_ROOT']
preferred=s.objects['01_ПАЗ_в_пурге'];previous=s.objects['Chase_Opening_Camera']
s.frame_set(750);bpy.context.view_layer.update()
yaw=bus.rotation_euler.z
basis=Matrix.Rotation(yaw,3,'Z')
offset=basis.inverted()@(preferred.location-bus.location)
relative=basis.inverted()@preferred.rotation_euler.to_matrix()
# Keep authored frames 1..750, continue same view relative to the bus heading.
for frame in list(range(752,1351,2))+[1350]:
    s.frame_set(frame);basis=Matrix.Rotation(bus.rotation_euler.z,3,'Z')
    preferred.location=bus.location+basis@offset
    preferred.rotation_euler=(basis@relative).to_euler()
    preferred.keyframe_insert(data_path='location',frame=frame)
    preferred.keyframe_insert(data_path='rotation_euler',frame=frame)
for layer in preferred.animation_data.action.layers:
    for strip in layer.strips:
        for bag in strip.channelbags:
            for curve in bag.fcurves:
                for key in curve.keyframe_points:
                    if key.co.x>=750:key.interpolation='LINEAR'
for o in list(previous.children):
    if o.name.startswith('Blizzard_Chase_Layer_'):o.parent=preferred
for marker in s.timeline_markers:
    if marker.frame==1:marker.camera=preferred
preferred['shot_end']=1350
s['opening_camera']=preferred.name;s['opening_camera_revision']='Owner prefers original camera 01; 1..750 preserved, same view extended to 1350'
s['preferred_camera_follow_offset']=list(offset)
for frame in [1,260,625,750,751,925,936,1008,1180,1350]:
    s.frame_set(frame)
    assert s.camera==preferred,(frame,s.camera)
    assert all(abs(v)<10000 for v in preferred.location)
s.frame_set(260);s.camera=preferred
bpy.ops.wm.save_as_mainfile(filepath=bpy.data.filepath)
print('PREFERRED_CAMERA_SAVED',preferred.name,'original lens',preferred.data.lens)
