"""Final contact, light and staging fixes; no simulation cache required."""
import bpy
from mathutils import Vector
from mathutils.bvhtree import BVHTree

g=bpy.app.driver_namespace['nosa_crash_build'];scene=g['scene'];model=g['model'];I=g['I']
vertices=[];faces=[]
land=next(c for c in scene.collection.children if c.name.startswith('11_'))
for o in land.objects:
    if o.type!='MESH':continue
    n=len(vertices);vertices.extend(o.matrix_world@v.co for v in o.data.vertices)
    faces.extend(tuple(n+i for i in p.vertices) for p in o.data.polygons)
bvh=BVHTree.FromPolygons(vertices,faces)
for o in g['debris_col'].objects:
    frame=int(o['debris_settled']);p=g['sample'](o,'location',frame)
    hit,_,_,_=bvh.ray_cast(Vector((p.x,p.y,30)),Vector((0,0,-1)),80)
    if hit is None:continue
    p.z=hit.z+.006
    for f in [frame,3300]:o.location=p;o.keyframe_insert(data_path='location',frame=f)
    g['interpolation'](o)

for o in model.children:
    tag=o.get('source_material')
    if tag=='material_15' and o.data.shape_keys:
        base=o.data.shape_keys.key_blocks['Basis'];key=o.data.shape_keys.key_blocks['Crash_RightSide']
        for i,v in enumerate(base.data):
            if v.co.x>1:key.data[i].co.x=.94+(v.co.x-1.4)*.1
    if tag in ['material_15','material_16','material_19'] and o.data.shape_keys:
        key=o.data.shape_keys.key_blocks['Crash_RightSide'];anim=o.data.shape_keys.animation_data
        if anim and anim.action:
            for layer in anim.action.layers:
                for strip in layer.strips:
                    for bag in strip.channelbags:
                        for curve in list(bag.fcurves):
                            if 'Crash_RightSide' in curve.data_path:bag.fcurves.remove(curve)
        for f,value in [(1,0),(992,0),(1001,1),(3300,1)]:key.value=value;key.keyframe_insert(data_path='value',frame=f)
    if tag=='material_14':o.data.materials.clear();o.data.materials.append(g['black'])
    if tag=='Translucent_Glass_Gray' and not o.get('intact_until_frame'):g['active_until'](o,I+1)

for name,powers in [
    ('PAZ_Фары_лампа_накаливания',[(1,2.5),(I,2.5),(I+4,0),(3300,0)]),
    ('PAZ_Задние_фонари',[(1,1.8),(I-30,1.8),(I-12,4),(I+2,4),(I+8,.35),(3300,.35)]),
]:
    material=bpy.data.materials.get(name)
    if not material:continue
    node=next(n for n in material.node_tree.nodes if n.type=='BSDF_PRINCIPLED')
    for f,value in powers:node.inputs['Emission Strength'].default_value=value;node.inputs['Emission Strength'].keyframe_insert(data_path='default_value',frame=f)

for o in g['forest'].objects:
    if -11<o.location.x< -6 and -8<o.location.y<17:
        o.location.x-=7;o.location.z=g['land'].ground(o.location.x,o.location.y)-.025
if hasattr(scene.eevee,'use_raytracing'):scene.eevee.use_raytracing=True
volume=bpy.data.materials.get('CRASH_SnowPlume_Volume')
if volume:
    for node in volume.node_tree.nodes:
        if node.type=='MATH' and node.operation=='MULTIPLY':node.inputs[1].default_value=1.1
scene.frame_set(993)
print('CRASH_FINISH_CONTACTS',len(g['debris_col'].objects))
