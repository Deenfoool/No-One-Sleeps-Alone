"""Replace the checkpoint and revise weather and escape staging in v05."""
import bpy, math, random, sys
from pathlib import Path
from mathutils import Vector
sys.path.insert(0,str(Path(__file__).parent))
import intro_landscape_math as land

s=bpy.context.scene
archive=next(c for c in s.collection.children if c.name.startswith('90_'))
def curves(obj):
    action=obj.animation_data.action
    return [fc for layer in action.layers for strip in layer.strips for bag in strip.channelbags for fc in bag.fcurves]
def linear(obj, path):
    for fc in curves(obj):
        if fc.data_path==path:
            for key in fc.keyframe_points:key.interpolation='LINEAR'

source=Path('D:/NoOneSleepsAlone/intro-cutscene/military-checkpoint.glb')
names=bpy.app.driver_namespace.get('storm_checkpoint')
if not names:
    before=set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=str(source))
    names=[o.name for o in set(bpy.data.objects)-before]
parts=[bpy.data.objects[name] for name in names]
for obj in list(s.objects):
    if obj.name.startswith(('КПП_','Столб_КПП','Шлагбаум','Красная_полоса_шлагбаума')):
        for collection in list(obj.users_collection):collection.objects.unlink(obj)
        archive.objects.link(obj)
x,y,z=land.road_point(82)
s.view_settings.exposure=-1.05
checkpoint=bpy.data.objects.new('КПП_Mint_CC0',None)
s.collection.objects.link(checkpoint)
checkpoint['source']='https://mint.gg/free-3d-models/military-checkpoint'
checkpoint['license']='CC0-1.0'
for obj in parts:
    if obj.parent is None:obj.parent=checkpoint
checkpoint.location=(x,y,z+3.1)
checkpoint.scale=(6,6,6)
checkpoint.rotation_euler.z=-math.atan(land.road_slope(82))
title=next(o for o in s.objects if o.name.startswith('ЗАСТАВКА_ЛОГОТИП'))
title.parent=None
title.location=(x,y-.45,z+6.6)
title.rotation_euler=(math.pi/2,0,checkpoint.rotation_euler.z)
title.data.transform(__import__('mathutils').Matrix.Scale(38,4))
title['world_anchor']='КПП_Mint_CC0'
title.name='ЗАСТАВКА_НАД_КПП'
opacity=title.data.materials[0].node_tree.nodes['Title_Opacity'].outputs[0]
for frame,value in [(1070,0),(1100,0),(1170,0),(1200,1),(1318,1),(1338,0)]:
    opacity.default_value=value
    opacity.keyframe_insert(data_path='default_value',frame=frame)

fog=next(n for n in bpy.data.materials['INTRO_Метель_объём'].node_tree.nodes if n.type=='PRINCIPLED_VOLUME')
for f,value in [(1,.105),(180,.14),(360,.12),(540,.15),(750,.13),(936,.14),(1100,.11),(1190,.08),(1350,.048),(1400,.09),(1950,.11),(2600,.095),(3300,.08)]:
    fog.inputs['Density'].default_value=value
    fog.inputs['Density'].keyframe_insert(data_path='default_value',frame=f)
# Fill the camera field with several depths of streaks, with independent wind cycles.
for layer in range(3):
    obj=s.objects[f'Blizzard_Chase_Layer_{layer}']
    old=obj.data
    rng=random.Random(650+layer)
    verts=[];faces=[]
    for i in range([6200,12500,22000][layer]):
        px=rng.uniform(-42,45);py=rng.uniform(-23,23)
        pz=-rng.uniform([2,6,14][layer],[19,37,67][layer])
        width=rng.uniform(.012,.036)*(1+layer*.22)
        length=rng.uniform(.25,.78)*(1+layer*.38)
        k=len(verts)
        verts.extend([(px,py,pz),(px+width,py-width,pz),(px-length,py-length*.29,pz)])
        faces.append((k,k+1,k+2))
    mesh=bpy.data.meshes.new(f'Whiteout_Depth_{layer}')
    mesh.from_pydata(verts,[],faces)
    mesh.materials.append(old.materials[0])
    obj.data=mesh
    for fc in curves(obj):
        if fc.data_path=='location' and fc.array_index==0:
            fc.keyframe_points[-1].co.y=-29-layer*4
            fc.update()
world=s.objects['Пурга_ветер']
world.scale=(1.03,1.03,1.03)
# Frost is a mask in glass-local coordinates, so it remains on the bus through the crash.
glass=bpy.data.materials['PAZ_Стекло_серое']
n=glass.node_tree.nodes; links=glass.node_tree.links
p=next(n for n in n if n.type=='BSDF_PRINCIPLED')
out=next(n for n in n if n.type=='OUTPUT_MATERIAL')
coords=n.new('ShaderNodeTexCoord')
noise=n.new('ShaderNodeTexNoise');noise.inputs['Scale'].default_value=9
links.new(coords.outputs['Object'],noise.inputs['Vector'])
ramp=n.new('ShaderNodeValToRGB')
ramp.color_ramp.elements[0].position=.35
ramp.color_ramp.elements[1].position=.57
links.new(noise.outputs['Fac'],ramp.inputs[0])
snow=n.new('ShaderNodeBsdfPrincipled')
snow.inputs['Base Color'].default_value=(.51,.61,.68,1)
snow.inputs['Roughness'].default_value=.79
bump=n.new('ShaderNodeBump');bump.inputs['Strength'].default_value=.26
bump.inputs['Distance'].default_value=.014;links.new(noise.outputs['Fac'],bump.inputs['Height']);links.new(bump.outputs['Normal'],snow.inputs['Normal'])
mix=n.new('ShaderNodeMixShader')
links.new(ramp.outputs[0],mix.inputs[0]);links.new(p.outputs[0],mix.inputs[1]);links.new(snow.outputs[0],mix.inputs[2]);links.new(mix.outputs[0],out.inputs['Surface'])

# The authored death and distraction cues remain the anchors for the two NPCs.
actors=[s.objects[f'SURVIVOR_SLOT_{i}'] for i in range(1,5)]+[s.objects['NPC_01_FALLS'],s.objects['NPC_02_DISTRACTS']]
styles=[('Sprint_Loop',1.05,0),('Jog_Fwd_Loop',.89,13),('Crouch_Fwd_Loop',1.02,25),('Walk_Loop',1.24,6),('Jog_Fwd_Loop',.76,19),('Walk_Loop',1.38,34)]
waypoints=[
 [(1951,13,8),(2070,26,8.0),(2191,39,8.6),(2461,62,8.7),(2851,94,12.6)],
 [(1951,13.7,8.35),(2082,23.5,9.45),(2191,35.8,9.5),(2461,58,9.8),(2851,91.6,13)],
 [(1951,14.4,8.7),(2089,24.4,10.6),(2191,33.2,10.5),(2461,55.3,10.1),(2851,89,13.1)],
 [(1951,15.1,9.05),(2110,22.0,7.3),(2191,29,7.6),(2461,49,7.9),(2851,84,11.3)],
 [(1951,11,8),(2080,21,8.0),(2191,31.0,8.4),(2290,42,8)],
 [(1951,12,10),(2086,22,11.3),(2191,30.5,11.0),(2490,58,10)],
]
waits=[(100.9,14.1),(100.2,15.5),(99.5,14.6),(99.0,16.0)]
for i,actor in enumerate(actors):
    rig=next(o for o in actor.children if o.type=='ARMATURE')
    strips=[st for track in rig.animation_data.nla_tracks for st in track.strips]
    track=next(t for t in rig.animation_data.nla_tracks if any(st.action.name=='Jog_Fwd_Loop' for st in t.strips))
    run=next(st for st in track.strips if st.action.name=='Jog_Fwd_Loop')
    old_end=int(run.frame_end)
    clip,rate,phase=styles[i]
    finish=[2958,2988,3019,3050,2290,2490][i]
    track.strips.remove(run)
    action=bpy.data.actions[clip]
    run=track.strips.new(f'Перебежка_{i+1}',1951,action)
    run.use_animated_time=True
    run.use_animated_time_cyclic=True
    start=float(action.frame_range[0])
    for f in range(1951,finish+1,3):
        t=f-1951
        # The injured survivor alternates a shortened planted step and a quick recovery.
        limp=5.0*math.sin(t*math.tau/34) if i==3 else 0
        run.strip_time=start+phase+t*rate+limp
        run.keyframe_insert(data_path='strip_time',frame=f)
    run.frame_end=finish
    actor['escape_style']=f'{clip} | cadence={rate} | phase={phase}'
    for fc in curves(actor):
        if fc.data_path=='location':
            for j in range(len(fc.keyframe_points)-1,-1,-1):
                if fc.keyframe_points[j].co.x>=1951:fc.keyframe_points.remove(fc.keyframe_points[j],fast=True)
    route=[(f,x,y,land.ground(x,y)+.015) for f,x,y in waypoints[i]]
    if i<4:
        wx,wy=waits[i]
        start_entry=[3010,3048,3088,3125][i]
        arrive=finish
        route.extend([(arrive,wx,wy,.015),(start_entry,wx,wy,.015),(start_entry+16,102,15,.015),
                      (start_entry+34,103.4,15,.30),(start_entry+56,104.6,15,.615),
                      (start_entry+83,106+i*.55,15,.615),(3300,106+i*.55,15,.615)])
        # End the existing walk/idle sections at the new entrance beats.
        walk=next(st for st in strips if st.action.name=='Walk_Loop' and st.frame_start>=3000)
        idle=next(st for st in strips if st.action.name=='Idle_Loop' and st.frame_start>3100)
        idle.frame_start=start_entry+83
        idle.frame_end=3300
        walk.frame_end=start_entry+83
        walk.frame_start=start_entry
        elsewhere=rig.animation_data.nla_tracks.new()
        hold=elsewhere.strips.new('Ждёт входа',arrive,bpy.data.actions['Idle_Loop'])
        hold.frame_end=start_entry
        actor['entry_wait']=(wx,wy)
    else:
        route.append((3300,*route[-1][1:]))
    for f,x1,y1,z1 in route:
        actor.location=(x1,y1,z1)
        actor.keyframe_insert(data_path='location',frame=f)
    linear(actor,'location')

# Finish the checkpoint framing and add blowing snow to the on-foot cameras.
checkpoint.rotation_euler.z+=math.pi
title.location.z-=.36
title.data.transform(__import__('mathutils').Matrix.Scale(.86,4))
next(n for n in title.data.materials[0].node_tree.nodes if n.type=='EMISSION').inputs['Strength'].default_value=3
lamp=bpy.data.lights.new('КПП_Подсветка_въезда','AREA')
lamp.energy=720;lamp.color=(.75,.84,1);lamp.shape='DISK';lamp.size=4
lo=bpy.data.objects.new(lamp.name,lamp);s.collection.objects.link(lo)
lo.location=(x-2,y-5,z+5.7)
lo.rotation_euler=(Vector((x,y,z+1.6))-lo.location).to_track_quat('-Z','Y').to_euler()
for mark in s.timeline_markers:
    if mark.frame<1351 or not mark.camera:continue
    for layer in [0,1]:
        original=s.objects[f'Blizzard_Chase_Layer_{layer}']
        snow_obj=original.copy()
        snow_obj.name=f'Пурга_кадр_{mark.frame}_{layer}'
        s.collection.objects.link(snow_obj)
        snow_obj.parent=mark.camera
        # The layer is outside the visible frustum of other cameras only
        # during its active interval. Disable it explicitly at the cuts.
        snow_obj.animation_data.action=original.animation_data.action.copy()
        end=min((m.frame for m in s.timeline_markers if m.camera and m.frame>mark.frame),default=3301)
        for f,value in [(1,0),(mark.frame-1,0),(mark.frame,1),(end-1,1),(end,0)]:
            snow_obj.scale=(value,)*3
            snow_obj.keyframe_insert(data_path='scale',frame=f)
        for fc in curves(snow_obj):
            if fc.data_path=='scale':
                for key in fc.keyframe_points:
                    if 1350<=key.co.x<mark.frame-1:key.co.y=0
                    key.interpolation='CONSTANT'
                fc.update()
# Match the snow terrain between route waypoints and give the injured actor an uneven torso sway.
for i,actor in enumerate(actors):
    loc={fc.array_index:fc for fc in curves(actor) if fc.data_path=='location'}
    end=[2958,2988,3019,3050,2290,2490][i]
    for f in range(1956,end,5):
        px,py=loc[0].evaluate(f),loc[1].evaluate(f)
        loc[2].keyframe_points.insert(f,land.ground(px,py)+.015,options={'FAST'}).interpolation='LINEAR'
    loc[2].update()
    if i==3:
        for f in range(1951,3051,4):
            t=f-1951
            actor.rotation_euler.x=.125*math.sin(t*math.tau/34)+.05
            actor.keyframe_insert(data_path='rotation_euler',index=0,frame=f)
        for f in [1950,3052]:
            actor.rotation_euler.x=0
            actor.keyframe_insert(data_path='rotation_euler',index=0,frame=f)
s['intro_storm_revision']=6
s.frame_set(1290)
s.camera=s.objects['01_ПАЗ_в_пурге']
bpy.ops.wm.save_as_mainfile(filepath=str(source.with_name('Intro_Cutscene_STORM_v06.blend')),compress=True)
print('STORM_V06_SAVED')
