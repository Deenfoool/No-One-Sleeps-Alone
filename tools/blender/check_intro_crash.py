"""Saved-file crash acceptance: event ordering, deformation, glass and ground."""
import bpy
import json
import math
import sys
from pathlib import Path
from mathutils import Vector
from mathutils.bvhtree import BVHTree

sys.path.insert(0,str(Path(__file__).resolve().parent))
import intro_crash_math as cm
scene=bpy.data.scenes['NOSA_INTRO_REVIEW_110s'];saved_frame=scene.frame_current
checks=[]
def check(ok,label):checks.append({'check':label,'passed':bool(ok)})

check(scene.get('crash_revision')==3,'crash revision recorded')
check(scene.get('crash_contact_frame')==936 and scene.get('crash_side_hit_frame')==1008,'collision precedes side contact')
check(scene.frame_end==3300 and scene.render.fps==30,'110-second montage preserved')
markers=[m for m in scene.timeline_markers if m.camera]
expected_shots=8 if scene.get('chase_revision',0)>=4 else 10
check(len(markers)==expected_shots,'montage cuts follow owner-approved camera revision')
check(scene.timeline_markers['SFX_IMPACT'].frame==936,'impact sound cue follows actual contact')
bus=scene.objects['PAZ_STAGING_ROOT'];model=scene.objects['PAZ3205_MODEL'];car=scene.objects['CAR_02_NO_HEADLIGHTS']
parts=[o for o in model.children if o.type=='MESH']
check(sum(o.get('source_material') is not None for o in parts)==41,'supplied PAZ still has all original mesh parts')
body=next(o for o in parts if o.get('source_material')=='FrontColor' and len(o.data.vertices)>60000)
scene.frame_set(935);bpy.context.view_layer.update()
check(all(abs(o.data.shape_keys.key_blocks['Crash_Frontal'].value)<1e-5 for o in parts if o.data.shape_keys and 'Crash_Frontal' in o.data.shape_keys.key_blocks),'all frontal damage absent before contact')
check(all(abs(o.data.shape_keys.key_blocks['Crash_RightSide'].value)<1e-5 for o in parts if o.data.shape_keys and 'Crash_RightSide' in o.data.shape_keys.key_blocks),'ground damage absent before contact')
check(abs(scene.objects['CrashGlass_Impact'].scale.x)<1e-5,'damaged glass invisible before contact')
scene.frame_set(950);bpy.context.view_layer.update()
check(body.data.shape_keys.key_blocks['Crash_Frontal'].value>.99,'body crumples after first impact')
base=body.data.shape_keys.key_blocks['Basis'];front=body.data.shape_keys.key_blocks['Crash_Frontal']
check(max((a.co-b.co).length for a,b in zip(base.data,front.data))>.55,'frontal deformation changes real mesh coordinates')
check(max((a.co-b.co).length for a,b in zip(base.data,front.data) if a.co.y< -1)<1e-5,'front impact leaves rear body intact')
check(scene.objects['CrashGlass_Impact'].scale.x>.99 and scene.objects['CrashGlass_GroundContact'].scale.x<.01,'impact glazing precedes ground-contact glazing')
scene.frame_set(1020);bpy.context.view_layer.update()
check(body.data.shape_keys.key_blocks['Crash_RightSide'].value>.99,'ground-side dents appear at landing')
check(scene.objects['CrashGlass_GroundContact'].scale.x>.99 and scene.objects['CrashGlass_Impact'].scale.x<.01,'side glass changes only at side contact')
check(len(scene.objects['CrashGlass_GroundContact'].data.polygons)<len(scene.objects['CrashGlass_Impact'].data.polygons),'ground contact opens additional real glass holes')
check(sum(o.name.startswith('Windshield_') for o in scene.objects)>=20,'retained windscreen has radial and web fractures')
if scene.get('chase_revision',0)>=4:
    check('VAZ2101_MODEL' in scene.objects and sum(o.type=='MESH' for o in scene.objects['VAZ2101_MODEL'].children)==63,'supplied VAZ replaces authored sedan shell')
else:
    check(any(o.name.startswith('ImpactSedan_SteelShell') and o.parent==car for o in scene.objects),'opposing sedan uses detailed deformable shell')
check(not any(o.type=='LIGHT' and (o.get('light_role')=='headlamp' or o.data.type=='SPOT') for o in car.children_recursive),'second car still approaches without headlights')

scene.frame_set(936);bpy.context.view_layer.update()
bus_nose=bus.matrix_world@Vector((-.9,3.50,.9));car_nose=car.matrix_world@Vector((0,-2.05,.9))
check(abs(bus_nose.y-car_nose.y)<.12 and abs(bus_nose.x-car_nose.x)<.45,'opposing noses meet at impact, offset overlap')
scene.frame_set(1400);bpy.context.view_layer.update()
check(abs(bus.rotation_euler.y-math.pi/2)<.005,'bus settles on one side after the time jump')
check(all(o.data.energy<.01 for o in scene.objects if o.type=='LIGHT' and o.parent==bus),'headlight beams fail after impact')

vertices=[];faces=[]
land=next(c for c in scene.collection.children if c.name.startswith('11_'))
for o in land.objects:
    if o.type!='MESH':continue
    n=len(vertices);vertices.extend(o.matrix_world@v.co for v in o.data.vertices);faces.extend(tuple(n+i for i in p.vertices) for p in o.data.polygons)
bvh=BVHTree.FromPolygons(vertices,faces)
def ground(x,y):
    point,_,_,_=bvh.ray_cast(Vector((x,y,30)),Vector((0,0,-1)),80)
    return point.z if point is not None else -100

contacts=[]
for frame in [980,994,1008,1014,1058,1400]:
    scene.frame_set(frame);bpy.context.view_layer.update();dg=bpy.context.evaluated_depsgraph_get();lowest=100
    for o in parts:
        if o.scale.length<.1:continue
        evaluated=o.evaluated_get(dg);mesh=evaluated.to_mesh()
        for index in range(0,len(mesh.vertices),17):
            p=evaluated.matrix_world@mesh.vertices[index].co;lowest=min(lowest,p.z-ground(p.x,p.y))
        evaluated.to_mesh_clear()
    contacts.append((frame,lowest));check(-.07<lowest<.07,'real deformed vehicle contacts mesh terrain '+str(frame))

debris=next(c for c in scene.collection.children if c.name.startswith('14_CRASH'))
check(len(debris.objects)==142,'142 individually animated glass and material fragments')
scene.frame_set(935);bpy.context.view_layer.update()
check(all(o.scale.length<1e-4 for o in debris.objects),'no premature glass/debris')
scene.frame_set(1400);bpy.context.view_layer.update()
gaps=[o.location.z-ground(o.location.x,o.location.y) for o in debris.objects]
check(all(.001<gap<.012 for gap in gaps),'all settled fragments rest on actual road/snow mesh')
check(all(o.get('debris_birth',0)>=936 for o in debris.objects),'debris births match collision stages')
finite=True
for frame in range(900,1060,3):
    scene.frame_set(frame);bpy.context.view_layer.update()
    for o in [bus,car]:finite=finite and all(math.isfinite(v) for row in o.matrix_world for v in row)
check(finite,'all sampled crash transforms finite')
scene.frame_set(3300);bpy.context.view_layer.update()
check(all(scene.objects['SURVIVOR_SLOT_'+str(i)].location.x>=106 for i in range(1,5)),'all four selected survivors still arrive at house')
scene.frame_set(saved_frame)
report={'status':'automated crash checks passed' if all(c['passed'] for c in checks) else 'failed','checks':checks,'contact_gaps_m':contacts,'settled_fragment_gaps_m':[min(gaps),max(gaps)],'method':scene.get('crash_method'),'not_verified':['owner continuous playback acceptance','full soft-body crash physics','final cinematic audio','Godot runtime/export']}
Path(bpy.data.filepath).with_name('crash_checks.json').write_text(json.dumps(report,ensure_ascii=False,indent=2),encoding='utf-8')
print('CRASH_CHECKS',len(checks),'FAILURES',sum(not c['passed'] for c in checks))
for c in checks:
    if not c['passed']:print('FAILED',c['check'])
if any(not c['passed'] for c in checks):raise RuntimeError('Crash check failed')
