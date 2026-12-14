"""Run in Blender 4.4. Separate editable staging scene; never overwrites the house.

110-second first-pass animatic of docs/INTRO_CUTSCENE.md, not final cinematic art.
Override INTRO_OUTPUT and INTRO_HOUSE in exec globals to select local source files.
"""
import bpy
import json
import math
import random
from pathlib import Path
from mathutils import Vector, Matrix

ROOT = Path(__file__).resolve().parents[2]
OUTPUT = Path(globals().get('INTRO_OUTPUT', ROOT/'work/cutscene/Intro_Cutscene_REVIEW.blend'))
HOUSE = Path(globals().get('INTRO_HOUSE', ''))
FPS = 30
END = 3300
RNG = random.Random(1042)
SHOTS = [
    ('01_ПАЗ_в_пурге',1,750,'Дорога, двигатель, пассажиры; первая встречная машина.'),
    ('02_Столкновение',751,1050,'Вторая машина без фар; удар, металл, обрыв звука.'),
    ('03_Название_и_КПП',1051,1350,'Камера оставляет аварию; название и эвакуационный КПП.'),
    ('04_Час_спустя',1351,1950,'Перевёрнутый ПАЗ. Четверо выживших и два дополнительных NPC.'),
    ('05_Побег',1951,2190,'Группа уходит вправо с дороги, камера в боковой игровой перспективе.'),
    ('06_Падение_NPC',2191,2460,'Ветка под снегом. Первый NPC падает; заражённые догоняют.'),
    ('07_Отвлечение',2461,2850,'Второй NPC остаётся; камера уходит с четырьмя выжившими.'),
    ('08_Дом',2851,3090,'Выбранный дом. Группа подходит к левому входу.'),
    ('09_Дверь',3091,3210,'Группа входит. Последний закрывает дверь.'),
    ('10_Передача_управления',3211,3300,'Остановка камеры, скрытие передних стен; HUD и управление в Godot.'),
]

# Keep every pre-existing scene/data-block untouched, including unsaved user work.
scene = bpy.data.scenes.new('NOSA_INTRO_REVIEW_110s')
bpy.context.window.scene = scene
scene.render.fps = FPS
scene.frame_start = 1
scene.frame_end = END
scene.render.resolution_x = 1920
scene.render.resolution_y = 1080
scene.render.resolution_percentage = 60
scene.unit_settings.system = 'METRIC'
scene.unit_settings.scale_length = 1
try:
    scene.render.engine = 'BLENDER_EEVEE_NEXT'
except TypeError:
    pass
scene['production_status'] = 'ANIMATIC — camera/edit/route review; not final assets or Godot integration'
scene['scenario_source'] = 'docs/INTRO_CUTSCENE.md'
scene['duration_seconds'] = 110
scene['fps_contract'] = FPS
scene['runtime_contract'] = 'Selected four survivor slots and house replaced by Godot; skip must apply identical intro state.'

def collection(name):
    c=bpy.data.collections.new(name);scene.collection.children.link(c);return c

env=collection('01_Зимняя_дорога_и_лес')
vehicles=collection('02_Транспорт_ПОСТАНОВОЧНЫЙ')
cast=collection('03_Персонажи_CC0_Слоты_для_Godot')
house_col=collection('04_Копия_авторского_дома')
cameras=collection('05_Камеры_и_монтаж')
weather=collection('06_Пурга_и_свет')
titles=collection('07_Титры_предпросмотр')
cues=collection('08_События_для_Godot')

def relink(o,col):
    for c in list(o.users_collection):c.objects.unlink(o)
    col.objects.link(o)
    return o

def empty(name,col,at=(0,0,0)):
    o=bpy.data.objects.new(name,None);col.objects.link(o);o.location=at;o.empty_display_size=.3;return o

def mat(name,color,roughness=.7,metal=0,emission=0):
    m=bpy.data.materials.new('INTRO_'+name);m.diffuse_color=(*color,1);m.use_nodes=True
    p=next(n for n in m.node_tree.nodes if n.type=='BSDF_PRINCIPLED')
    p.inputs['Base Color'].default_value=(*color,1);p.inputs['Roughness'].default_value=roughness;p.inputs['Metallic'].default_value=metal
    if emission:
        p.inputs['Emission Color'].default_value=(*color,1);p.inputs['Emission Strength'].default_value=emission
    return m

snow=mat('Снег',(.57,.65,.73),.93)
asphalt=mat('Лёд_асфальт',(.045,.065,.09),.32)
bark=mat('Стволы',(.10,.12,.14),.92)
rubber=mat('Резина',(.013,.018,.022),.9)
metal=mat('Сталь',(.13,.16,.17),.45,.65)
ivory=mat('ПАЗ_слоновая_кость',(.52,.46,.32),.58,.2)
stripe=mat('ПАЗ_бордовый',(.18,.036,.025),.6,.15)
glass=mat('Тёмное_стекло',(.026,.06,.085),.15,.25)
seat=mat('Сиденья',(.055,.075,.075),.85)
lamp=mat('Тёплый_свет',(.95,.56,.20),.4,0,4)
red=mat('Стоп_сигнал',(.7,.025,.009),.3,0,3)
white=mat('Титры',(.9,.91,.89),.7,0,1)

def cube(name,at,size,material,col=env,parent=None,bevel=0):
    bpy.ops.mesh.primitive_cube_add(size=1,location=(0,0,0));o=relink(bpy.context.object,col);o.name=name
    o.dimensions=size;bpy.ops.object.transform_apply(location=False,rotation=False,scale=True)
    if material:o.data.materials.append(material)
    if parent:o.parent=parent
    o.location=at
    if bevel:
        b=o.modifiers.new('Мягкая_кромка','BEVEL');b.width=bevel;b.segments=2
        o.modifiers.new('Нормали','WEIGHTED_NORMAL')
    return o

def cylinder(name,at,radius,depth,material,col=env,parent=None,rotation=(0,0,0)):
    bpy.ops.mesh.primitive_cylinder_add(vertices=16,radius=radius,depth=depth)
    o=relink(bpy.context.object,col);o.name=name;o.data.materials.append(material)
    if parent:o.parent=parent
    o.location=at;o.rotation_euler=rotation;return o

def keys(o,path,values,linear=True):
    for frame,value in values:
        setattr(o,path,value);o.keyframe_insert(data_path=path,frame=frame)
    if linear and o.animation_data and o.animation_data.action:
        action=o.animation_data.action
        for layer in action.layers:
            for strip in layer.strips:
                for bag in strip.channelbags:
                    for curve in bag.fcurves:
                        for k in curve.keyframe_points:k.interpolation='LINEAR'

def movement(o,values):keys(o,'location',values)

def light(name,kind,at,energy,color,col=weather,parent=None):
    d=bpy.data.lights.new(name,kind);d.energy=energy;d.color=color
    o=bpy.data.objects.new(name,d);col.objects.link(o)
    if parent:o.parent=parent
    o.location=at;return o

def aim(o,target):o.rotation_euler=(Vector(target)-o.location).to_track_quat('-Z','Y').to_euler()

world=bpy.data.worlds.new('INTRO_Зимняя_ночь');world.use_nodes=True;scene.world=world
background=next(n for n in world.node_tree.nodes if n.type=='BACKGROUND')
background.inputs[0].default_value=(.055,.085,.15,1);background.inputs[1].default_value=.22
sun=light('Лунный_свет','SUN',(0,0,30),1.2,(.48,.65,1));sun.rotation_euler=(.4,-.5,-.4);sun.data.angle=.13
cube('Снежная_земля',(45,15,-.22),(220,280,.4),snow)
cube('Обледенелая_дорога',(0,10,-.005),(7.2,250,.10),asphalt)
for x in [-4.3,4.3]:cube('Снежный_вал',(x,10,.06),(1.2,250,.4),snow,bevel=.16)
for y in range(-105,125,9):cube('Осевая_разметка',(0,y,.055),(.12,3,.008),snow)
for x in [-1.6,1.6]:
    for off in [-.63,.63]:cube('Накат_колёс',(x+off,0,.057),(.23,210,.008),metal)

# Bare branching trees: a linked reusable mesh, clear escape corridor y=6..12.
tree_root=empty('Берёза_образец',env)
trunk=cylinder('Ствол',(0,0,3),.15,6,bark,parent=tree_root)
branches=[]
for k in range(8):
    z=2.2+k*.43;a=k*2.39
    start=Vector((0,0,z));end=Vector((math.cos(a)*(1.2-k*.07),math.sin(a)*(1.2-k*.07),z+1.3))
    b=cylinder('Ветка',(start+end)/2,.035,(end-start).length,bark,parent=tree_root)
    b.rotation_euler=(end-start).to_track_quat('Z','Y').to_euler();branches.append(b)
parts=[trunk]+branches
for i in range(110):
    if i<50:x=RNG.choice([-1,1])*RNG.uniform(8,28);y=RNG.uniform(-95,100)
    else:x=RNG.uniform(15,100);y=RNG.choice([RNG.uniform(-15,3),RNG.uniform(17,45)])
    if 15<x<105 and -6<y<13:y=-10-RNG.uniform(0,4)
    if 5<x<20 and -17<y<8:y=22
    root=empty('Берёза_%03d'%i,env,(x,y,0));root.rotation_euler.z=RNG.uniform(0,6.28);root.scale=(1,1,RNG.uniform(.8,1.5))
    for source in parts:
        o=source.copy();o.data=source.data;env.objects.link(o);o.parent=root
for source in parts:bpy.data.objects.remove(source,do_unlink=True)
bpy.data.objects.remove(tree_root,do_unlink=True)

# Author-made transport stand-ins, with sensible dimensions and separate wheels/doors.
bus=empty('PAZ_STAGING_ROOT',vehicles)
bus['asset_status']='Authored staging vehicle; replace with licensed detailed PAZ before final visual acceptance'
cube('ПАЗ_пол',(0,0,.92),(2.45,7.1,.22),metal,vehicles,bus,.05)
cube('ПАЗ_низ',(0,0,1.35),(2.5,7.15,.7),ivory,vehicles,bus,.10)
cube('ПАЗ_полоса',(0,0,1.61),(2.54,7.18,.19),stripe,vehicles,bus,.025)
cube('ПАЗ_крыша',(0,0,3.10),(2.5,7.2,.25),ivory,vehicles,bus,.12)
cube('ПАЗ_снег_на_крыше',(0,0,3.26),(2.47,7.1,.12),snow,vehicles,bus,.05)
for x in [-1.23,1.23]:
    for y in [-3.35,-2.16,-.95,.26,1.47,2.7]:
        cube('ПАЗ_стойка',(x,y,2.35),(.075,.085,1.35),ivory,vehicles,bus,.015)
    for y in [-2.75,-1.55,-.34,.87,2.08]:
        cube('ПАЗ_боковое_стекло',(x,y,2.39),(.035,1.07,1.05),glass,vehicles,bus,.025)
for y in [-3.52,3.52]:
    cube('ПАЗ_торец',(0,y,1.69),(2.48,.10,.53),ivory,vehicles,bus,.04)
    for x in [-.59,.59]:cube('ПАЗ_лобовое_стекло',(x,y,2.43),(1.12,.04,1.01),glass,vehicles,bus,.04)
    cube('ПАЗ_бампер',(0,y*1.04,.91),(2.62,.16,.16),metal,vehicles,bus,.035)
for y in [-2.1,2.15]:
    for x in [-1.27,1.27]:
        wheel=cylinder('ПАЗ_колесо',(x,y,.51),.5,.26,rubber,vehicles,bus,(0,math.pi/2,0))
        cylinder('ПАЗ_диск',(x*1.02,y,.51),.26,.28,metal,vehicles,bus,(0,math.pi/2,0))
        wheel.data.transform(Matrix.Rotation(math.pi/2,4,'Y'));wheel.rotation_euler=(0,0,0)
        keys(wheel,'rotation_euler',[(1,(0,0,0)),(1000,(130,0,0))])
for x in [-.88,.88]:
    cube('ПАЗ_фара',(x,3.59,1.40),(.31,.06,.24),lamp,vehicles,bus,.04)
    cube('ПАЗ_задний_фонарь',(x,-3.59,1.4),(.20,.06,.30),red,vehicles,bus,.025)
    beam=light('ПАЗ_свет_фар','SPOT',(x,3.64,1.35),900,(1,.78,.45),vehicles,bus)
    beam.rotation_euler=(math.pi/2,0,0);beam.data.spot_size=.65;beam.data.spot_blend=.6
    keys(beam.data,'energy',[(1,900),(1040,900),(1050,0),(3300,0)])
for row in range(5):
    for x in [-.72,.72]:
        cube('ПАЗ_сиденье',(x,-2.5+row*1.12,1.40),(.65,.65,.16),seat,vehicles,bus,.04)
        cube('ПАЗ_спинка',(x,-2.79+row*1.12,1.76),(.65,.14,.72),seat,vehicles,bus,.04)
        cylinder('Пассажир_силуэт',(x,-2.5+row*1.12,2.02),.16,.5,seat,vehicles,bus)
        bpy.ops.mesh.primitive_uv_sphere_add(segments=12,ring_count=8,radius=.15)
        o=relink(bpy.context.object,vehicles);o.name='Пассажир_голова';o.parent=bus;o.location=(x,-2.5+row*1.12,2.40);o.data.materials.append(seat)
movement(bus,[(1,(1.6,-67,0)),(600,(1.6,-16,0)),(660,(2.25,-11,0)),(735,(1.6,-6.5,0)),(1000,(1.6,-2.6,0)),(1045,(3,-1,1.35)),(3300,(3,-1,1.35))])
keys(bus,'rotation_euler',[(1,(0,0,0)),(620,(0,0,0)),(650,(0,.02,-.08)),(735,(0,0,0)),(1000,(0,0,0)),(1045,(0,math.pi/2,.12)),(3300,(0,math.pi/2,.12))])

def car(name,color,headlights):
    root=empty(name,vehicles);root['asset_status']='Authored staging sedan'
    paint=mat(name,color,.5,.3)
    cube(name+'_кузов',(0,0,.75),(1.75,4.1,.7),paint,vehicles,root,.16)
    cube(name+'_кабина',(0,-.2,1.34),(1.55,2.1,.65),glass,vehicles,root,.16)
    cube(name+'_крыша',(0,-.2,1.72),(1.5,1.75,.12),paint,vehicles,root,.06)
    for x in [-.89,.89]:
        for y in [-1.3,1.3]:cylinder(name+'_колесо',(x,y,.39),.36,.2,rubber,vehicles,root,(0,math.pi/2,0))
    if headlights:
        for x in [-.58,.58]:
            cube(name+'_фара',(x,-2.07,.91),(.37,.05,.22),lamp,vehicles,root,.025)
            l=light(name+'_луч','SPOT',(x,-2.1,.9),550,(.8,.87,1),vehicles,root);l.rotation_euler=(-math.pi/2,0,0);l.data.spot_size=.65
    return root
near=car('CAR_01_NEAR_MISS',(.14,.20,.24),True)
movement(near,[(1,(-1.6,130,0)),(540,(-1.6,18,0)),(625,(.65,-9,0)),(685,(-1.6,-30,0)),(750,(-1.6,-85,0)),(3300,(-1.6,-110,0))])
impact=car('CAR_02_NO_HEADLIGHTS',(.10,.075,.065),False)
movement(impact,[(1,(-1.6,160,0)),(751,(-1.6,55,0)),(940,(.8,14,0)),(1000,(1.6,2.8,0)),(1045,(.6,2.5,0)),(3300,(.6,2.5,0))])
keys(impact,'rotation_euler',[(1,(0,0,0)),(1000,(0,0,0)),(1045,(.05,0,.4)),(3300,(.05,0,.4))])
for i in range(24):
    debris=cube('Обломок_после_удара',(RNG.uniform(-1,5),RNG.uniform(-4,7),.12),(RNG.uniform(.05,.3),.1,.04),metal)
    keys(debris,'scale',[(1,(0,0,0)),(1000,(0,0,0)),(1010,(1,1,1)),(3300,(1,1,1))])

# Distant evacuation checkpoint; never a new mandatory gameplay event.
for x in [-6,6]:
    cube('КПП_контейнер',(x,82,1.4),(3.8,7,2.8),metal,bevel=.06)
    for z in [1.4,2.5]:cube('КПП_светящееся_окно',(x,78.45,z),(2.6,.03,.35),lamp)
for x in [-3.7,3.7]:
    cylinder('Столб_КПП',(x,78,2.5),.09,5,metal)
    l=light('Прожектор_КПП','AREA',(x,77,4.8),350,(1,.80,.48));l.data.shape='DISK';l.data.size=2;aim(l,(0,68,0))
bar=cube('Шлагбаум',(0,76,1.2),(7,.15,.15),ivory)
for x in [-2,-1,0,1,2]:cube('Красная_полоса_шлагбаума',(x,75.91,1.2),(.4,.02,.15),stripe)

# Copy the existing house data into this scene, not its source file or collection.
source=bpy.data.scenes.get('SOURCE_Cottage_DoNotEdit')
if source is None and HOUSE.is_file():
    with bpy.data.libraries.load(str(HOUSE),link=False) as (src,dst):dst.scenes=[src.scenes[0]]
    source=dst.scenes[0]
house=empty('SELECTED_HOUSE_SLOT',house_col,(114,16,0));house['runtime_slot']='selected_house'
house['source_blend']=str(HOUSE)
copies={}
if source:
    front_names={'FrontWall_'+s for s in ['Сени','Кухня','Зал','Спальня','Санузел']}
    for original in source.objects:
        if original.type=='CAMERA':continue
        is_front=original.name in front_names
        if not is_front and (original.hide_render or not original.visible_get(view_layer=source.view_layers[0])):continue
        copy=original.copy();copy.animation_data_clear();house_col.objects.link(copy);copies[original]=copy
        copy['house_source_object']=original.name
        copy.hide_render=False;copy.hide_viewport=False
        if is_front:
            copy.data=copy.data.copy()
            for i,source_material in enumerate(list(copy.data.materials)):
                m=source_material.copy();copy.data.materials[i]=m
                modes=[item.identifier for item in m.bl_rna.properties['surface_render_method'].enum_items]
                if 'DITHERED' in modes:m.surface_render_method='DITHERED'
                if m.use_nodes:
                    p=next((n for n in m.node_tree.nodes if n.type=='BSDF_PRINCIPLED'),None)
                    if p:
                        for frame,alpha in [(1,1),(3220,1),(3265,0),(3300,0)]:
                            p.inputs['Alpha'].default_value=alpha;p.inputs['Alpha'].keyframe_insert(data_path='default_value',frame=frame)
    for original,copy in copies.items():
        copy.parent=copies.get(original.parent,house)
    for original,copy in copies.items():
        if original.name=='Entrance_Left_Door':
            base=original.rotation_euler.copy()
            keys(copy,'rotation_euler',[(1,tuple(base)),(2960,tuple(base)),(3020,(base.x,base.y,base.z-1.45)),(3160,(base.x,base.y,base.z-1.45)),(3205,tuple(base)),(3300,tuple(base))])
else:
    raise RuntimeError('Authored house unavailable; refusing to substitute a final house.')
cube('Тропинка_к_дому',(95,14,.01),(22,2,.08),asphalt)
for x in range(98,126,2):
    if 102<=x<=106:continue
    cylinder('Столб_забора',(x,10,.7),.055,1.4,bark)
for z in [.45,1.05]:cube('Перекладина_забора',(112,10,z),(28,.08,.08),bark)

# Reuse the game's licensed Quaternius skeleton and clips, with replaceable actor slots.
before=set(bpy.data.objects)
bpy.ops.import_scene.gltf(filepath=str(ROOT/'assets/characters/quaternius/UAL1_Standard.glb'))
imported=set(bpy.data.objects)-before
template=next(o for o in imported if o.type=='ARMATURE')
template.animation_data.action=None
for b in template.pose.bones:b.matrix_basis.identity()
mesh_template=next(o for o in imported if o.type=='MESH' and any(m.type=='ARMATURE' and m.object==template for m in o.modifiers))
actions={name:next(a for a in bpy.data.actions if a.name.startswith(name)) for name in ['Idle_Loop','Walk_Loop','Jog_Fwd_Loop','Interact','Death01']}

def nla(rig,name,start,end,loop=True):
    action=actions[name];track=rig.animation_data.nla_tracks.new();track.name=name
    strip=track.strips.new(name,start,action)
    if len(action.slots):strip.action_slot=action.slots[0]
    strip.scale=FPS/24
    if loop:strip.repeat=max(1,(end-start)/(max(1,action.frame_range.y-action.frame_range.x)*strip.scale))
    strip.frame_end=end;strip.extrapolation='NOTHING';strip.blend_type='REPLACE'

def actor(name,color,index):
    root=empty(name,cast);root['runtime_slot']='survivor_'+str(index) if index<4 else name
    root['asset_source']='Quaternius CC0 — see assets/characters/quaternius/ATTRIBUTION.md'
    rig=template.copy();rig.data=template.data.copy();cast.objects.link(rig);rig.animation_data_clear();rig.animation_data_create();rig.parent=root
    rig.name=name+'_Rig'
    body=mesh_template.copy();body.data=mesh_template.data.copy();cast.objects.link(body);body.parent=rig;body.name=name+'_Body'
    for modifier in body.modifiers:
        if modifier.type=='ARMATURE':modifier.object=rig
    body.data.materials.clear();body.data.materials.append(mat(name+'_манекен',color,.8))
    keys(root,'scale',[(1,(0,0,0)),(1350,(0,0,0)),(1351,(1,1,1)),(3300,(1,1,1))])
    return root,rig

for i in range(6):
    name='SURVIVOR_SLOT_%d'%(i+1) if i<4 else ['NPC_01_FALLS','NPC_02_DISTRACTS'][i-4]
    root,rig=actor(name,[(.19,.28,.31),(.37,.29,.19),(.24,.31,.20),(.32,.23,.27),(.40,.39,.33),(.33,.24,.14)][i],i)
    stagger=i*14
    if i<4:
        route=[(1351,(5+i*.35,-2+i*.45,0)),(1450+stagger,(7+i*.45,3+i*.3,0)),(1951,(13+i*.7,8+i*.35,0)),(2191,(35+i*.7,8+i*.35,0)),(2461,(57+i*.7,8+i*.35,0)),(2851,(91+i*.7,12+i*.25,0)),(3010+stagger,(102,15,0)),(3065+stagger,(103.4,15,.3)),(3100+stagger,(104.6,15,.6)),(3165+stagger,(106+i*.55,15,.6)),(3300,(106+i*.55,15,.6))]
        movement(root,route);nla(rig,'Idle_Loop',1351,1450+stagger);nla(rig,'Walk_Loop',1450+stagger,1951);nla(rig,'Jog_Fwd_Loop',1951,3010+stagger);nla(rig,'Walk_Loop',3010+stagger,3165+stagger);nla(rig,'Idle_Loop',3165+stagger,3300)
    elif i==4:
        movement(root,[(1351,(6,-1,0)),(1951,(11,8,0)),(2191,(33,8,0)),(2290,(42,8,0)),(3300,(42,8,0))]);nla(rig,'Walk_Loop',1351,1951);nla(rig,'Jog_Fwd_Loop',1951,2290);nla(rig,'Death01',2290,2362,False)
        track=rig.animation_data.nla_tracks[-1];track.strips[-1].extrapolation='HOLD_FORWARD'
    else:
        movement(root,[(1351,(6,0,0)),(1951,(12,10,0)),(2191,(34,10,0)),(2490,(58,10,0)),(3300,(58,10,0))]);nla(rig,'Walk_Loop',1351,1951);nla(rig,'Jog_Fwd_Loop',1951,2490);nla(rig,'Interact',2490,3300)
        keys(root,'rotation_euler',[(1,(0,0,math.pi/2)),(2490,(0,0,math.pi/2)),(2530,(0,0,-math.pi/2)),(3300,(0,0,-math.pi/2))])
    if i!=5:root.rotation_euler.z=math.pi/2
for i in range(4):
    root,rig=actor('INFECTED_%02d'%i,(.22,.25,.23),20+i)
    movement(root,[(1351,(-13-i,1+i*.7,0)),(1951,(1-i,6+i*.8,0)),(2290,(29-i,8+i*.5,0)),(2440,(42-i*.4,8+i*.3,0)),(2680,(56-i*.4,9+i*.5,0)),(3300,(58-i*.4,10+i*.5,0))]);root.rotation_euler.z=math.pi/2
    nla(rig,'Walk_Loop',1351,3300)
for o in imported:bpy.data.objects.remove(o,do_unlink=True)
branch=cylinder('Ветка_под_снегом',(42,8,.08),.055,1.3,bark,rotation=(math.pi/2,0,.4))

# A mesh snow layer loops deterministically; no cached particle simulation dependency.
verts=[];faces=[]
for i in range(6000):
    x=RNG.uniform(-33,135);y=RNG.uniform(-110,110);z=RNG.uniform(.2,14);r=RNG.uniform(.014,.032)
    n=len(verts);verts.extend([(x-r,y,z),(x+r,y,z),(x,y,z+r*2.8)]);faces.append((n,n+1,n+2))
mesh=bpy.data.meshes.new('Пурга_частицы_сетка');mesh.from_pydata(verts,[],faces);mesh.materials.append(snow)
flakes=bpy.data.objects.new('Пурга_ветер',mesh);weather.objects.link(flakes)
movement(flakes,[(1,(0,0,0)),(61,(-4,1,-2))])
for layer in flakes.animation_data.action.layers:
    for strip in layer.strips:
        for bag in strip.channelbags:
            for curve in bag.fcurves:curve.modifiers.new('CYCLES')
fog=bpy.data.materials.new('INTRO_Метель_объём');fog.use_nodes=True;nodes=fog.node_tree.nodes;nodes.clear()
out=nodes.new('ShaderNodeOutputMaterial');volume=nodes.new('ShaderNodeVolumePrincipled');volume.inputs['Density'].default_value=.006;volume.inputs['Color'].default_value=(.36,.46,.62,1);fog.node_tree.links.new(volume.outputs['Volume'],out.inputs['Volume'])
cube('Метель_дымка',(40,5,7),(230,270,24),fog,weather)

def camera(name,start,end,positions,targets,lens=38):
    data=bpy.data.cameras.new(name);data.lens=lens;data.clip_end=400;data.clip_start=.08
    o=bpy.data.objects.new(name,data);cameras.objects.link(o)
    for (frame,at),target in zip(positions,targets):
        o.location=at;aim(o,target);o.keyframe_insert(data_path='location',frame=frame);o.keyframe_insert(data_path='rotation_euler',frame=frame)
    if o.animation_data:
        for layer in o.animation_data.action.layers:
            for strip in layer.strips:
                for bag in strip.channelbags:
                    for curve in bag.fcurves:
                        for k in curve.keyframe_points:k.interpolation='LINEAR'
    marker=scene.timeline_markers.new(name,frame=start);marker.camera=o
    o['shot_start']=start;o['shot_end']=end;return o

c1=camera(SHOTS[0][0],1,750,[(1,(-4,-80,5.3)),(600,(-4,-29,4.9)),(750,(-3,-19,4.5))],[(1.6,-64,1.6),(1.6,-13,1.6),(1.6,-3,1.5)],37)
c2=camera(SHOTS[1][0],751,1050,[(751,(-5,-17,4.3)),(990,(-5,-14,3.6)),(1050,(-4,-9,3.2))],[(1.6,2,1.5),(1.6,1,1.5),(3,3,1.3)],32)
c3=camera(SHOTS[2][0],1051,1350,[(1051,(0,7,3.2)),(1350,(0,54,3.3))],[(0,82,2.1),(0,82,2.1)],34)
c4=camera(SHOTS[3][0],1351,1950,[(1351,(14,-14,4.1)),(1670,(15,-11,3.1)),(1950,(17,-8,3))],[(3,-1,1.3),(6,2,1.1),(12,7,1)],35)
c5=camera(SHOTS[4][0],1951,2190,[(1951,(18,-3.5,2.7)),(2190,(39,-3.5,2.7))],[(16,9,1.1),(37,9,1.1)],38)
c6=camera(SHOTS[5][0],2191,2460,[(2191,(40,-3.5,2.7)),(2340,(50,-3.5,2.7)),(2460,(61,-3.5,2.7))],[(37,9,1.1),(47,9,.9),(58,9,1)],35)
c7=camera(SHOTS[6][0],2461,2850,[(2461,(61,-3.5,2.7)),(2600,(72,-3.5,2.7)),(2850,(91,-2,2.7))],[(59,9,1.1),(70,10,1.1),(89,12,1.1)],38)
c8=camera(SHOTS[7][0],2851,3090,[(2851,(90,-9,4.2)),(3090,(100,-7,3.2))],[(105,15,2),(107,15,1.8)],29)
c9=camera(SHOTS[8][0],3091,3210,[(3091,(99,8,2.8)),(3210,(101,8,2.7))],[(104.2,15,1.4),(104.4,15,1.5)],35)
c10=camera(SHOTS[9][0],3211,3300,[(3211,(104,-7,3.1)),(3300,(110,-10,3.1))],[(112,16,2.1),(113,16,2.1)],30)
scene.camera=c1

def title(name,text,cam,at,size,start,end):
    d=bpy.data.curves.new(name,'FONT');d.body=text;d.align_x='CENTER';d.align_y='CENTER';d.size=size;d.space_line=1.05
    fontpath=ROOT/'assets/ui/fonts/Oswald.ttf'
    if fontpath.is_file():d.font=bpy.data.fonts.load(str(fontpath))
    d.materials.append(white);o=bpy.data.objects.new(name,d);titles.objects.link(o);o.parent=cam;o.location=at
    keys(o,'scale',[(1,(0,0,0)),(start-1,(0,0,0)),(start+12,(1,1,1)),(end-12,(1,1,1)),(end,(0,0,0)),(3300,(0,0,0))])
    return o
title('Название_игры','NO ONE\nSLEEPS ALONE',c3,(0,0,-4),.26,1080,1338)
title('Час_спустя','ЧАС СПУСТЯ',c4,(0,-.68,-4),.11,1360,1470)
for name,frame,payload in [
    ('SFX_NEAR_MISS',625,'oncoming_engine / brake / passengers'),
    ('SFX_IMPACT',1000,'metal / glass / scream / immediate sound cut'),
    ('TITLE_AND_CHECKPOINT',1051,'title'),
    ('TIME_JUMP_1_HOUR',1351,'world transition: +60min; do not simulate deaths of chosen group'),
    ('NPC_01_FALL',2290,'branch under snow, fall; record group memory'),
    ('NPC_02_DISTRACT',2490,'unresolved fate; never show guaranteed death'),
    ('DOOR_CLOSE',3205,'muffle wind; breath'),
    ('REVEAL_CUTAWAY',3220,'hide occluding front walls'),
    ('HANDOFF_GAMEPLAY',3300,'apply intro state exactly once, actual HUD, control enabled'),
]:
    marker=scene.timeline_markers.new(name,frame=frame)
    cue=empty(name,cues);cue['event_id']=name.lower();cue['frame']=frame;cue['payload']=payload

plan={'status':'animatic','fps':FPS,'duration_seconds':110,'scenario':'docs/INTRO_CUTSCENE.md','shots':[dict(id=n,start=s,end=e,description=t) for n,s,e,t in SHOTS], 'not_final':['vehicle art','clothed survivor art','contact animation polish','sound/dialogue','Godot runtime and skip integration']}
text=bpy.data.texts.new('README_ПРОЧИТАТЬ_СНАЧАЛА')
text.write('ВСТУПЛЕНИЕ — ПЕРВЫЙ ПОСТАНОВОЧНЫЙ МОНТАЖ, НЕ ФИНАЛЬНЫЙ РОЛИК\n110 секунд, 30 fps. Камеры привязаны к маркерам. Space — просмотр анимации.\nЧетверо SURVIVOR_SLOT заменяются выбранной группой в Godot. Дом — копия исходного .blend, оригинал не изменён.\nМанекены и готовые клипы: Quaternius CC0. Транспорт, лес и КПП — авторские постановочные объекты.\nЗвук пока размечен событиями, не озвучен. Физические контакты/выход/дверь требуют доработки. Пропуск, стартовое состояние, HUD — этап Godot.\n\n'+json.dumps(plan,ensure_ascii=False,indent=2))
# Brief blackout at impact and a genuine fade around the one-hour time jump.
scene.use_nodes=True
nodes=scene.node_tree.nodes;nodes.clear()
render=nodes.new('CompositorNodeRLayers');render.scene=scene
fade=nodes.new('CompositorNodeMixRGB');fade.blend_type='MIX';fade.inputs[2].default_value=(0,0,0,1)
output=nodes.new('CompositorNodeComposite')
scene.node_tree.links.new(render.outputs['Image'],fade.inputs[1]);scene.node_tree.links.new(fade.outputs[0],output.inputs['Image'])
for frame,value in [(1,0),(1000,0),(1002,.95),(1008,0),(1318,0),(1350,1),(1351,1),(1385,0),(3300,0)]:
    fade.inputs[0].default_value=value;fade.inputs[0].keyframe_insert(data_path='default_value',frame=frame)
scene.frame_set(260)
for area in bpy.context.screen.areas:
    if area.type=='VIEW_3D':
        area.spaces.active.region_3d.view_perspective='CAMERA';area.spaces.active.clip_end=500
        area.spaces.active.shading.type='MATERIAL'
        area.spaces.active.overlay.show_overlays=False
OUTPUT.parent.mkdir(parents=True,exist_ok=True)
scene.render.filepath=str(OUTPUT.parent/'preview/frame_')
bpy.ops.wm.save_as_mainfile(filepath=str(OUTPUT))
(OUTPUT.parent/'shot_plan.json').write_text(json.dumps(plan,ensure_ascii=False,indent=2),encoding='utf-8')
print('INTRO_SAVED',str(OUTPUT),'objects',len(scene.objects),'cameras',len(cameras.objects),'frames',scene.frame_end)
