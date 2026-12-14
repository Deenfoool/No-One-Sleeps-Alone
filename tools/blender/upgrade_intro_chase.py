"""v04: supplied ambulance and VAZ, continuous chase, blizzard, original-logo title.

Run once in the prepared v03/v04 working copy with the two imported source roots.
Does not overwrite the supplied GLBs, earlier .blend files or gameplay scenes.
"""
import bpy
import bmesh
import math
import random
import json
import sys
from pathlib import Path
from mathutils import Vector,Matrix,Euler
from mathutils.bvhtree import BVHTree

ROOT=Path(__file__).resolve().parents[2]
sys.path.insert(0,str(Path(__file__).resolve().parent))
import intro_landscape_math as land
scene=bpy.data.scenes['NOSA_INTRO_REVIEW_110s'];bpy.context.window.scene=scene
archive=next(c for c in scene.collection.children if c.name.startswith('90_'))
bus=scene.objects['PAZ_STAGING_ROOT'];near=scene.objects['CAR_01_NEAR_MISS'];impact=scene.objects['CAR_02_NO_HEADLIGHTS']
scene.frame_set(1)

def collection(name):
    c=bpy.data.collections.new(name);scene.collection.children.link(c);return c

cars=collection('18_Real_Encounter_Vehicles')
weather=collection('19_Blizzard_Chase')

def move(o,col):
    for c in list(o.users_collection):c.objects.unlink(o)
    col.objects.link(o)

def curves(o):
    if not o.animation_data or not o.animation_data.action:return []
    return [c for layer in o.animation_data.action.layers for strip in layer.strips for bag in strip.channelbags for c in bag.fcurves]

def sample(o,path,f):
    cs={c.array_index:c for c in curves(o) if c.data_path==path};default=getattr(o,path)
    return Vector([cs[i].evaluate(f) if i in cs else default[i] for i in range(3)])

def linear(o):
    for c in curves(o):
        for key in c.keyframe_points:key.interpolation='LINEAR'

def material(name,color,alpha=1):
    m=bpy.data.materials.new(name);m.use_nodes=True;m.diffuse_color=(*color,alpha)
    p=next(n for n in m.node_tree.nodes if n.type=='BSDF_PRINCIPLED');p.inputs['Base Color'].default_value=(*color,1);p.inputs['Roughness'].default_value=.65
    return m

def keyed_visible(o,start,end=3300):
    for f,value in [(1,0),(max(1,start-1),0),(start,1),(end,1),(end+1,0),(3301,0)]:
        o.scale=(value,)*3;o.keyframe_insert(data_path='scale',frame=f)
    for c in curves(o):
        if c.data_path=='scale':
            for key in c.keyframe_points:key.interpolation='CONSTANT'

def create_vehicle(label,parent,length,height=None):
    source=next((o for o in bpy.data.objects if o.get('intro_source_role')==label),None)
    if source is None:
        before=set(bpy.data.objects)
        filename='gazzele_next_ambulance.glb' if label=='GAZ_NEXT' else 'vaz-2101_1970-1980.glb'
        bpy.ops.import_scene.gltf(filepath=str(Path.home()/'Downloads'/filename))
        added=set(bpy.data.objects)-before
        source=next(o for o in added if o.type=='EMPTY' and o.parent not in added and o.name.startswith('Sketchfab'))
        source['intro_source_role']=label
        bpy.context.view_layer.update()
    parts=[o for o in source.children_recursive if o.type=='MESH']
    points=[o.matrix_world@Vector(v) for o in parts for v in o.bound_box]
    low=Vector([min(p[i] for p in points) for i in range(3)]);high=Vector([max(p[i] for p in points) for i in range(3)])
    center=Vector(((low.x+high.x)/2,(low.y+high.y)/2,low.z))
    scale=length/(high.y-low.y);zscale=height/(high.z-low.z) if height else scale
    transform=Matrix.Diagonal((scale,scale,zscale,1))@Matrix.Translation(-center)
    for o in list(parent.children_recursive):move(o,archive)
    root=bpy.data.objects.new(label+'_MODEL',None);cars.objects.link(root);root.parent=parent
    root['source_file']=str(Path.home()/'Downloads'/('gazzele_next_ambulance.glb' if label=='GAZ_NEXT' else 'vaz-2101_1970-1980.glb'))
    root['license']='CC-BY-4.0';root['source_author']='mamont nikita' if label=='GAZ_NEXT' else 'zhe_kan'
    root['source_url']='https://sketchfab.com/3d-models/gazzele-next-ambulance-6388a20ed222465a98baceb84c795760' if label=='GAZ_NEXT' else 'https://sketchfab.com/3d-models/vaz-2101-1970-1980-0118711b3925493a9ed2f07beb79b0f0'
    cache={}
    for i,original in enumerate(parts):
        o=bpy.data.objects.new(label+'_Part_%02d'%i,original.data.copy());cars.objects.link(o);o.parent=root
        o.data.transform(transform@original.matrix_world);o.data.update()
        tags=[]
        for j,old in enumerate(list(o.data.materials)):
            if old.name not in cache:
                m=old.copy();m.name=label+'_'+old.name;cache[old.name]=m
                if m.use_nodes:
                    p=next((n for n in m.node_tree.nodes if n.type=='BSDF_PRINCIPLED'),None)
                    if p:
                        if label=='VAZ2101':p.inputs['Emission Strength'].default_value=0
                        if ('Windows_glass' in old.name) or (label=='GAZ_NEXT' and old.name.split('.')[0] in ['material_7','material_10','material_20']):
                            if p.inputs['Alpha'].is_linked:
                                for link in list(p.inputs['Alpha'].links):m.node_tree.links.remove(link)
                            p.inputs['Alpha'].default_value=.22 if label=='GAZ_NEXT' else .26
                            modes=[e.identifier for e in m.bl_rna.properties['surface_render_method'].enum_items]
                            if 'BLENDED' in modes:m.surface_render_method='BLENDED'
                            p.inputs['Roughness'].default_value=.14;p.inputs['Metallic'].default_value=.05
            o.data.materials[j]=cache[old.name];tags.append(old.name)
        o['supplied_model']=label;o['source_materials']='|'.join(tags)
    for o in [source]+list(source.children_recursive):move(o,archive)
    root['mesh_count']=len(parts);root['length_m']=length
    return root

gaz=create_vehicle('GAZ_NEXT',near,6.15)
vaz=create_vehicle('VAZ2101',impact,4.07,1.44)

# The ambulance keeps two real headlight beams; the approaching VAZ has none.
for x in [-.73,.73]:
    data=bpy.data.lights.new('GAZ_NEXT_Headlamp','SPOT');data.energy=950;data.color=(.86,.91,1);data.spot_size=.65;data.spot_blend=.5
    o=bpy.data.objects.new('GAZ_NEXT_Headlamp',data);cars.objects.link(o);o.parent=near;o.location=(x,-2.87,.86);o.rotation_euler=(-math.pi/2,0,0);o['light_role']='headlamp'

def crush(point):
    x,y,z=point;t=max(0,min(1,(-y-.65)/(2.04-.65)));w=t*t*(3-2*t)
    return Vector((x*(1-.12*w)+.035*w*math.sin(z*13),y+.82*w,z+.20*w*math.sin((y+2.06)*5)-.07*w))

for o in vaz.children:
    if o.type!='MESH' or 'Tire' in o['source_materials']:continue
    basis=o.shape_key_add(name='Basis');key=o.shape_key_add(name='Crash_CrumpledNose')
    for i,v in enumerate(basis.data):key.data[i].co=crush(v.co)
    for f,value in [(1,0),(936,0),(942,1),(3300,1)]:key.value=value;key.keyframe_insert(data_path='value',frame=f)

glass=next(o for o in vaz.children if 'Windows_glass' in o.get('source_materials',''))
bvh=BVHTree.FromPolygons([v.co.copy() for v in glass.data.vertices],[tuple(p.vertices) for p in glass.data.polygons])
crackmat=material('VAZ2101_CrackEdges',(.24,.32,.34))
for j in range(14):
    angle=j*math.tau/14;points=[]
    for k in range(1,9):
        x=.26+math.cos(angle)*k*.055;z=1.16+math.sin(angle)*k*.045
        p,_,_,_=bvh.ray_cast(Vector((x,-3,z)),Vector((0,1,0)),3)
        if p is None:break
        points.append(crush(p+Vector((0,-.002,0))))
    if len(points)<2:continue
    d=bpy.data.curves.new('VAZ_Windscreen_Crack','CURVE');d.dimensions='3D';d.bevel_depth=.0013;d.bevel_resolution=0
    sp=d.splines.new('POLY');sp.points.add(len(points)-1)
    for p,value in zip(sp.points,points):p.co=(*value,1)
    d.materials.append(crackmat);o=bpy.data.objects.new('VAZ_Windscreen_Crack',d);cars.objects.link(o);o.parent=vaz;keyed_visible(o,937)

# One horizon-stable chase camera, with no collision insert or roll inheritance.
data=bpy.data.cameras.new('Chase_Opening_Camera');data.lens=34;data.clip_end=1000
chase=bpy.data.objects.new('Chase_Opening_Camera',data);scene.collection.objects.link(chase)
chase['shot_start']=1;chase['shot_end']=1350;chase['anchor']='PAZ_STAGING_ROOT';chase['follow_mode']='translation + heading, stable horizon, no body roll'
for f in list(range(1,1351,2))+[1350]:
    anchor=sample(bus,'location',f);yaw=sample(bus,'rotation_euler',f).z
    forward=Vector((-math.sin(yaw),math.cos(yaw),0))
    p=anchor-forward*10.5;p.z=land.ground(anchor.x,anchor.y)+6.5
    target=anchor+forward*2.7;target.z=land.ground(anchor.x,anchor.y)+1.4
    chase.location=p;chase.rotation_euler=(target-p).to_track_quat('-Z','Y').to_euler()
    chase.keyframe_insert(data_path='location',frame=f);chase.keyframe_insert(data_path='rotation_euler',frame=f)
linear(chase)
for marker in scene.timeline_markers:
    if marker.frame==1:marker.camera=chase
    elif marker.frame in [751,1051] and marker.camera:marker.camera=None
scene['opening_camera']='Chase_Opening_Camera';scene['opening_camera_end']=1350

# Strong gusting fog and dense close/middle snow. Thin streaks, not opaque blobs.
fog=bpy.data.materials['INTRO_Метель_объём'];volume=next(n for n in fog.node_tree.nodes if n.type=='PRINCIPLED_VOLUME')
for f,value in [(1,.026),(180,.041),(360,.028),(540,.044),(750,.034),(936,.048),(1100,.039),(1350,.036),(1400,.030),(1950,.038),(2600,.033),(3300,.027)]:
    volume.inputs['Density'].default_value=value;volume.inputs['Density'].keyframe_insert(data_path='default_value',frame=f)

snow=bpy.data.materials.new('Blizzard_WhiteStreaks');snow.use_nodes=True;n=snow.node_tree.nodes;n.clear()
out=n.new('ShaderNodeOutputMaterial');mix=n.new('ShaderNodeMixShader');transparent=n.new('ShaderNodeBsdfTransparent');emission=n.new('ShaderNodeEmission')
emission.inputs['Color'].default_value=(.61,.72,.84,1);emission.inputs['Strength'].default_value=1.1;mix.inputs[0].default_value=.65
snow.node_tree.links.new(transparent.outputs[0],mix.inputs[1]);snow.node_tree.links.new(emission.outputs[0],mix.inputs[2]);snow.node_tree.links.new(mix.outputs[0],out.inputs['Surface'])
modes=[e.identifier for e in snow.bl_rna.properties['surface_render_method'].enum_items]
if 'BLENDED' in modes:snow.surface_render_method='BLENDED'
rng=random.Random(74104)
for layer,(count,near_z,far_z,period) in enumerate([(1800,-3,-20,43),(4000,-7,-43,67),(6500,-15,-67,91)]):
    verts=[];faces=[]
    for i in range(count):
        x=rng.uniform(-22,22);y=rng.uniform(-13,13);z=rng.uniform(far_z,near_z);width=rng.uniform(.009,.030);length=rng.uniform(.0675,.285)
        start=len(verts);verts.extend([(x,y,z),(x+width,y+width,z),(x-length*.8,y-length*.35,z+.005)]);faces.append((start,start+1,start+2))
    mesh=bpy.data.meshes.new('Blizzard_Layer_%d'%layer);mesh.from_pydata(verts,[],faces);mesh.materials.append(snow)
    o=bpy.data.objects.new('Blizzard_Chase_Layer_%d'%layer,mesh);weather.objects.link(o);o.parent=chase
    for f,p in [(1,(0,0,0)),(period+1,(-17,-6,-2))]:o.location=p;o.keyframe_insert(data_path='location',frame=f)
    linear(o)
    for curve in curves(o):curve.modifiers.new('CYCLES')
    for f,value in [(1,1),(1350,1),(1351,0),(3300,0)]:o.scale=(value,)*3;o.keyframe_insert(data_path='scale',frame=f)
    for curve in curves(o):
        if curve.data_path=='scale':
            for point in curve.keyframe_points:point.interpolation='CONSTANT'
    o['snow_layer_count']=count;o['wind_period_frames']=period
worldflakes=scene.objects['Пурга_ветер'];worldflakes.data.materials.clear();worldflakes.data.materials.append(snow)
for curve in curves(worldflakes):
    if curve.data_path=='location':
        last=curve.keyframe_points[-1]
        if curve.array_index==0:last.co.y=-20
        elif curve.array_index==2:last.co.y=-8

# Original JPEG RGB + generated alpha cutout: the user's artwork is not retyped.
logo_source=ROOT/'assets/cinematics/intro/title_original.jpg';logo_mask=ROOT/'assets/cinematics/intro/title_cutout.png'
rgb=bpy.data.images.load(str(logo_source),check_existing=True);mask=bpy.data.images.load(str(logo_mask),check_existing=True)
rgb.pack();mask.pack()
scene.use_nodes=True;tree=scene.node_tree;nodes=tree.nodes;links=tree.links
render=next(n for n in nodes if n.type=='R_LAYERS');fade=next(n for n in nodes if n.type=='MIX_RGB')
image_node=nodes.new('CompositorNodeImage');image_node.name='USER_TITLE_ORIGINAL_RGB';image_node.image=rgb
mask_node=nodes.new('CompositorNodeImage');mask_node.name='USER_TITLE_ALPHA_CUTOUT';mask_node.image=mask
opacity=nodes.new('CompositorNodeValue');opacity.name='USER_TITLE_OPACITY'
for f,value in [(1,0),(1070,0),(1100,1),(1318,1),(1338,0),(3300,0)]:opacity.outputs[0].default_value=value;opacity.outputs[0].keyframe_insert(data_path='default_value',frame=f)
multiply=nodes.new('CompositorNodeMath');multiply.operation='MULTIPLY';links.new(mask_node.outputs['Alpha'],multiply.inputs[0]);links.new(opacity.outputs[0],multiply.inputs[1])
alpha=nodes.new('CompositorNodeSetAlpha');modes=[i.identifier for i in alpha.bl_rna.properties['mode'].enum_items]
if 'REPLACE_ALPHA' in modes:alpha.mode='REPLACE_ALPHA'
links.new(image_node.outputs['Image'],alpha.inputs['Image']);links.new(multiply.outputs[0],alpha.inputs['Alpha'])
scale=nodes.new('CompositorNodeScale');spaces=[i.identifier for i in scale.bl_rna.properties['space'].enum_items]
if 'RENDER_SIZE' in spaces:scale.space='RENDER_SIZE'
if hasattr(scale,'frame_method'):
    methods=[i.identifier for i in scale.bl_rna.properties['frame_method'].enum_items]
    if 'FIT' in methods:scale.frame_method='FIT'
premul=nodes.new('CompositorNodePremulKey');premul.name='TITLE_RGB_PREMULTIPLY'
mappings=[i.identifier for i in premul.bl_rna.properties['mapping'].enum_items]
if 'STRAIGHT_TO_PREMUL' in mappings:premul.mapping='STRAIGHT_TO_PREMUL'
links.new(alpha.outputs['Image'],premul.inputs['Image']);links.new(premul.outputs['Image'],scale.inputs['Image'])
transform=nodes.new('CompositorNodeTransform');transform.inputs['Scale'].default_value=.74;links.new(scale.outputs['Image'],transform.inputs['Image'])
over=nodes.new('CompositorNodeAlphaOver');over.inputs[0].default_value=1;links.new(render.outputs['Image'],over.inputs[1]);links.new(transform.outputs['Image'],over.inputs[2]);links.new(over.outputs[0],fade.inputs[1])
old=scene.objects.get('Название_игры')
if old:move(old,archive)
scene['title_rgb_source']=str(logo_source);scene['title_alpha_source']=str(logo_mask)
scene['title_method']='Original user JPEG colors, transparent imagegen alpha, fitted compositor overlay'
scene['chase_revision']=4
# Reground the tree moved for the previous crash shot at its new XY position.
for col in bpy.data.collections:
    if len(col.objects)>=7500:
        for tree in col.objects:
            tree.location.z=land.ground(tree.location.x,tree.location.y)-.025
scene['production_status']='ANIMATIC v04 — supplied GAZ/VAZ, continuous opening chase, strong blizzard, user logo; occupied vehicles in companion authoring stage'
scene.frame_set(260);scene.camera=chase
bpy.ops.wm.save_as_mainfile(filepath=str(Path(bpy.data.filepath).with_name('Intro_Cutscene_CHASE_v04.blend')))
print('CHASE_V04_READY','GAZ',gaz['mesh_count'],'VAZ',vaz['mesh_count'],'camera',chase.name)
