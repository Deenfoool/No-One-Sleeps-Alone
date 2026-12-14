"""Continue preferred camera past impact to checkpoint, without a camera cut."""
import bpy,sys,math
from pathlib import Path
from mathutils import Vector
sys.path.insert(0,str(Path(__file__).parent))
import intro_landscape_math as land
s=bpy.data.scenes['NOSA_INTRO_REVIEW_110s'];cam=s.objects['01_ПАЗ_в_пурге']
s.frame_set(935);prior=cam.location.copy()
s.frame_set(936);start=cam.location.copy();rotation=cam.rotation_euler.copy();velocity=(start-prior)*414
end_y=65.0
# Monotonic Hermite longitudinal motion matches incoming camera velocity.
y0=start.y;y1=end_y;v0=max(0,velocity.y);v1=26.0
start_offset=start-Vector(land.road_point(y0))
for layer in cam.animation_data.action.layers:
 for strip in layer.strips:
  for bag in strip.channelbags:
   for curve in bag.fcurves:
    for i in range(len(curve.keyframe_points)-1,-1,-1):
     if curve.keyframe_points[i].co.x>936:curve.keyframe_points.remove(curve.keyframe_points[i],fast=True)
for f in list(range(938,1351,2))+[1350]:
 t=(f-936)/414;blend=t*t*(3-2*t)
 y=(2*t**3-3*t*t+1)*y0+(t**3-2*t*t+t)*v0+(-2*t**3+3*t*t)*y1+(t**3-t*t)*v1
 pos=Vector(land.road_point(y))+start_offset*(1-blend)
 pos.z=land.road_z(y)+(start_offset.z*(1-blend)+4.0*blend)
 target=Vector(land.road_point(min(82,y+20)));target.z+=2.0
 q=(target-pos).to_track_quat('-Z','Y')
 turn=min(1,(f-936)/70);turn=turn*turn*(3-2*turn)
 cam.location=pos;cam.rotation_euler=rotation.to_quaternion().slerp(q,turn).to_euler()
 cam.keyframe_insert(data_path='location',frame=f);cam.keyframe_insert(data_path='rotation_euler',frame=f)
for layer in cam.animation_data.action.layers:
 for strip in layer.strips:
  for bag in strip.channelbags:
   for curve in bag.fcurves:
    for key in curve.keyframe_points:
     if key.co.x>=936:key.interpolation='LINEAR'
s['checkpoint_flythrough_start']=936;s['checkpoint_flythrough_end']=1350
s['opening_camera_revision']='Owner correction: preferred camera 01 continues along road past impact to checkpoint with user logo'
s.frame_set(1180);s.camera=cam
bpy.ops.wm.save_as_mainfile(filepath=bpy.data.filepath)
print('CONTINUOUS_FLIGHT_SAVED',tuple(cam.location))
