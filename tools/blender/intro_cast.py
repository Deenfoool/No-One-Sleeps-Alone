"""Prepare the existing CC0 cast in Quaternius bind pose without changing the source GLBs."""
import bpy, os
from mathutils import Matrix,Vector
D='D:/NoOneSleepsAlone/intro-cutscene/'
bpy.ops.wm.read_factory_settings(use_empty=True)
with bpy.data.libraries.load(D+'Intro_Cutscene_ESCAPE_v12b.blend') as (src,dst):
    dst.objects=['SURVIVOR_SLOT_1_Rig']
ref=dst.objects[0].data.bones
for sex in ['male','female']:
 for i in range(4):
    name=sex+'_'+str(i)
    bpy.ops.import_scene.gltf(filepath=os.path.abspath('assets/characters/ara/'+name+'.glb'))
    rig=next(x for x in bpy.context.selected_objects if x.type=='ARMATURE')
    obj=next(x for x in bpy.context.selected_objects if x.type=='MESH')
    obj.shape_key_clear()
    bones=rig.data.bones
    mapping={}
    for g in obj.vertex_groups:
        key=g.name
        if key not in ref:key='Head'
        if key=='Head' or key.startswith(('ball','foot','hand')) or any(x in key for x in ['index','pinky','thumb','middle','ring']):
            if key.endswith(('_l','_r')) and not key.startswith(('ball','foot')):
                key='hand_'+key[-1]
                axis='lowerarm_'+key[-1]
            else:
                key='foot_'+key[-1] if key.startswith(('ball','foot')) else 'Head'
                axis=None
        else:axis=key
        a=bones[key].head_local;b=ref[key].head_local
        R=Matrix.Identity(3)
        if axis:
            nxt=next((x.name for x in bones[axis].children if x.name in ref),None)
            if nxt:
                u=bones[nxt].head_local-bones[axis].head_local
                v=ref[nxt].head_local-ref[axis].head_local
                if u.length>.01 and v.length>.01:R=u.rotation_difference(v).to_matrix()
        mapping[g.index]=(a,b,R)
    for v in obj.data.vertices:
        val=Vector();total=0
        for g in v.groups:
            a,b,R=mapping[g.group]
            val+=(b+R@(v.co-a))*g.weight;total+=g.weight
        if total:v.co=val/total
    obj.modifiers.clear();obj.parent=None;obj.matrix_world=Matrix.Identity(4)
    for g in list(obj.vertex_groups):
        if g.name not in ref:
            for v in obj.data.vertices:
                for w in v.groups:
                    if w.group==g.index:obj.vertex_groups['Head'].add([v.index],w.weight,'ADD');break
            obj.vertex_groups.remove(g)
    obj.name='Ara_'+name
    obj.data.update()
    print(name,len(obj.data.vertices),flush=True)
    bpy.data.objects.remove(rig,do_unlink=True)
bpy.ops.wm.save_as_mainfile(filepath=D+'cast13.blend',compress=True)

