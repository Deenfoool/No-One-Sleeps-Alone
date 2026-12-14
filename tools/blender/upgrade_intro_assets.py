"""Prepare supplied PAZ and winter BlenderKit tree LODs in the open intro scene.

Source assets are kept untouched in an archived collection. Run once before
upgrade_intro_landscape.py; download/cache paths are supplied by the owner.
"""
import bpy
import bmesh
import math
import json
import random
import re
from pathlib import Path
from mathutils import Matrix, Vector

scene=bpy.data.scenes['NOSA_INTRO_REVIEW_110s']
bpy.context.window.scene=scene
scene.frame_set(1)

def collection(name,link=True):
    c=bpy.data.collections.get(name) or bpy.data.collections.new(name)
    if link and c.name not in scene.collection.children:scene.collection.children.link(c)
    return c

archive=collection('90_Архив_исходных_ассетов_НЕ_УДАЛЯТЬ')
archive.hide_render=True;archive.hide_viewport=True
prototypes=collection('91_BlenderKit_зимние_LOD_источники')
prototypes.hide_render=True
assets=collection('10_ПАЗ3205_готовая_модель')

def move(o,col):
    for c in list(o.users_collection):c.objects.unlink(o)
    col.objects.link(o)

def material(name,color,rough=.6,metal=0,emit=0,alpha=1):
    m=bpy.data.materials.new(name);m.use_nodes=True;m.diffuse_color=(*color,alpha)
    p=next(n for n in m.node_tree.nodes if n.type=='BSDF_PRINCIPLED')
    p.inputs['Base Color'].default_value=(*color,1);p.inputs['Roughness'].default_value=rough;p.inputs['Metallic'].default_value=metal
    p.inputs['Alpha'].default_value=alpha
    if alpha<1:
        enums=[v.identifier for v in m.bl_rna.properties['surface_render_method'].enum_items]
        if 'DITHERED' in enums:m.surface_render_method='DITHERED'
    if emit:p.inputs['Emission Color'].default_value=(*color,1);p.inputs['Emission Strength'].default_value=emit
    return m

paint=material('PAZ_Заводская_слоновая_кость',(.72,.68,.56),.43,.25)
red=material('PAZ_Заводская_красная_полоса',(.38,.022,.015),.43,.25)
steel=material('PAZ_Окрашенная_сталь',(.19,.21,.21),.5,.65)
chrome=material('PAZ_Хром_ободки',(.45,.48,.48),.25,.85)
rubber=material('PAZ_Резина',(.012,.016,.018),.86)
black=material('PAZ_Решётка_уплотнения',(.016,.022,.025),.72,.1)
glass=material('PAZ_Стекло_серое',(.10,.16,.17),.16,.0,alpha=.52)
p=next(n for n in glass.node_tree.nodes if n.type=='BSDF_PRINCIPLED');p.inputs['IOR'].default_value=1.48
enums=[i.identifier for i in glass.bl_rna.properties['surface_render_method'].enum_items]
if 'BLENDED' in enums:glass.surface_render_method='BLENDED'
p.inputs['Alpha'].default_value=.44
white=material('PAZ_Фары_лампа_накаливания',(1,.75,.40),.28,emit=2.5)
amber=material('PAZ_Поворотники',(.8,.17,.008),.3,emit=.35)
stop=material('PAZ_Задние_фонари',(.40,.008,.004),.3,emit=1.8)

bus=scene.objects['PAZ_STAGING_ROOT']
for o in list(bus.children_recursive):move(o,archive)
source=next((o for o in scene.objects if o.name.startswith('Sketchfab_model') and any(c.name.startswith('09_ПАЗ') for c in o.users_collection)),None)
if source is None:
    before=set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=str(globals().get('PAZ_SOURCE',Path.home()/'Downloads/paz_3205.glb')))
    imported=set(bpy.data.objects)-before
    source=next(o for o in imported if o.type=='EMPTY' and o.parent not in imported and o.name.startswith('Sketchfab_model'))
    source_collection=collection('09_ПАЗ_3205_импорт_источник')
    for o in [source]+list(source.children_recursive):move(o,source_collection)
bpy.context.view_layer.update()
source_parts=[o for o in source.children_recursive if o.type=='MESH']
real=bpy.data.objects.new('PAZ3205_MODEL',None);assets.objects.link(real);real.parent=bus
real['source_file']='C:/Users/salum/Downloads/paz_3205.glb'
real['author']='mamont nikita';real['license']='CC-BY-4.0'
real['source_url']='https://sketchfab.com/3d-models/paz-3205-95fa1547a7c845bfb9106a5c65a2a15c'
real['paint_reference']='White body with red under-window belt and red skirt, typical 1990s PAZ factory schemes'
factor=7.0/6.149806
transform=Matrix.Scale(factor,4)@Matrix.Rotation(-math.pi/2,4,'Z')
wheels=[]
for i,original in enumerate(source_parts):
    tag=re.sub(r'\.\d{3}$','',original.data.materials[0].name) if len(original.data.materials) else ''
    o=bpy.data.objects.new('PAZ3205_%02d_%s'%(i,tag),original.data.copy());assets.objects.link(o);o.parent=real
    o.data.transform(transform@original.matrix_world);o.data.update()
    o.data.materials.clear()
    if tag=='FrontColor':
        o.data.materials.append(paint);o.data.materials.append(red);o.data.materials.append(black)
        for polygon in o.data.polygons:
            z=sum(o.data.vertices[v].co.z for v in polygon.vertices)/len(polygon.vertices)
            polygon.material_index=2 if z<.34 else (1 if .38<z<.83 or 1.23<z<1.53 else 0)
    elif tag=='Color_008':
        center=sum((Vector(v) for v in o.bound_box),Vector())/8
        o.data.transform(Matrix.Translation(-center));o.location=center
        o.data.materials.append(rubber);o.data.materials.append(steel)
        for polygon in o.data.polygons:
            c=sum((o.data.vertices[v].co for v in polygon.vertices),Vector())/len(polygon.vertices)
            polygon.material_index=0 if math.hypot(c.y,c.z)>.31 else 1
        wheels.append(o)
    else:
        rear=sum((original.matrix_world@Vector(v)).x for v in original.bound_box)/8>0
        chosen={
            'material':black,'rendercar':black,'Color_004':black,
            'material_3':black,'material_4':paint,'material_5':steel,
            'material_7':chrome,'material_8':stop if rear else white,
            'material_9':amber,'material_10':stop,'material_11':stop,
            'Translucent_Glass_Gray':glass,'material_14':glass,'material_15':black,
            'material_16':chrome,'material_17':black,'material_18':black,
            'material_19':glass,'material_20':glass,'material_21':steel,'material_22':steel,
        }.get(tag,steel)
        o.data.materials.append(chosen)
    o['source_material']=tag
    if tag=='Color_008':
        modifier=o.modifiers.new('Колесо_игровая_плотность','DECIMATE');modifier.ratio=.26
        bpy.context.view_layer.objects.active=o
        with bpy.context.temp_override(object=o,active_object=o):bpy.ops.object.modifier_apply(modifier=modifier.name)
for o in [source]+list(source.children_recursive):move(o,archive)
bus['asset_status']='Supplied PAZ 3205, CC BY 4.0, repainted; original GLB preserved'
for x in [-.94,.94]:
    d=bpy.data.lights.new('PAZ3205_Фара','SPOT');d.energy=1100;d.color=(1,.76,.44);d.spot_size=.8;d.spot_blend=.65
    o=bpy.data.objects.new('PAZ3205_Луч_фары',d);assets.objects.link(o);o.parent=bus;o.location=(x,3.43,1.08);o.rotation_euler=(math.pi/2,0,0)
    for frame,energy in [(1,1100),(1040,1100),(1050,0),(3300,0)]:d.energy=energy;d.keyframe_insert(data_path='energy',frame=frame)

# Reuse the owner's two cached BlenderKit assets, with winter geometry and shared LODs.
cache=Path.home()/'blenderkit_data/models'
for object_name,pattern,collection_name in [('Silver birch','silver-birch*/*.blend','Silver Birch Tree'),('tree.002','a-tree*/*.blend','A Tree')]:
    if object_name not in bpy.data.objects:
        path=next(cache.glob(pattern))
        with bpy.data.libraries.load(str(path),link=False) as (src,dst):dst.collections=[collection_name]
        scene.collection.children.link(dst.collections[0])
bpy.context.view_layer.update()
birch=bpy.data.objects['Silver birch']
birch_meta=bpy.data.objects['Silver Birch Tree']['asset_data'].to_dict()
for o in [bpy.data.objects['Silver Birch Tree']]+list(bpy.data.objects['Silver Birch Tree'].children_recursive):move(o,archive)

def local_world(o):
    return local_world(o.parent)@o.matrix_parent_inverse@o.matrix_basis if o.parent else o.matrix_basis.copy()

def reduced(name,source,ratio,matrix):
    o=bpy.data.objects.new(name,source.data.copy());prototypes.objects.link(o)
    bm=bmesh.new();bm.from_mesh(o.data)
    bmesh.ops.remove_doubles(bm,verts=list(bm.verts),dist=.0003)
    bm.to_mesh(o.data);bm.free()
    modifier=o.modifiers.new('LOD_сохранение_силуэта','DECIMATE');modifier.ratio=ratio
    bpy.context.view_layer.objects.active=o
    with bpy.context.temp_override(object=o,active_object=o):bpy.ops.object.modifier_apply(modifier=modifier.name)
    o.data.transform(matrix);o.data.update();return o

birch_hi=reduced('BK_Birch_LOD0',birch,.016,Matrix.Identity(4))
# Winter colour uses the original UV bark texture. Snow is a normal-facing material layer.
for o in [birch_hi]:
    for i,source_material in enumerate(list(o.data.materials)):
        m=source_material.copy();o.data.materials[i]=m;m.name='BK_Birch_Winter_'+m.name
        if m.use_nodes:
            principled=next((n for n in m.node_tree.nodes if n.type=='BSDF_PRINCIPLED'),None)
            if principled:principled.inputs['Roughness'].default_value=.88

fir_source=bpy.data.objects['tree.002']
fir_branch=reduced('BK_Fir_Branches',fir_source,.007,local_world(fir_source))
trunk_source=bpy.data.objects['tree.004']
trunk=bpy.data.objects.new('BK_Fir_Trunk',trunk_source.data.copy());prototypes.objects.link(trunk);trunk.data.transform(local_world(trunk_source))

# Keep a deterministic subset of the original needle/leaf cards, including their original UVs.
leaves=bpy.data.objects['leaves.003'];leaf_matrix=local_world(leaves)
sample=random.Random(741).sample(list(range(len(leaves.data.polygons))),5000)
verts=[];faces=[];uvs=[];uv_source=leaves.data.uv_layers.active
for index in sample:
    face=leaves.data.polygons[index];start=len(verts)
    for li in face.loop_indices:
        vertex=leaves.data.loops[li].vertex_index;verts.append(tuple(leaf_matrix@leaves.data.vertices[vertex].co))
        uvs.append(tuple(uv_source.data[li].uv) if uv_source else (0,0))
    faces.append(tuple(range(start,len(verts))))
mesh=bpy.data.meshes.new('BK_Fir_Needles_Sampled');mesh.from_pydata(verts,[],faces)
layer=mesh.uv_layers.new(name='UVMap')
for i,uv in enumerate(uvs):layer.data[i].uv=uv
for m in leaves.data.materials:mesh.materials.append(m)
needles=bpy.data.objects.new('BK_Fir_Needles',mesh);prototypes.objects.link(needles)
for o in bpy.context.selected_objects:o.select_set(False)
for o in [fir_branch,trunk,needles]:o.select_set(True)
bpy.context.view_layer.objects.active=fir_branch
bpy.ops.object.join();fir_hi=fir_branch;fir_hi.name='BK_Fir_LOD0'

for species,high,asset_id in [('Birch',birch_hi,'7dbc5c1a-23a3-45f0-b25c-f2c692431e7e'),('Fir',fir_hi,'d4c35dba-5fd3-414d-8440-0ef3fd828beb')]:
    high['asset_source']='BlenderKit';high['asset_base_id']=asset_id;high['license']='BlenderKit Royalty Free';high['lod']=0
    high.hide_set(True)
    mid=reduced('BK_'+species+'_LOD1',high,.24,Matrix.Identity(4));mid['asset_base_id']=asset_id;mid['lod']=1;mid.hide_set(True)
    far=reduced('BK_'+species+'_LOD2',mid,.15,Matrix.Identity(4));far['asset_base_id']=asset_id;far['lod']=2;far.hide_set(True)

# Thousands of disconnected twigs impose a floor on Collapse decimation. Keep
# complete branch components by visible surface area, then explicitly preserve
# the original lower stems so branch reduction cannot leave floating crowns.
for species in ['Birch','Fir']:
    high=bpy.data.objects['BK_'+species+'_LOD0'];source_mesh=high.data.copy()
    parents=list(range(len(source_mesh.vertices)))
    def find(vertex):
        while parents[vertex]!=vertex:
            parents[vertex]=parents[parents[vertex]];vertex=parents[vertex]
        return vertex
    for edge in source_mesh.edges:
        a,b=edge.vertices;ra,rb=find(a),find(b)
        if ra!=rb:parents[rb]=ra
    groups={}
    for polygon in source_mesh.polygons:
        group=groups.setdefault(find(polygon.vertices[0]),{'area':0.0,'tris':0,'faces':[]})
        group['area']+=polygon.area;group['tris']+=len(polygon.vertices)-2;group['faces'].append(polygon.index)
    ordered=sorted(groups.values(),key=lambda g:g['area'],reverse=True)
    for lod,target in enumerate([30000 if species=='Birch' else 34000,6500,1100]):
        keep=set();count=0
        for group in ordered:
            if count>=target:break
            keep.update(group['faces']);count+=group['tris']
        mesh=source_mesh.copy();bm=bmesh.new();bm.from_mesh(mesh);bm.faces.ensure_lookup_table()
        bmesh.ops.delete(bm,geom=[f for f in bm.faces if f.index not in keep],context='FACES')
        bmesh.ops.delete(bm,geom=[v for v in bm.verts if not v.link_faces],context='VERTS')
        bm.to_mesh(mesh);bm.free();mesh.update()
        bpy.data.objects['BK_'+species+'_LOD'+str(lod)].data=mesh

def join_data(target,part):
    temporary=bpy.data.objects.new('_LOD_Base_Join',part.copy());scene.collection.objects.link(temporary)
    target.hide_set(False)
    for o in bpy.context.selected_objects:o.select_set(False)
    target.select_set(True);temporary.select_set(True);bpy.context.view_layer.objects.active=target
    bpy.ops.object.join();target.hide_set(True)

mesh=birch.data.copy();bm=bmesh.new();bm.from_mesh(mesh)
bmesh.ops.delete(bm,geom=[f for f in bm.faces if f.calc_center_median().z>4.12],context='FACES')
bmesh.ops.delete(bm,geom=[v for v in bm.verts if not v.link_faces],context='VERTS')
bmesh.ops.remove_doubles(bm,verts=list(bm.verts),dist=.0003);bm.to_mesh(mesh);bm.free()
stem=bpy.data.objects.new('_Original_Birch_Stem',mesh);prototypes.objects.link(stem)
modifier=stem.modifiers.new('Preserved_Stem','DECIMATE');modifier.ratio=.013
bpy.context.view_layer.objects.active=stem
with bpy.context.temp_override(object=stem,active_object=stem):bpy.ops.object.modifier_apply(modifier=modifier.name)
for lod in range(3):
    o=bpy.data.objects['BK_Birch_LOD'+str(lod)];bm=bmesh.new();bm.from_mesh(o.data)
    bmesh.ops.delete(bm,geom=[f for f in bm.faces if f.calc_center_median().z<4.06],context='FACES')
    bmesh.ops.delete(bm,geom=[v for v in bm.verts if not v.link_faces],context='VERTS');bm.to_mesh(o.data);bm.free()
    join_data(o,stem.data)
fir_stem=trunk_source.data.copy();fir_stem.transform(local_world(trunk_source))
for lod in range(3):join_data(bpy.data.objects['BK_Fir_LOD'+str(lod)],fir_stem)
bpy.data.objects.remove(stem,do_unlink=True)

manifest={
    'paz':dict(author='mamont nikita',license='CC-BY-4.0',source=real['source_url'],file=real['source_file']),
    'trees':[
        dict(name='Silver Birch Tree',author='Andrei Petrukovich',asset_base_id='7dbc5c1a-23a3-45f0-b25c-f2c692431e7e',license='BlenderKit Royalty Free'),
        dict(name='A Tree / Douglas Fir Tree',author='Toby Noby',asset_base_id='d4c35dba-5fd3-414d-8440-0ef3fd828beb',license='BlenderKit Royalty Free'),
    ],
    'paint_reference':'https://www.bus2.ru/catalog/2/',
    'lod_polygons':{o.name:len(o.data.polygons) for o in prototypes.objects if o.type=='MESH'},
}
scene['intro_assets_manifest']=json.dumps(manifest,ensure_ascii=False)
text=bpy.data.texts.get('ASSETS_ИСТОЧНИКИ_И_ЛИЦЕНЗИИ') or bpy.data.texts.new('ASSETS_ИСТОЧНИКИ_И_ЛИЦЕНЗИИ')
text.clear();text.write(json.dumps(manifest,ensure_ascii=False,indent=2))
print('ASSETS_READY',json.dumps(manifest['lod_polygons']), 'PAZ meshes',len(source_parts),'wheels',len(wheels))
