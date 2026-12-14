import bpy,glob,os
from mathutils import Vector
D='D:/NoOneSleepsAlone/intro-cutscene/'
patterns=['full_sail*','heavy_worn*','modern_denim*','tommy*','green_shirt*','old_backpack*','clothing_and_character*']
def load(i):
 path=sorted(glob.glob('C:/Users/salum/Downloads/'+patterns[i]+'.glb'))[0]
 bpy.ops.object.select_all(action='DESELECT')
 bpy.ops.import_scene.gltf(filepath=path)
 objs=[o for o in bpy.context.selected_objects if o.type=='MESH']
 print('ASSET',i,[(o.name,tuple(round(x,3) for x in o.dimensions)) for o in objs],flush=True)
 for q in list(bpy.context.selected_objects):q.select_set(q in objs)
 bpy.context.view_layer.objects.active=objs[0]
 bpy.ops.object.join();o=bpy.context.object
 m=o.matrix_world.copy();o.parent=None;o.matrix_world.identity();o.data.transform(m)
 pts=[v.co for v in o.data.vertices]
 lo=Vector([min(p[k] for p in pts) for k in range(3)]);hi=Vector([max(p[k] for p in pts) for k in range(3)])
 print('SIZE',i,hi-lo,flush=True)
 for v in o.data.vertices:v.co=(v.co-(lo+hi)*.5)/max(hi-lo)
 o.name='Wear'+str(i)
 return o
if __name__=='__main__':
 bpy.ops.wm.read_factory_settings(use_empty=True)
 s=bpy.context.scene
 for i in range(7):
    o=load(i);o.location=(i*1.1,0,1.15)
    q=o.copy();s.collection.objects.link(q);q.location.z=0;q.rotation_euler.z=1.5708
 cam=bpy.data.objects.new('Cam',bpy.data.cameras.new('Cam'));s.collection.objects.link(cam);s.camera=cam;cam.location=(3.3,-10,.575);cam.rotation_euler.x=1.570796;cam.data.type='ORTHO';cam.data.ortho_scale=7.8
 s.render.engine='BLENDER_WORKBENCH';s.render.resolution_x=1500;s.render.resolution_y=440;s.render.filepath=D+'wear.png';s.display.shading.show_cavity=True
 bpy.ops.render.render(write_still=True)
 bpy.ops.wm.save_as_mainfile(filepath=D+'wear.blend')
