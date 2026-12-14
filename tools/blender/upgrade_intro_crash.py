"""Blender 4.4: authored deformation, trip rollover, glass and debris for v03.

Run once on v02 working copy. Original downloaded GLB and v02 stay untouched.
No rigid-body cache, add-on, driver or paid asset is needed for playback.
"""
import bpy
import bmesh
import math
import random
import json
import sys
from pathlib import Path
from mathutils import Vector, Matrix, Euler
from mathutils.bvhtree import BVHTree

sys.path.insert(0,str(Path(__file__).resolve().parent))
import intro_landscape_math as land
import intro_crash_math as cm

scene=bpy.data.scenes['NOSA_INTRO_REVIEW_110s'];bpy.context.window.scene=scene
scene.frame_set(935)
I=cm.IMPACT;HIT=cm.SIDE_HIT
rng=random.Random(3205)
bus=scene.objects['PAZ_STAGING_ROOT'];model=scene.objects['PAZ3205_MODEL'];car=scene.objects['CAR_02_NO_HEADLIGHTS']

def collection(name):
    c=bpy.data.collections.new(name);scene.collection.children.link(c);return c

damage_col=collection('13_CRASH_Damage_Glass')
debris_col=collection('14_CRASH_Debris_Baked')
effects_col=collection('15_CRASH_Snow_Tracks')
review_col=collection('16_CRASH_Review_Cameras')

def material(name,color,rough=.6,metal=0,alpha=1):
    m=bpy.data.materials.new(name);m.use_nodes=True;m.diffuse_color=(*color,alpha)
    p=next(n for n in m.node_tree.nodes if n.type=='BSDF_PRINCIPLED')
    p.inputs['Base Color'].default_value=(*color,1);p.inputs['Roughness'].default_value=rough;p.inputs['Metallic'].default_value=metal;p.inputs['Alpha'].default_value=alpha
    if alpha<1:
        modes=[i.identifier for i in m.bl_rna.properties['surface_render_method'].enum_items]
        if 'BLENDED' in modes:m.surface_render_method='BLENDED'
    return m

metal=material('CRASH_BareSteel',(.17,.18,.18),.58,.65)
scratch=material('CRASH_ScrapedPaint',(.26,.26,.22),.8,.4)
glass_edge=material('CRASH_FractureEdges',(.23,.35,.37),.19,.25,alpha=.72)
glass_shard=material('CRASH_SafetyGlassShards',(.18,.31,.33),.16,.22,alpha=.6)
tracks_mat=material('CRASH_CompactedSnow',(.095,.12,.135),.85)
black=material('CRASH_Cavity',(.012,.017,.019),.9)

def all_curves(o):
    if not o.animation_data or not o.animation_data.action:return []
    return [c for layer in o.animation_data.action.layers for strip in layer.strips for bag in strip.channelbags for c in bag.fcurves]

def sample(o,path,f):
    curves={c.array_index:c for c in all_curves(o) if c.data_path==path};default=getattr(o,path)
    return Vector([curves[i].evaluate(f) if i in curves else default[i] for i in range(3)])

def interpolation(o,kind='LINEAR'):
    for c in all_curves(o):
        for key in c.keyframe_points:key.interpolation=kind

def reveal(o,birth):
    for f,scale in [(1,0),(birth-1,0),(birth,1),(3300,1)]:
        o.scale=(scale,scale,scale);o.keyframe_insert(data_path='scale',frame=f)
    interpolation(o,'CONSTANT');o['visible_from_frame']=birth

def active_until(o,end):
    for f,scale in [(1,1),(end-1,1),(end,0),(3300,0)]:
        o.scale=(scale,scale,scale);o.keyframe_insert(data_path='scale',frame=f)
    interpolation(o,'CONSTANT');o['intact_until_frame']=end

def mesh_object(name,verts,faces,mat,col,parent=None):
    mesh=bpy.data.meshes.new(name);mesh.from_pydata(verts,[],faces);mesh.update()
    if mat:mesh.materials.append(mat)
    o=bpy.data.objects.new(name,mesh);col.objects.link(o)
    if parent:o.parent=parent
    return o

def polyline(name,points,radius,mat,col=damage_col,parent=None):
    if len(points)<2:return None
    data=bpy.data.curves.new(name,'CURVE');data.dimensions='3D';data.resolution_u=1;data.bevel_depth=radius;data.bevel_resolution=0
    spline=data.splines.new('POLY');spline.points.add(len(points)-1)
    for p,v in zip(spline.points,points):p.co=(*v,1)
    data.materials.append(mat);o=bpy.data.objects.new(name,data);col.objects.link(o)
    if parent:o.parent=parent
    return o

def cube(name,at,size,mat,col=damage_col,parent=None):
    bpy.ops.mesh.primitive_cube_add(size=1);o=bpy.context.object;o.name=name
    for c in list(o.users_collection):c.objects.unlink(o)
    col.objects.link(o);o.dimensions=size;bpy.ops.object.transform_apply(location=False,rotation=False,scale=True)
    if parent:o.parent=parent
    o.location=at;o.data.materials.append(mat);return o

# Archive the old arbitrary chips. New debris is born at the actual contacts.
archive=next(c for c in scene.collection.children if c.name.startswith('90_'))
for o in list(scene.objects):
    if o.name.startswith('Обломок_после_удара'):
        for c in list(o.users_collection):c.objects.unlink(o)
        archive.objects.link(o)

# Keep pre-crash travel through the first near-miss; alter only the final approach.
pre_bus=[(f,tuple(sample(bus,'location',f)),tuple(sample(bus,'rotation_euler',f))) for f in range(1,650)]
pre_car=[(f,tuple(sample(car,'location',f)),tuple(sample(car,'rotation_euler',f))) for f in range(1,751)]

source_body=next(o for o in model.children if o.get('source_material')=='FrontColor' and len(o.data.vertices)>60000)
proxy_mesh=bmesh.new()
for v in source_body.data.vertices:proxy_mesh.verts.new(v.co)
hull=bmesh.ops.convex_hull(proxy_mesh,input=list(proxy_mesh.verts))
hull_vertices={v for element in hull['geom'] if isinstance(element,bmesh.types.BMFace) for v in element.verts}
proxy=[v.co.copy() for v in hull_vertices];proxy_mesh.free()
for x in [-1.245,1.245]:
    for y in [-1.415,2.27]:
        for k in range(12):proxy.append(Vector((x,y+math.sin(k*math.tau/12)*.522,.52+math.cos(k*math.tau/12)*.522)))

def bus_pose(frame):
    y=cm.progress(frame);roll=cm.roll(frame);yaw=cm.yaw(frame)
    rotation=Euler((cm.pitch(frame),roll,yaw),'XYZ');R=rotation.to_matrix()
    x,py,z=land.road_point(y,cm.lane(frame))
    # Rise around the tripping side, rather than rotating about the body centre.
    normal=Vector((math.cos(yaw),math.sin(yaw),0));shift=1.10*(1-math.cos(roll))
    x+=normal.x*shift;py+=normal.y*shift
    support=-100
    front=cm.smooth(I,I+10,frame);side=cm.smooth(HIT-3,HIT+8,frame)
    for original in proxy:
        a=Vector(cm.front_damage(original));p=original.lerp(a,front);p=p.lerp(Vector(cm.side_damage(p)),side)
        r=R@p;support=max(support,cm.surface(x+r.x,py+r.y)-r.z+.012)
    blend=cm.smooth(I+8,I+22,frame);z=(z+.065)*(1-blend)+support*blend
    return Vector((x,py,z)),rotation

def bus_matrix(frame):
    p,r=bus_pose(frame);return Matrix.Translation(p)@r.to_matrix().to_4x4()

bus.animation_data_clear()
for f,p,r in pre_bus:
    bus.location=p;bus.rotation_euler=r;bus.keyframe_insert(data_path='location',frame=f);bus.keyframe_insert(data_path='rotation_euler',frame=f)
for f in list(range(650,1081))+[1351,3300]:
    p,r=bus_pose(f);bus.location=p;bus.rotation_euler=r;bus.keyframe_insert(data_path='location',frame=f);bus.keyframe_insert(data_path='rotation_euler',frame=f)
interpolation(bus)
car.animation_data_clear()
for f,p,r in pre_car:
    car.location=p;car.rotation_euler=r;car.keyframe_insert(data_path='location',frame=f);car.keyframe_insert(data_path='rotation_euler',frame=f)
for f in list(range(751,1081))+[1351,3300]:
    y=cm.car_progress(f);x,py,z=land.road_point(y,cm.car_lane(f))
    yaw=-math.atan(land.road_slope(y))+cm.eased([(751,0),(936,0),(944,-.16),(960,-.70),(990,-1.15)],f)
    car.location=(x,py,z+.065);car.rotation_euler=(math.radians(cm.eased([(751,0),(936,0),(940,5),(950,-2),(970,0)],f)),0,yaw)
    car.keyframe_insert(data_path='location',frame=f);car.keyframe_insert(data_path='rotation_euler',frame=f)
interpolation(car)

# Continuous relative shape keys keep paint, UVs and the supplied model editable.
body_parts=[o for o in model.children if o.type=='MESH' and o.get('source_material') not in ['Color_008','material_20','Translucent_Glass_Gray']]
for o in body_parts:
    o.data=o.data.copy();basis=o.shape_key_add(name='Basis');front=o.shape_key_add(name='Crash_Frontal');side=o.shape_key_add(name='Crash_RightSide')
    for i,vertex in enumerate(basis.data):
        p=vertex.co;front.data[i].co=cm.front_damage(p);side.data[i].co=cm.side_damage(p)
        if o.get('source_material') in ['material_16','material_19'] and p.x>1:side.data[i].co.x=.94+(p.x-1.4)*.1
    for key,events in [(front,[(1,0),(I,0),(I+8,1),(3300,1)]),(side,[(1,0),(HIT-3,0),(HIT+8,1),(3300,1)])]:
        for f,value in events:key.value=value;key.keyframe_insert(data_path='value',frame=f)
    o['crash_deformation']='frontal compression then right-side contact; independent relative keys'

# Split, tessellate and damage the combined glass without touching the source GLB.
intact=next(o for o in model.children if o.get('source_material')=='material_20')
glass_data=intact.data.copy();bm=bmesh.new();bm.from_mesh(glass_data)
bmesh.ops.remove_doubles(bm,verts=list(bm.verts),dist=.002)
bmesh.ops.subdivide_edges(bm,edges=list(bm.edges),cuts=3,use_grid_fill=True)
bmesh.ops.triangulate(bm,faces=list(bm.faces));bm.to_mesh(glass_data);bm.free();glass_data.update()
glass_bvh=BVHTree.FromPolygons([v.co.copy() for v in intact.data.vertices],[tuple(p.vertices) for p in intact.data.polygons])
active_until(intact,I+1)

def front_hole(p):
    return p.y>3 and ((p.x+.54)/.29)**2+((p.z-2.10)/.30)**2<1+.16*math.sin(p.x*53+p.z*31)

def ground_side_hole(p):
    if p.x>1.10 and -3.0<p.y<2.9 and 1.76<p.z<2.51:
        return math.sin(p.y*37+p.z*19)>.0 or 1.86<p.z<2.39
    return p.x<-1.06 and -2.8<p.y<-1.5 and 1.8<p.z<2.4

for stage,birth in [(1,I+1),(2,HIT)]:
    mesh=glass_data.copy();bm=bmesh.new();bm.from_mesh(mesh)
    bmesh.ops.delete(bm,geom=[f for f in bm.faces if front_hole(f.calc_center_median()) or (stage==2 and ground_side_hole(f.calc_center_median()))],context='FACES')
    bmesh.ops.delete(bm,geom=[v for v in bm.verts if not v.link_faces],context='VERTS')
    bm.to_mesh(mesh);bm.free()
    for v in mesh.vertices:
        v.co=cm.front_damage(v.co)
        if stage==2:v.co=cm.side_damage(v.co)
    o=bpy.data.objects.new('CrashGlass_Impact' if stage==1 else 'CrashGlass_GroundContact',mesh);damage_col.objects.link(o);o.parent=model
    reveal(o,birth)
    if stage==1:
        for f,value in [(HIT-1,1),(HIT,0),(3300,0)]:o.scale=(value,)*3;o.keyframe_insert(data_path='scale',frame=f)
        interpolation(o,'CONSTANT')

def windshield_point(x,z):
    point,normal,_,_=glass_bvh.ray_cast(Vector((x,4,z)),Vector((0,-1,0)),1.3)
    if point is None or point.y<3:return None
    if front_hole(point):return None
    return Vector(cm.front_damage(point+Vector((0,.003,0))))

for center_x,center_z in [(-.54,2.10),(.63,2.23)]:
    for j in range(13):
        angle=j*math.tau/13+rng.uniform(-.10,.10);points=[]
        for k in range(1,11):
            radius=k*.075;wobble=rng.uniform(-.018,.018);x=center_x+math.cos(angle)*radius+wobble;z=center_z+math.sin(angle)*radius+wobble
            p=windshield_point(x,z)
            if p is None:
                if len(points)>1:break
                continue
            points.append(p)
        o=polyline('Windshield_RadialCrack',points,.0015,glass_edge,parent=model)
        if o:reveal(o,I+1)
    for radius in [.34,.48]:
        current=[]
        for k in range(37):
            a=k*math.tau/36;r=radius*rng.uniform(.92,1.08);p=windshield_point(center_x+math.cos(a)*r,center_z+math.sin(a)*r)
            if p is None:
                o=polyline('Windshield_WebCrack',current,.0011,glass_edge,parent=model)
                if o:reveal(o,I+1)
                current=[]
            else:current.append(p)
        o=polyline('Windshield_WebCrack',current,.0011,glass_edge,parent=model)
        if o:reveal(o,I+1)

# Bent frame edges and long paint scrapes on the side that meets the ground.
for i in range(28):
    y=rng.uniform(-3.1,2.8);z=rng.uniform(.7,2.75);length=rng.uniform(.13,.75)
    points=[cm.side_damage(cm.front_damage((1.29,y+t*length,z+.01*math.sin(t*8)))) for t in [0,.25,.5,.75,1]]
    o=polyline('Bus_GroundScrape',points,rng.uniform(.002,.006),scratch,parent=model)
    if o:reveal(o,HIT)
for i in range(8):
    points=[cm.front_damage((-1.0+i*.25,3.51,.85+t*.43)) for t in [0,.25,.5,.75,1]]
    o=polyline('Front_ExposedMetal_Fold',points,.005,metal,parent=model)
    if o:reveal(o,I+4)

# The old sedan becomes a subdivided, buckled nose rather than a rigid box.
def car_crush(p):
    x,y,z=p;w=cm.smooth(.65,2.06,-y)
    return Vector((x*(1-.12*w)+.035*w*math.sin(z*13),y+.86*w,z+.28*w*math.sin((y+2.1)*5)-.08*w))

for o in list(car.children_recursive):
    if o.type!='MESH' or 'колесо' in o.name:continue
    o.data=o.data.copy();bm=bmesh.new();bm.from_mesh(o.data);bmesh.ops.subdivide_edges(bm,edges=list(bm.edges),cuts=6,use_grid_fill=True);bm.to_mesh(o.data);bm.free()
    base=o.shape_key_add(name='Basis');key=o.shape_key_add(name='Crash_CrumpledNose')
    for i,v in enumerate(base.data):key.data[i].co=car_crush(v.co+o.location)-o.location
    for f,value in [(1,0),(I,0),(I+6,1),(3300,1)]:key.value=value;key.keyframe_insert(data_path='value',frame=f)
hood=cube('Car_BuckledHood',(0,0,0),(1.6,1.05,.035),next(o for o in car.children if o.type=='MESH' and 'кузов' in o.name).data.materials[0],parent=car)
hood.data.transform(Matrix.Translation((0,-1.48,1.12)))
bm=bmesh.new();bm.from_mesh(hood.data);bmesh.ops.subdivide_edges(bm,edges=list(bm.edges),cuts=8,use_grid_fill=True);bm.to_mesh(hood.data);bm.free()
base=hood.shape_key_add(name='Basis');key=hood.shape_key_add(name='Crash_BuckledHood')
for i,v in enumerate(base.data):key.data[i].co=car_crush(v.co)
for f,value in [(1,0),(I,0),(I+6,1),(3300,1)]:key.value=value;key.keyframe_insert(data_path='value',frame=f)
for x in [-.73,.73]:
    o=polyline('Car_WindowPillar',[(x,-1.20,1.10),(x,-.76,1.68),(x,.65,1.68),(x,.88,1.10)],.025,metal,parent=car)
for i in range(12):
    angle=i*math.tau/12;points=[]
    for k in range(1,7):
        x=-.34+math.cos(angle)*k*.08;z=1.38+math.sin(angle)*k*.06
        if abs(x)>.74 or not 1.12<z<1.65:break
        points.append(car_crush((x,-1.258,z)))
    o=polyline('Car_WindscreenCrack',points,.0018,glass_edge,parent=car)
    if o:reveal(o,I+1)

# Headlight power loss and a bent, damaged front axle accompany the contact.
for o in model.children:
    if o.get('source_material')=='Color_008':
        for curve in list(all_curves(o)):
            if curve.data_path=='rotation_euler' and curve.array_index==0:
                stopped=curve.evaluate(I)
                for index in reversed(range(len(curve.keyframe_points))):
                    if curve.keyframe_points[index].co.x>I:curve.keyframe_points.remove(curve.keyframe_points[index],fast=True)
                curve.update()
                o.rotation_euler.x=stopped;o.keyframe_insert(data_path='rotation_euler',frame=I);o.keyframe_insert(data_path='rotation_euler',frame=3300)
        if o.location.y>1.7:
            for f,angle in [(1,0),(I,0),(I+7,-.19 if o.location.x<0 else -.10),(3300,-.19 if o.location.x<0 else -.10)]:o.rotation_euler.z=angle;o.keyframe_insert(data_path='rotation_euler',frame=f)
for o in list(scene.objects):
    if o.type=='LIGHT' and o.parent==bus:
        o.data.animation_data_clear()
        events=[(1,1100),(I,1100),(I+1,0),(3300,0)] if o.location.x<0 else [(1,1100),(I,1100),(I+3,500),(I+4,0),(I+6,260),(I+8,0),(3300,0)]
        for f,power in events:o.data.energy=power;o.data.keyframe_insert(data_path='energy',frame=f)

def ballistic(o,birth,start,velocity,spin):
    position=Vector(start);v=Vector(velocity);rotation=Vector((0,0,0));dt=1/60;rest=False
    radius=max((vertex.co.length for vertex in o.data.vertices),default=.03)*.22
    reveal(o,birth)
    for step in range(181):
        f=birth+step/2
        if not rest:
            v.z-=9.81*dt;position+=v*dt;rotation+=Vector(spin)*dt
            floor=cm.surface(position.x,position.y)+radius+.006
            if position.z<floor:
                position.z=floor;v.z=abs(v.z)*.18;v.x*=.50;v.y*=.50
                if v.length<.28 or step>110:rest=True
        if step%4==0 or rest:
            o.location=position;o.rotation_euler=rotation;o.keyframe_insert(data_path='location',frame=f);o.keyframe_insert(data_path='rotation_euler',frame=f)
        if rest:break
    # Place final shards flat on the actual road/snow, with no pending simulation.
    o.rotation_euler=(0,0,rotation.z);o.location=(position.x,position.y,cm.surface(position.x,position.y)+.009)
    for f in [birth+94,3300]:o.keyframe_insert(data_path='location',frame=f);o.keyframe_insert(data_path='rotation_euler',frame=f)
    interpolation(o);o['debris_birth']=birth;o['debris_settled']=birth+94;o['ground_contact']='baked ballistic with gravity, damping and terrain contact'

for i in range(128):
    side=i>=28;birth=(HIT if side else I+1)+rng.randint(0,4)
    local=Vector((1.23,rng.uniform(-2.8,2.7),rng.uniform(1.85,2.5))) if side else Vector((rng.uniform(-.86,-.18),3.37,rng.uniform(1.86,2.4)))
    local=Vector(cm.front_damage(local));local=Vector(cm.side_damage(local)) if side else local
    matrix=bus_matrix(birth);center=matrix@local
    size=rng.uniform(.018,.075) if side else rng.uniform(.025,.11)
    points=[(-size,-size*.5,0),(size*.9,-size*.65,0),(size*.6,size*.75,0),(-size*.35,size,0)]
    o=mesh_object('SafetyGlass_FlyingShard_%03d'%i,points,[(0,1,2,3)],glass_shard,debris_col)
    direction=matrix.to_3x3()@Vector((rng.uniform(.5,2.7) if side else rng.uniform(-1.5,1),rng.uniform(-2,1),rng.uniform(.2,2.2)))
    direction+=Vector((.4,.7,0))
    ballistic(o,birth,center,direction,(rng.uniform(-8,8),rng.uniform(-8,8),rng.uniform(-7,7)))
for i in range(14):
    birth=I+rng.randint(2,8);local=Vector((rng.uniform(-.9,.4),3.35,rng.uniform(.72,1.2)))
    center=bus_matrix(birth)@Vector(cm.front_damage(local));size=rng.uniform(.035,.13)
    o=mesh_object('Front_PlasticMetal_Chip_%02d'%i,[(-size,-size,0),(size,-size*.5,.008),(size*.4,size,.015),(-size*.8,size*.5,0)],[(0,1,2,3)],metal if i<5 else black,debris_col)
    ballistic(o,birth,center,Vector((rng.uniform(-3,1),rng.uniform(1,3),rng.uniform(.4,2.5))),(4,7,5))

# Skid/side scrape strips grow as the vehicle reaches each point.
def ground_strip(name,a,b,width,birth):
    direction=Vector((b.x-a.x,b.y-a.y,0))
    if direction.length<.01:return
    normal=Vector((-direction.y,direction.x,0)).normalized()*width/2
    points=[]
    for p in [a-normal,a+normal,b+normal,b-normal]:points.append((p.x,p.y,cm.surface(p.x,p.y)+.008))
    o=mesh_object(name,points,[(0,1,2,3)],tracks_mat,effects_col);reveal(o,birth)
for local_x in [-1.08,1.08]:
    previous=None
    for f in range(I-14,HIT+13,3):
        point=bus_matrix(f)@Vector((local_x,2.27,0))
        if previous is not None:ground_strip('Bus_Skid_Track',previous,point,.19 if f<HIT-10 else .28,f)
        previous=point
previous=None
for f in range(HIT-6,1060,3):
    point=bus_matrix(f)@Vector((1.27,0,1.65))
    if previous is not None:ground_strip('Body_Snow_Gouge',previous,point,.62,f)
    previous=point

# A small, short-lived snow plume at the tripping bank, no explosion/fire.
volume=bpy.data.materials.new('CRASH_SnowPlume_Volume');volume.use_nodes=True;nodes=volume.node_tree.nodes;nodes.clear()
out=nodes.new('ShaderNodeOutputMaterial');density=nodes.new('ShaderNodeVolumePrincipled');density.inputs['Color'].default_value=(.55,.65,.75,1)
noise=nodes.new('ShaderNodeTexNoise');noise.inputs['Scale'].default_value=3.5
multiply=nodes.new('ShaderNodeMath');multiply.operation='MULTIPLY';multiply.inputs[1].default_value=.55
volume.node_tree.links.new(noise.outputs['Fac'],multiply.inputs[0]);volume.node_tree.links.new(multiply.outputs[0],density.inputs['Density']);volume.node_tree.links.new(density.outputs['Volume'],out.inputs['Volume'])
for i in range(8):
    birth=cm.TRIP+i*5 if i<4 else HIT+(i-4)*3
    p=bus_matrix(birth)@Vector((1.2,rng.uniform(-2,2),.35))
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=1,radius=1);o=bpy.context.object;o.name='Snow_Puff_%02d'%i
    for c in list(o.users_collection):c.objects.unlink(o)
    effects_col.objects.link(o);o.data.materials.append(volume)
    for f,scale in [(1,0),(birth-1,0),(birth,.16),(birth+12,.8),(birth+27,1.35),(birth+50,0),(3300,0)]:o.scale=(scale*1.7,scale,scale*.65);o.keyframe_insert(data_path='scale',frame=f)
    for f,at in [(birth,p),(birth+50,p+Vector((1.8,.6,.6)))]:o.location=at;o.keyframe_insert(data_path='location',frame=f)
    interpolation(o)

# Keep dense forest, but move only trunks that now intersect the shifted wreck.
forest=next(c for c in scene.collection.children if c.name.startswith('12_Густой'))
for o in forest.objects:
    if 5.2<o.location.x<10 and -6<o.location.y<7:
        o.location.x+=6;o.location.z=land.ground(o.location.x,o.location.y)-.025

# Preserve the six survivors' exit corridor beside the new wreck position.
for o in list(scene.objects):
    if o.type!='EMPTY' or not o.name.startswith(('SURVIVOR_SLOT_','NPC_0')):continue
    data=[]
    for f in sorted(set(list(range(1351,1952,6))+[1951])):
        p=sample(o,'location',f);old_ground=land.ground(p.x,p.y);p.x+=4*(1-cm.smooth(1351,1951,f));p.z+=land.ground(p.x,p.y)-old_ground;data.append((f,p))
    for curve in all_curves(o):
        if curve.data_path!='location':continue
        for index in reversed(range(len(curve.keyframe_points))):
            if 1351<=curve.keyframe_points[index].co.x<=1951:curve.keyframe_points.remove(curve.keyframe_points[index],fast=True)
        curve.update()
    for f,p in data:o.location=p;o.keyframe_insert(data_path='location',frame=f)
    interpolation(o)

# Cameras follow the new approach and show contact/roll clearly in the same cut.
c1=next(o for o in scene.objects if o.type=='CAMERA' and o.name.startswith('01_'))
for curve in all_curves(c1):
    for index in reversed(range(len(curve.keyframe_points))):
        if curve.keyframe_points[index].co.x>=650:curve.keyframe_points.remove(curve.keyframe_points[index],fast=True)
    curve.update()
for f in range(650,751,2):
    y=cm.progress(f);p=Vector(land.road_point(y-15,-4.5));p.z+=5;target=Vector(land.road_point(y+4,1.6));target.z+=1.55
    c1.location=p;c1.rotation_euler=(target-p).to_track_quat('-Z','Y').to_euler();c1.keyframe_insert(data_path='location',frame=f);c1.keyframe_insert(data_path='rotation_euler',frame=f)
interpolation(c1)
c2=next(o for o in scene.objects if o.type=='CAMERA' and o.name.startswith('02_'));c2.animation_data_clear();c2.data.lens=34
for f in range(751,1051):
    t=cm.smooth(751,900,f);p=Vector((-5.8,-10+19*t,3.9));p.z+=land.ground(p.x,p.y)
    target=Vector((1.7,-13+14.5*t,1.3))
    if f>I:
        p=Vector((-5.8+2*cm.smooth(I,1050,f),9,3.9));p.z+=land.ground(p.x,p.y)
        target=Vector((3.0+1.6*cm.smooth(I,1030,f),.9,1.25))
    shake=math.exp(-max(0,f-I)/8)*(.045 if f>=I else 0)
    p+=Vector((math.sin(f*2.7)*shake,math.sin(f*1.9)*shake,math.sin(f*3.1)*shake))
    c2.location=p;c2.rotation_euler=(target-p).to_track_quat('-Z','Y').to_euler();c2.keyframe_insert(data_path='location',frame=f);c2.keyframe_insert(data_path='rotation_euler',frame=f)
interpolation(c2)

# Review camera, not an extra montage cut. Selecting a timeline frame restores its shot.
d=bpy.data.cameras.new('CRASH_Detail_Camera');d.lens=43;camera=bpy.data.objects.new('CRASH_Detail_Camera',d);review_col.objects.link(camera)
camera.location=(-3.8,8.4,3.5);camera.rotation_euler=(Vector((2.5,1.8,1.4))-camera.location).to_track_quat('-Z','Y').to_euler()
camera['review_only']=True

if scene.use_nodes:
    tree=scene.node_tree;tree.animation_data_clear();fade=next((n for n in tree.nodes if n.type=='MIX_RGB'),None)
    if fade:
        for f,v in [(1,0),(I,0),(I+2,.65),(I+5,0),(1318,0),(1350,1),(1351,1),(1385,0),(3300,0)]:fade.inputs[0].default_value=v;fade.inputs[0].keyframe_insert(data_path='default_value',frame=f)
for name,f in [('SFX_IMPACT',I),('CRASH_TIRE_TRIP',cm.TRIP),('CRASH_SIDE_GLASS',HIT),('CRASH_SETTLED',cm.SETTLED)]:
    marker=scene.timeline_markers.get(name) or scene.timeline_markers.new(name);marker.frame=f
    if name in scene.objects:scene.objects[name]['frame']=f
scene['crash_revision']=3;scene['crash_contact_frame']=I;scene['crash_side_hit_frame']=HIT;scene['crash_settled_frame']=cm.SETTLED
scene['crash_method']='Authored sampled trip rollover with terrain support + relative shape keys + baked ballistic shards; not a soft-body engineering simulation'
scene['production_status']='ANIMATIC v03 — impact, body deformation, trip rollover, fractured glass; final audio and Godot runtime pending'
text=bpy.data.texts.new('CRASH_V03_ПОСТАНОВКА')
text.write(json.dumps({'impact':I,'trip':cm.TRIP,'side_hit':HIT,'settled':cm.SETTLED,'method':scene['crash_method'],'damage':'front compression + side dents, retained cracked windshield and shattered ground-side glazing','debris':'142 individually baked pieces with terrain contact','montage':'10 original cuts, 3300 frames at 30 fps; title and six survivors preserved','pending':'owner visual acceptance, final audio, Godot export/runtime'},ensure_ascii=False,indent=2))
# Execute the authored opposing-car shell and final terrain/light fixes in order.
bpy.app.driver_namespace['nosa_crash_build']=globals()
for helper in ['detail_crash_sedan.py','finish_intro_crash.py']:
    helper_path=Path(__file__).with_name(helper)
    exec(compile(helper_path.read_text(encoding='utf-8'),str(helper_path),'exec'),{'__file__':str(helper_path)})
scene.frame_set(993)
scene.camera=c2
bpy.ops.wm.save_as_mainfile(filepath=str(Path(bpy.data.filepath).with_name('Intro_Cutscene_CRASH_v03.blend')))
print('CRASH_V03_SAVED',bpy.data.filepath,'DEBRIS',len(debris_col.objects),'DAMAGE',len(damage_col.objects))
