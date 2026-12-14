"""Replace the animatic's flat field with a large, dense, asset-based winter forest.

Run once in Blender after upgrade_intro_assets.py. Keeps 110s montage and source
house; samples contact heights and road direction into transport/camera motion.
"""
import bpy
import math
import json
import random
import sys
from pathlib import Path
from mathutils import Vector

sys.path.insert(0,str(Path(__file__).resolve().parent))
import intro_landscape_math as lm

scene=bpy.data.scenes['NOSA_INTRO_REVIEW_110s'];bpy.context.window.scene=scene
scene.frame_set(1)
rng=random.Random(lm.SEED)
archive=next(c for c in scene.collection.children if c.name.startswith('90_'))

def collection(name):
    c=bpy.data.collections.new(name);scene.collection.children.link(c);return c

land=collection('11_Рельеф_440x560м_и_извилистая_дорога')
forest=collection('12_Густой_лес_BlenderKit_инстансы_LOD')

def archive_object(o):
    for c in list(o.users_collection):c.objects.unlink(o)
    archive.objects.link(o)

for o in list(scene.objects):
    if o.type=='EMPTY' and o.name.startswith('Берёза_'):
        for child in list(o.children_recursive):archive_object(child)
        archive_object(o)
    elif o.name.startswith(('Снежная_земля','Обледенелая_дорога','Снежный_вал','Осевая_разметка','Накат_колёс')):archive_object(o)

def mesh_object(name,vertices,faces,material,col=land):
    mesh=bpy.data.meshes.new(name);mesh.from_pydata(vertices,[],faces);mesh.update()
    if material:mesh.materials.append(material)
    o=bpy.data.objects.new(name,mesh);col.objects.link(o)
    for p in mesh.polygons:p.use_smooth=True
    return o

snow=bpy.data.materials['INTRO_Снег'].copy();snow.name='FOREST_Снег_микрорельеф'
nodes=snow.node_tree.nodes;links=snow.node_tree.links
principled=next(n for n in nodes if n.type=='BSDF_PRINCIPLED')
noise=nodes.new('ShaderNodeTexNoise');noise.inputs['Scale'].default_value=2.1;noise.inputs['Detail'].default_value=3
bump=nodes.new('ShaderNodeBump');bump.inputs['Strength'].default_value=.22;bump.inputs['Distance'].default_value=.065
links.new(noise.outputs['Fac'],bump.inputs['Height']);links.new(bump.outputs['Normal'],principled.inputs['Normal'])
principled.inputs['Roughness'].default_value=.88
asphalt=bpy.data.materials['INTRO_Лёд_асфальт'].copy();asphalt.name='FOREST_Асфальт_снег_наледь'
n=asphalt.node_tree.nodes;l=asphalt.node_tree.links;p=next(n for n in n if n.type=='BSDF_PRINCIPLED')
noise=n.new('ShaderNodeTexNoise');noise.inputs['Scale'].default_value=1.5;noise.inputs['Detail'].default_value=4
ramp=n.new('ShaderNodeValToRGB');ramp.color_ramp.elements[0].position=.35;ramp.color_ramp.elements[0].color=(.025,.038,.05,1)
ramp.color_ramp.elements[1].position=.76;ramp.color_ramp.elements[1].color=(.32,.37,.40,1)
l.new(noise.outputs['Fac'],ramp.inputs[0]);l.new(ramp.outputs['Color'],p.inputs['Base Color']);p.inputs['Roughness'].default_value=.35

# 2 m terrain grid, clockwise XY rows fixed to outward +Z normals.
nx,ny=221,281;vertices=[];faces=[]
for j in range(ny):
    y=lm.CENTER[1]-lm.DEPTH/2+j*lm.DEPTH/(ny-1)
    for i in range(nx):
        x=lm.CENTER[0]-lm.WIDTH/2+i*lm.WIDTH/(nx-1);vertices.append((x,y,lm.ground(x,y)))
for j in range(ny-1):
    for i in range(nx-1):
        a=j*nx+i;faces.append((a,a+1,a+1+nx,a+nx))
terrain=mesh_object('Terrain_440x560m',vertices,faces,snow)
terrain['width_m']=lm.WIDTH;terrain['depth_m']=lm.DEPTH;terrain['area_multiplier']=4
terrain['height_min']=min(v[2] for v in vertices);terrain['height_max']=max(v[2] for v in vertices)

def ribbon(name,lanes,ys,point,material):
    vertices=[point(y,lane) for y in ys for lane in lanes];faces=[];w=len(lanes)
    for j in range(len(ys)-1):
        for i in range(w-1):
            a=j*w+i;faces.append((a,a+1,a+1+w,a+w))
    return mesh_object(name,vertices,faces,material)

ys=[-262+i*1.5 for i in range(371)]
road=ribbon('Road_Winding_555m',[-3.6,-2.7,-1.8,-.9,0,.9,1.8,2.7,3.6],ys,lm.ribbon_point,asphalt)
road['width_m']=7.2;road['curve_contract']='intro_landscape_math.road_point'

for sign in [-1,1]:
    def bank_point(y,lane):
        x,py,_=lm.road_point(y,lane*sign)
        bump=max(0,1-abs(lane-4.9)/1.6)*(.35+.20*math.sin(y*.19)**2)
        return x,py,lm.ground(x,py)+bump
    lanes=[3.65,4.0,4.5,5.0,5.7,6.6]
    if sign<0:lanes.reverse()
    ribbon('Road_Снежная_обочина',lanes,ys,bank_point,snow)
mark=bpy.data.materials['INTRO_Снег'].copy();mark.name='Road_Припорошенная_разметка'
for y in range(-255,288,9):
    def mark_point(py,lane):
        x,y,z=lm.ribbon_point(py,lane);return x,y,z+.006
    ribbon('Road_Разметка',[-.055,.055],[y,y+2.7],mark_point,mark)

# Densely planted asset instances: shared mesh data, three silhouette-preserving LODs.
protos={(species,lod):bpy.data.objects['BK_'+species+'_LOD'+str(lod)] for species in ['Birch','Fir'] for lod in range(3)}
counts={};step=5.5
x=lm.CENTER[0]-lm.WIDTH/2+3
while x<lm.CENTER[0]+lm.WIDTH/2-3:
    y=lm.CENTER[1]-lm.DEPTH/2+3
    while y<lm.CENTER[1]+lm.DEPTH/2-3:
        px=x+rng.uniform(-1.6,1.6);py=y+rng.uniform(-1.6,1.6)
        if not lm.excluded_tree(px,py):
            d=lm.road_distance(px,py)
            route_distance=math.hypot(max(0,5-px,px-108),max(0,6-py,py-16))
            proximity=min(d if -230<py<105 else 1000,route_distance)
            lod=0 if proximity<15 else (1 if proximity<40 else 2)
            species='Fir' if rng.random()<.30 else 'Birch';prototype=protos[species,lod]
            o=bpy.data.objects.new('Forest_%s_L%d_%05d'%(species,lod,len(forest.objects)),prototype.data);forest.objects.link(o)
            o.location=(px,py,lm.ground(px,py)-.025)
            width=rng.uniform(.72,1.18);height=rng.uniform(.72,1.30)
            o.scale=(width,width,height);o.rotation_euler=(rng.uniform(-.025,.025),rng.uniform(-.025,.025),rng.uniform(0,math.tau))
            o['forest_asset']=prototype['asset_base_id'];o['lod']=lod
            counts[species+'_LOD'+str(lod)]=counts.get(species+'_LOD'+str(lod),0)+1
        y+=step
    x+=step
forest['seed']=lm.SEED;forest['spacing_m']=step;forest['tree_count']=len(forest.objects);forest['sources']='BlenderKit: Silver Birch Tree + A Tree / Douglas Fir Tree'

def curves(o,path):
    result={}
    if not o.animation_data or not o.animation_data.action:return result
    for layer in o.animation_data.action.layers:
        for strip in layer.strips:
            for bag in strip.channelbags:
                for curve in bag.fcurves:
                    if curve.data_path==path:result[curve.array_index]=curve
    return result

def sample(o,path,frame):
    cs=curves(o,path);default=getattr(o,path)
    return Vector([cs[i].evaluate(frame) if i in cs else default[i] for i in range(3)])

def linear(o):
    for layer in o.animation_data.action.layers:
        for strip in layer.strips:
            for bag in strip.channelbags:
                for curve in bag.fcurves:
                    for point in curve.keyframe_points:point.interpolation='LINEAR'

def interval_keys(keys,frame):
    for i in range(len(keys)-1):
        a,v=keys[i];b,w=keys[i+1]
        if a<=frame<=b:return v+(w-v)*(frame-a)/(b-a)
    return keys[0][1] if frame<keys[0][0] else keys[-1][1]

def frames(start,end,step=6):return sorted(set(list(range(start,end+1,step))+[end]))
bus_y=[(1,-205),(600,-48),(660,-32),(735,-13),(751,-11),(940,-6),(1000,-2.6),(1045,-1),(3300,-1)]
near_y=[(1,230),(540,0),(625,-41),(685,-100),(750,-175),(3300,-240)]
impact_y=[(1,245),(751,65),(940,14),(1000,2.8),(1045,2.5),(3300,2.5)]
transport=[]
for name,path in [('PAZ_STAGING_ROOT',bus_y),('CAR_01_NEAR_MISS',near_y),('CAR_02_NO_HEADLIGHTS',impact_y)]:
    o=scene.objects[name];samples=[]
    for f in frames(1,3300):
        old=sample(o,'location',f);rotation=sample(o,'rotation_euler',f);y=interval_keys(path,f)
        lane=interval_keys([(1,-1.65),(540,-.8),(585,-.1),(610,-1.2),(625,-1.7),(3300,-1.7)],f) if name=='CAR_01_NEAR_MISS' else old.x
        x,py,z=lm.road_point(y,lane)
        rotation.z-=math.atan(lm.road_slope(y))
        if f<=1000:rotation.x+=math.atan((lm.road_z(y+2)-lm.road_z(y-2))/4)*(1 if name=='PAZ_STAGING_ROOT' else -1)
        samples.append((f,(x,py,z+old.z+.065),tuple(rotation)))
    o.animation_data_clear()
    for f,position,rotation in samples:
        o.location=position;o.rotation_euler=rotation;o.keyframe_insert(data_path='location',frame=f);o.keyframe_insert(data_path='rotation_euler',frame=f)
    linear(o);transport.append(o)

distance=0;previous=None;wheel_keys=[]
for f in frames(1,1000):
    p=sample(scene.objects['PAZ_STAGING_ROOT'],'location',f)
    if previous is not None:distance+=(p-previous).length
    previous=p;wheel_keys.append((f,-distance/.52))
for wheel in scene.objects['PAZ3205_MODEL'].children:
    if wheel.get('source_material')=='Color_008':
        wheel.animation_data_clear()
        for f,angle in wheel_keys:wheel.rotation_euler.x=angle;wheel.keyframe_insert(data_path='rotation_euler',frame=f)
        linear(wheel)

# Follow terrain height without changing authored animation clips or actor identities.
for o in list(scene.objects):
    if o.type!='EMPTY' or not o.name.startswith(('SURVIVOR_SLOT_','NPC_0','INFECTED_')):continue
    samples=[]
    key_frames=set(frames(1351,3300))
    for curve in curves(o,'location').values():key_frames.update(round(k.co.x) for k in curve.keyframe_points if k.co.x>=1351)
    for f in sorted(key_frames):
        position=sample(o,'location',f);position.z+=lm.ground(position.x,position.y)+.015;samples.append((f,position))
    for f,position in samples:o.location=position;o.keyframe_insert(data_path='location',frame=f)
    linear(o)

# Checkpoint follows the road's new centreline, keeping its original arrangement.
yaw=-math.atan(lm.road_slope(82));origin=Vector(lm.road_point(82))
from mathutils import Matrix
turn=Matrix.Rotation(yaw,3,'Z')
for o in list(scene.objects):
    if not o.name.startswith(('КПП_','Столб_КПП','Прожектор_КПП','Шлагбаум','Красная_полоса_шлагбаума')):continue
    p=o.location.copy()-Vector((0,82,0));o.location=origin+turn@p;o.rotation_euler.z+=yaw

# Bake each camera on the new geography while preserving the ten montage cuts.
for camera in [o for o in scene.objects if o.type=='CAMERA']:
    if 'shot_start' not in camera:continue
    start,end=int(camera['shot_start']),int(camera['shot_end']);samples=[]
    for f in frames(start,end):
        old=sample(camera,'location',f);rot=sample(camera,'rotation_euler',f)
        if camera.name.startswith('01_'):
            y=interval_keys(bus_y,f);pos=Vector(lm.road_point(y-15,-4.5));pos.z+=5
            target=Vector(lm.road_point(y+4,1.6));target.z+=1.55
        elif camera.name.startswith('02_'):
            y=interval_keys(bus_y,f);pos=Vector(lm.road_point(y-12,-4.7));pos.z+=3.8
            target=Vector(lm.road_point(y+5,1.6));target.z+=1.35
        elif camera.name.startswith('03_'):
            y=7+(f-start)/(end-start)*55;pos=Vector(lm.road_point(y));pos.z+=3.3
            target=Vector(lm.road_point(82));target.z+=2.1
        else:
            from mathutils import Euler
            direction=Euler(tuple(rot)).to_matrix()@Vector((0,0,-1))
            target_y=10 if camera.name.startswith(('05_','06_','07_')) else 15
            ray=(target_y-old.y)/direction.y if abs(direction.y)>.01 else 15
            target=old+direction*max(1,ray);target.z+=lm.ground(target.x,target.y)
            pos=old.copy();pos.z+=lm.ground(target.x,target.y)
            pos.z=max(pos.z,lm.ground(pos.x,pos.y)+1.4)
        samples.append((f,tuple(pos),tuple((target-pos).to_track_quat('-Z','Y').to_euler())))
    camera.animation_data_clear()
    for f,p,r in samples:
        camera.location=p;camera.rotation_euler=r;camera.keyframe_insert(data_path='location',frame=f);camera.keyframe_insert(data_path='rotation_euler',frame=f)
    linear(camera);camera.data.clip_end=1000

branch=scene.objects.get('Ветка_под_снегом')
if branch:branch.location.z=lm.ground(branch.location.x,branch.location.y)+.08
for o in list(scene.objects):
    if o.name.startswith('Обломок_после_удара'):o.location.z=lm.ground(o.location.x,o.location.y)+.08

fog=scene.objects['Метель_дымка'];fog.location=(45,15,20);fog.dimensions=(480,600,70)
flakes=scene.objects['Пурга_ветер'];v=[];f=[]
for i in range(27000):
    x=rng.uniform(-174,264);y=rng.uniform(-264,294);z=lm.ground(x,y)+rng.uniform(.4,31);r=rng.uniform(.012,.036);n=len(v)
    v.extend([(x-r,y,z),(x+r,y,z),(x,y,z+r*2.7)]);f.append((n,n+1,n+2))
m=bpy.data.meshes.new('Пурга_увеличенная_карта');m.from_pydata(v,[],f);m.materials.append(snow);flakes.data=m

scene['landscape_revision']=2
scene['map_width_m']=lm.WIDTH;scene['map_depth_m']=lm.DEPTH;scene['map_area_multiplier']=4
scene['forest_count']=len(forest.objects);scene['forest_lod_counts']=json.dumps(counts)
scene['production_status']='ANIMATIC v02 — supplied PAZ, BlenderKit forest, 4x map, curved road and terrain; Godot integration pending'
scene.frame_set(260)
for area in bpy.context.screen.areas:
    if area.type=='VIEW_3D':
        area.spaces.active.region_3d.view_perspective='CAMERA';area.spaces.active.clip_end=1200
        area.spaces.active.shading.type='MATERIAL';area.spaces.active.overlay.show_overlays=False
text=bpy.data.texts.new('FOREST_V02_РЕЛЬЕФ_И_ДВИЖЕНИЕ')
text.write(json.dumps({'map_m':[lm.WIDTH,lm.DEPTH],'area_multiplier':4,'tree_count':len(forest.objects),'tree_lods':counts,'height_range':[terrain['height_min'],terrain['height_max']],'road_width':7.2,'road_length_y':555,'seed':lm.SEED,'notes':'BlenderKit winter instances, source assets archived, sampled transport/camera/actor heights; final foot IK and Godot runtime pending'},ensure_ascii=False,indent=2))
output=Path(bpy.data.filepath).parent/'Intro_Cutscene_FOREST_v02.blend'
bpy.ops.wm.save_as_mainfile(filepath=str(output))
print('FOREST_SAVED',str(output),'trees',len(forest.objects),'height',terrain['height_min'],terrain['height_max'],'lod',counts)
