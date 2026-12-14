"""Build the Blender review from the archived v12b, with packed cast and audio."""
import os,sys,random
sys.path.insert(0,os.path.dirname(__file__))
from escape_tracks import *
from mathutils.bvhtree import BVHTree
D='D:/NoOneSleepsAlone/intro-cutscene/'
assert s['escape_motion_revision']==12
rng=random.Random(236)
with bpy.data.libraries.load(D+'cast13.blend') as (src,dst):
    dst.objects=[n for n in src.objects if n.startswith('Ara_')]
cast={q.name:q for q in dst.objects}
order=['male_0','female_1','male_2','female_3','male_1','female_0','male_3','female_2']
crowd=actors+[s.objects['INFECTED_%02d'%i] for i in range(4)]
vehicles=[s.objects['PAZ_Passenger_%02d'%i] for i in range(1,8)]+[s.objects[n] for n in ['PAZ_Driver','GAZ_Driver','GAZ_Passenger','VAZ_Driver','VAZ_Passenger']]
for i,(root,index) in enumerate(zip(crowd+vehicles,[0,1,2,3,4,5,6,7,4,0,0,1,2,3,4,5,7,6,4,1,2,5])):
    r=rig_of(root)
    old=next(c for c in r.children if c.type=='MESH')
    old.hide_render=True;old.hide_viewport=True
    q=cast['Ara_'+order[index]].copy()
    old.users_collection[0].objects.link(q);q.parent=r;q.name='Civilian_'+root.name
    q.modifiers.new('Quaternius','ARMATURE').object=r
    q['preset']=order[index]
    if 6<=i<10:
        for slot in q.material_slots:
            mat=slot.material.copy();slot.link='OBJECT';slot.material=mat
            shader=next((x for x in mat.node_tree.nodes if x.type=='BSDF_PRINCIPLED'),None)
            if shader:
                col=shader.inputs['Base Color']
                if col.is_linked:
                    src=col.links[0].from_socket
                    n=mat.node_tree.nodes.new('ShaderNodeHueSaturation')
                    n.inputs['Saturation'].default_value=.28;n.inputs['Value'].default_value=.66
                    mat.node_tree.links.new(src,n.inputs['Color']);mat.node_tree.links.new(n.outputs[0],col)
                else:col.default_value=(*[x*.57 for x in col.default_value[:3]],1)
        keys=[(f,.21+.045*(i-6)+.08*math.sin(f/(5+i-6))) for f in range(1351,2700,7)]
        pose(r,'Шатание '+str(i),[('spine_02',(1,0,0),keys),('neck_01',(0,1,0),[(f,(-1)**i*(v-.11)) for f,v in keys]),('upperarm_l',(1,0,0),[(f,-v*.9) for f,v in keys])])
    elif i>=10:
        start=925+i%7
        pose(r,'Инерция '+str(i),[('spine_02',(1,0,0),[(start,0),(935,-.09),(941+i%4,.54),(953,-.15),(968,.23),(992,.07)]),('Head',(0,1,0),[(start,0),(943,.14*(-1)**i),(960,0),(981,-.18),(1010,0)])])
    else:
        keys=[(1901,0),(2000,.04),(2190,0)]
        if i==3:keys.extend([(2281,0),(2305,-.77),(2334,-.92),(2371,0)])
        if i==5:keys.extend([(2410,0),(2453,.45),(2482,0)])
        if i<4:keys.extend([(2910,0),(2948,.18),(entry[i]+12,0),(3191,0),(3229,-.35),(3280,0)])
        breath=[(f,.028*math.sin((f+i*8)/(5+i))) for f in range(1800,2290 if i==4 else 3301,5)]
        if i==3:breath.extend([(3300,.03)])
        pose(r,'Реакция '+str(i),[('neck_01',(0,0,1),keys),('spine_03',(1,0,0),breath)])
print('CAST',flush=True)
fx=bpy.data.collections.new('Снег • ветер • дыхание • авария');s.collection.children.link(fx)
def mesh(name,verts,faces,mat):
    m=bpy.data.meshes.new(name);m.from_pydata(verts,[],faces);m.materials.append(mat);return m
def add(name,data,parent=None):
    q=bpy.data.objects.new(name,data);fx.objects.link(q);q.parent=parent;return q
def key(q,path,frames):
    for f,v in frames:
        setattr(q,path,v);q.keyframe_insert(data_path=path,frame=f)
def solid(name,c):
    m=bpy.data.materials.new(name);m.diffuse_color=(*c,1);m.use_nodes=True
    next(n for n in m.node_tree.nodes if n.type=='BSDF_PRINCIPLED').inputs['Base Color'].default_value=m.diffuse_color
    return m
def rect(name,x,y,z,mat):
    return mesh(name,[(a*x,b*y,c*z) for a,b,c in [(0,0,0),(1,0,0),(1,1,0),(0,1,0),(0,0,1),(1,0,1),(1,1,1),(0,1,1)]],[(3,2,1,0),(4,5,6,7),(0,1,5,4),(1,2,6,5),(2,3,7,6),(3,0,4,7)],mat)
bus=s.objects['PAZ_STAGING_ROOT']
rubber=solid('Щётки',(.016,.017,.021))
for x in (-.58,.59):
    pivot=add('Поводок',rect('Рычаг',.014,.012,.59,rubber),bus)
    pivot.location=(x,3.407,1.73);pivot.rotation_euler.x=.092
    blade=add('Щётка',rect('Резина',.029,.018,.48,rubber),pivot);blade.location=(-.008,0,.33)
    for f in range(1,936,18):
        pivot.rotation_euler.y=1.09 if f%36==1 else -.56
        pivot.keyframe_insert(data_path='rotation_euler',index=1,frame=f)
for j in range(2):
    l=bpy.data.lights.new('Аварийка','POINT');l.color=(1,.24,.028);l.shadow_soft_size=.14
    lamp=add('Прерыватель',l,bus);lamp.location=(-1+j*2,-3.61,1.32)
    key(l,'energy',[(1,0),(990,0)]+[(f,9 if (f-991)%26==0 else 0) for f in range(991,1951,13)]+[(1952,0)])
for q in s.objects:
    if q.name.startswith('Forest') and not q.hide_render and -15<q.location.x<115 and -7<q.location.y<34 and q.type=='MESH':
        phase=rng.random()*6
        for f in range(1351,3301,47):
            q.delta_rotation_euler.y=.009*math.sin(f/37+phase)+.013*math.sin(f/57)
            q.keyframe_insert(data_path='delta_rotation_euler',index=1,frame=f)
# Volumetric-looking translucent puffs with soft procedural falloff.
mist=bpy.data.materials.new('Иней • пар');mist.use_nodes=True;mist.diffuse_color=(.7,.76,.85,.08)
nodes=mist.node_tree.nodes;links=mist.node_tree.links;nodes.clear()
def node(t):return nodes.new('ShaderNode'+t)
uv=node('TexCoord');dist=node('VectorMath');dist.operation='DISTANCE';dist.inputs[1].default_value=(.5,.5,.5)
links.new(uv.outputs['Generated'],dist.inputs[0])
noise=node('TexNoise');noise.inputs['Scale'].default_value=4;links.new(uv.outputs['Generated'],noise.inputs[0])
fade=node('MapRange');fade.inputs[1].default_value=.04;fade.inputs[2].default_value=.48;fade.inputs[3].default_value=.42;fade.inputs[4].default_value=0
links.new(dist.outputs['Value'],fade.inputs[0])
mul=node('Math');mul.operation='MULTIPLY';links.new(fade.outputs[0],mul.inputs[0]);links.new(noise.outputs[0],mul.inputs[1])
mix=node('MixShader');links.new(mul.outputs[0],mix.inputs[0]);links.new(node('BsdfTransparent').outputs[0],mix.inputs[1])
em=node('Emission');em.inputs[0].default_value=(.46,.57,.72,1);em.inputs[1].default_value=.55;links.new(em.outputs[0],mix.inputs[2]);links.new(mix.outputs[0],node('OutputMaterial').inputs[0])
card=mesh('Пар',[(-.5,0,-.5),(.5,0,-.5),(.5,0,.5),(-.5,0,.5)],[(0,1,2,3)],mist)
def puff(name,parent,start,end,period,origin,drift,size):
    q=add(name,card,parent);q.visible_shadow=False
    for f in range(start,end,period):
        key(q,'location',[(f,origin),(f+period-1,Vector(origin)+Vector(drift))])
        key(q,'scale',[(f,(0,)*3),(f+period//2,size),(f+period-1,(0,)*3)])
    for fc in curves(q):
        for k in fc.keyframe_points:k.interpolation='LINEAR'
for i,q in enumerate(actors):
    # Local -Y is forward. Rotate the billboard to face the side camera.
    p=add('Выдох',None,q);p.rotation_euler.z=-math.pi/2
    puff('Пар дыхания',p,q['exit_start']+79,[3010,3065,3115,3165,2260,2500][i],37+i*2,(.19,0,1.53),(.31,.09,.13),(.36,.1,.18))
for j in range(3):puff('Радиатор',bus,1000+j*15,1930,51,(.01,3.42,1.22),(-1.28,1.1,.37),(1.72,.1,1.1))
for j in range(16):
    x=9+j*6.2;y=6+rng.uniform(-2,3)
    puff('Позёмка',None,1351+j*27,3150,97+j,(x,y,land.ground(x,y)+.27),(5,.33,.15),(7,.1,.8))
print('FX',flush=True)
terrain=BVHTree.FromObject(s.objects['Terrain_440x560m'],bpy.context.evaluated_depsgraph_get())
snow=solid('След в насте',(.225,.276,.338))
shoe=mesh('Подошва',[(.13*math.cos(j*math.pi/6),.053*math.sin(j*math.pi/6),0) for j in range(12)],[tuple(range(12))],snow)
for i,q in enumerate(actors):
    xyz=sorted([fc for fc in curves(q) if fc.data_path=='location'],key=lambda c:c.array_index)
    prev=None;side=1
    for f in range(q['exit_start']+48,[2980,3035,3085,3135,2293,2485][i],2):
        p=Vector([fc.evaluate(f) for fc in xyz])
        if prev is not None and (p-prev).xy.length<(.69 if f<1950 else styles[i][1]*.5):continue
        v=(p-prev).xy.normalized() if prev else Vector((1,0))
        prev=p;side=-side
        h,n,*_=terrain.ray_cast((p.x-.105*side*v.y,p.y+.105*side*v.x,20),(0,0,-1))
        if h is None:continue
        mark=add('Снег • след',shoe);mark.location=h+n*.008
        mark.rotation_mode='QUATERNION';mark.rotation_quaternion=n.to_track_quat('Z','Y')@Quaternion((0,0,1),math.atan2(v.y,v.x))
        key(mark,'scale',[(f-1,(0,)*3),(f,(1,)*3)])
for name,lo,hi,amp in [('01_ПАЗ_в_пурге',1,935,.0017),('05_Побег',1951,2191,.0024),('06_Падение_NPC',2191,2460,.0021),('07_Отвлечение',2461,2850,.002)]:
    cam=s.objects[name]
    for f in range(lo,hi,4):
        cam.delta_rotation_euler.x=amp*(math.sin(f*.37)+.35*math.sin(f*.8))
        cam.keyframe_insert(data_path='delta_rotation_euler',index=0,frame=f)
s.render.use_motion_blur=True;s.render.motion_blur_shutter=.23
editor=s.sequence_editor_create()
seq=editor.strips if hasattr(editor,'strips') else editor.sequences
sound=seq.new_sound('Ветер • мотор • удар • шаги',D+'escape13.wav',1,1)
sound.sound.pack()
s.render.use_sequencer=False
s['cinema_pass']=13
s.frame_set(1372);s.camera=s.objects['04_Час_спустя']
bpy.ops.wm.save_as_mainfile(filepath=D+'Intro_Cutscene_ESCAPE_v13.blend',compress=True)
