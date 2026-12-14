"""Run with Blender --background --python tools/export_house.py; source stays untouched."""
import bpy,json,hashlib,sys
from pathlib import Path
from mathutils import Matrix
ROOT=Path(__file__).resolve().parents[1]
SOURCE=Path(sys.argv[sys.argv.index('--')+1]) if '--' in sys.argv and len(sys.argv)>sys.argv.index('--')+1 else ROOT/'assets/environment/house/source/family_house_central_wings.blend'
bpy.ops.wm.open_mainfile(filepath=str(SOURCE))
s=next(sc for sc in bpy.data.scenes if sc.name.startswith('БОКОВОЙ РАЗРЕЗ'))
bpy.context.window.scene=s
for sc in list(bpy.data.scenes):
    if sc!=s:bpy.data.scenes.remove(sc)
s.frame_set(1)
objects=list(s.objects)
C=Matrix(((1,0,0,0),(0,0,1,0),(0,-1,0,0),(0,0,0,1)))
def transform(m):
    m=C@m@C.inverted();p,q,scale=m.decompose()
    return {'position':list(p),'rotation':[q.x,q.y,q.z,q.w],'scale':list(scale)}
def point(v):return [v[0],v[2],-v[1]]
names={o.name:('n_'+hashlib.sha1(o.name.encode()).hexdigest()[:12]) for o in objects}
roles={};doors=[];lights=[]
for o in objects:
    old=o.name
    if o.type=='FONT':continue
    role='detail'
    if '_Wall_' in old or 'Gable' in old:role='wall'
    if '_Slab_' in old:role='floor'
    if 'Roof' in old or any('Roof' in c.name or 'Крыша' in c.name for c in o.users_collection):role='roof'
    if 'Staircase' in old:role='stairs'
    if 'Ladder_VERTICAL' in old:role='ladder'
    if o.get('is_door') or 'action_open' in o:role='door'
    if 'VEHICLE' in old:role='vehicle'
    hidden=bool(o.get('front_facade')) or ('_Wall_Front' in old) or old.startswith('AT_Gable_Front') or role=='roof'
    roles[names[old]]={'role':role,'source':old,'cutaway':hidden}
    if o.type=='LIGHT':lights.append({'node':names[old],'position':point(o.matrix_world.translation),'energy':min(2.5,max(.3,o.data.energy/90)),'color':list(o.data.color)})
    if 'action_open' in o:
        parts=[o] if o.get('is_door') else [p for p in objects if p.get('animation_controller')==old]
        if not parts:continue
        o['open_amount']=0;o.update_tag();bpy.context.view_layer.update()
        closed={p.name:transform(p.matrix_basis) for p in parts}
        # Snapshot actual evaluated driver poses, then export the neutral closed pose.
        o['open_amount']=1;o.update_tag();bpy.context.view_layer.update()
        opened={p.name:transform(p.matrix_basis) for p in parts}
        o['open_amount']=0;o.update_tag();bpy.context.view_layer.update()
        pos=o.matrix_world.translation.copy()
        if 'ГАРАЖ_РОЛЬ' in old:pos.x=22.89;pos.y=-.25;pos.z=0
        if o.get('is_door'):
            if o.type=='MESH':
                ps=[o.matrix_world@v.co for v in o.data.vertices];pos=sum(ps,pos*0)/len(ps);pos.z=pos.z-1
        doors.append({'id':'door_'+hashlib.sha1(old.encode()).hexdigest()[:10],'node':names[old],'label':o.get('door_label',old),'position':point(pos),'parts':[{'node':names[p.name],'closed':closed[p.name],'open':opened[p.name]} for p in parts]})
for o in list(objects):
    if o.type in {'FONT','LIGHT','CAMERA'}:
        bpy.data.objects.remove(o,do_unlink=True);continue
    o.name=names[o.name]
    if o.animation_data:o.animation_data_clear()
    o.hide_set(False);o.hide_viewport=False;o.hide_render=False
    o['house_role']=roles[o.name]['role'];o['source_name']=roles[o.name]['source']
for c in bpy.data.collections:c.hide_viewport=False;c.hide_render=False
for m in bpy.data.materials:
    if not m.use_nodes:
        color=m.diffuse_color[:];m.use_nodes=True
        p=next(n for n in m.node_tree.nodes if n.type=='BSDF_PRINCIPLED');p.inputs['Base Color'].default_value=color;p.inputs['Roughness'].default_value=.75
out=ROOT/'assets/environment/house';out.mkdir(parents=True,exist_ok=True)
manifest={'version':1,'location_id':'family_house','source':SOURCE.name,'roles':roles,'doors':doors,'lights':lights,'floors':[-2.9,0,3.3,6.6]}
(out/'house_manifest.json').write_text(json.dumps(manifest,ensure_ascii=False,indent=2),encoding='utf-8')
bpy.ops.export_scene.gltf(filepath=str(out/'family_house.glb'),export_format='GLB',use_selection=False,export_animations=False,export_cameras=False,export_lights=False,export_extras=True,export_yup=True)
print('HOUSE_EXPORTED',len(doors),'doors',len(lights),'lights')

