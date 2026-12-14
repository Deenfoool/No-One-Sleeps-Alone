import bpy
from mathutils import Vector
s=bpy.context.scene
s.render.engine='BLENDER_WORKBENCH'
s.display.shading.color_type='SINGLE';s.display.shading.single_color=(.54,.56,.63)
s.display.shading.show_cavity=True
s.render.resolution_x=850;s.render.resolution_y=480;s.render.resolution_percentage=100
s.render.image_settings.file_format='PNG';s.render.use_compositing=False
for q in s.objects:
 if q.type=='MESH' and not q.name.startswith('Civilian_'):
    q.hide_render=True
cam=bpy.data.objects.new('Test',bpy.data.cameras.new('Test'))
s.collection.objects.link(cam);cam.data.type='ORTHO';cam.data.ortho_scale=9.8
cam.rotation_euler=Vector((.22,1,-.16)).to_track_quat('-Z','Y').to_euler()
roots=[s.objects['SURVIVOR_SLOT_'+str(i)] for i in range(1,5)]+[s.objects['NPC_01_FALLS'],s.objects['NPC_02_DISTRACTS']]
for f in [2026,2031,2035,2040]:
 s.frame_set(f);s.camera=cam
 cam.location=sum((q.location for q in roots),Vector())/6-Vector((2.2,10,-2.5))
 s.render.filepath='D:/NoOneSleepsAlone/intro-cutscene/rig%d_%d.png'%(s['cinema_pass'],f)
 bpy.ops.render.render(write_still=True)
