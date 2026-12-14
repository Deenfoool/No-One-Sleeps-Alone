import bpy,math
from mathutils import Vector
s=bpy.context.scene
assert s['cinema_pass']in (15,16)
D='D:/NoOneSleepsAlone/intro-cutscene/'
roots=[s.objects['SURVIVOR_SLOT_'+str(i)] for i in range(1,5)]+[s.objects['NPC_01_FALLS'],s.objects['NPC_02_DISTRACTS']]
for i,obj in enumerate(roots):
    q=s.objects['Civilian_'+obj.name]
    seated=s.objects['Civilian_PAZ_Passenger_%02d'%(i+1)]
    assert q['preset']==seated['preset'] and q['outfit_variant']==seated['outfit_variant']
for o in s.objects:
    if o.name.startswith('Gear_'):
        assert o.parent==o.modifiers[0].object and o.parent.type=='ARMATURE'
        assert all(abs(sum(g.weight for g in v.groups)-1)<.01 for v in o.data.vertices)
print('WARDROBE VALID',flush=True)
s.render.engine='BLENDER_WORKBENCH'
s.display.shading.color_type='SINGLE';s.display.shading.show_cavity=True
s.render.resolution_x=1200;s.render.resolution_y=480;s.render.resolution_percentage=100
s.render.image_settings.file_format='PNG';s.render.use_compositing=False
for f in [1889,2100,1372]:
    s.frame_set(f)
    dg=bpy.context.evaluated_depsgraph_get()
    scene=bpy.data.scenes.new('Fit')
    scene.render.engine='BLENDER_WORKBENCH'
    scene.display.shading.color_type='SINGLE';scene.display.shading.show_cavity=True
    scene.render.resolution_x=1200;scene.render.resolution_y=480;scene.render.resolution_percentage=100
    cam=bpy.data.objects.new('Test',bpy.data.cameras.new('Test'))
    scene.collection.objects.link(cam);cam.data.type='ORTHO';cam.data.ortho_scale=6.8
    cam.rotation_euler.x=math.pi/2;cam.location=(2.65,-8,1);scene.camera=cam
    for i,root in enumerate(roots):
        if root.scale.x<.5:continue
        for obj in root.children_recursive:
            if obj.type!='MESH' or obj.hide_render or not obj.name.startswith(('Civilian_', 'Gear_')):continue
            data=bpy.data.meshes.new_from_object(obj.evaluated_get(dg))
            tmp=bpy.data.objects.new('Sample',data);scene.collection.objects.link(tmp)
            tmp.location=(i*1.07,0,0);tmp.rotation_euler.z=.33
    scene.render.filepath=D+'fit%d.png'%f
    bpy.ops.render.render(scene=scene.name,write_still=True)
