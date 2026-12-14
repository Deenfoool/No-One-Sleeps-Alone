"""Run in the saved v02 Blender scene: asset, geometry, clearance and contact checks."""
import bpy
import json
import math
import sys
from pathlib import Path
from mathutils import Vector

sys.path.insert(0,str(Path(__file__).resolve().parent))
import intro_landscape_math as lm
scene=bpy.data.scenes['NOSA_INTRO_REVIEW_110s'];saved_frame=scene.frame_current
checks=[]
def check(ok,label):checks.append({'check':label,'passed':bool(ok)})

terrain=scene.objects['Terrain_440x560m']
check(scene.get('map_area_multiplier')==4 and terrain.dimensions.x==440 and terrain.dimensions.y==560,'four times original map area, real metres')
check(terrain['height_max']-terrain['height_min']>14,'actual mesh relief exceeds fourteen metres')
forest=next(c for c in scene.collection.children if c.name.startswith('12_Густой'))
check(len(forest.objects)>=7500,'dense forest contains at least 7500 trees')
check(len({o.data.as_pointer() for o in forest.objects})<=(8 if scene.get('intro_polish_revision',0)>=5 else 6),'shared species/LOD meshes, no duplicated tree geometry')
check(all(not lm.excluded_tree(o.location.x,o.location.y) for o in forest.objects),'trees leave the road, escape corridor and house entrance open')
check(all(abs(o.location.z-lm.ground(o.location.x,o.location.y)+.025)<1e-4 for o in forest.objects),'every tree anchor follows actual terrain')
ids={'7dbc5c1a-23a3-45f0-b25c-f2c692431e7e','d4c35dba-5fd3-414d-8440-0ef3fd828beb'}
check({o.get('forest_asset') for o in forest.objects}==ids,'both requested BlenderKit assets are used')
for species in ['Birch','Fir']:
    for lod in range(3):
        o=bpy.data.objects['BK_'+species+'_LOD'+str(lod)]
        z=[v.co.z for v in o.data.vertices]
        check(min(z)<.02 and max(z)>10,'preserved full lower stem '+o.name)
        check(len(o.data.uv_layers)>0,'bark UVs retained '+o.name)

real=scene.objects['PAZ3205_MODEL']
check(real.get('author')=='mamont nikita' and real.get('license')=='CC-BY-4.0','supplied PAZ provenance retained')
parts=[o for o in real.children if o.type=='MESH' and o.get('source_material') is not None]
check(len(parts)==41,'all supplied bus mesh parts imported, including small glass/lights')
check(sum(o.get('source_material')=='Color_008' for o in parts)==6,'six real bus tyres preserved')
colors={m.name for o in parts for m in o.data.materials}
check('PAZ_Заводская_слоновая_кость' in colors and 'PAZ_Заводская_красная_полоса' in colors,'factory white and red body materials applied')

errors=[];lane_errors=[];near_gaps=[]
for frame in [1,100,260,400,540,600,625,650,735,820,940,995]:
    if frame>=scene.get('crash_contact_frame',3301):continue
    scene.frame_set(frame);bpy.context.view_layer.update()
    bus=scene.objects['PAZ_STAGING_ROOT'];lane_errors.append(lm.road_distance(bus.location.x,bus.location.y))
    for wheel in parts:
        if wheel.get('source_material')!='Color_008':continue
        center=wheel.matrix_world.translation;axis=(wheel.matrix_world.to_3x3()@Vector((1,0,0))).normalized()
        down=Vector((0,0,-1));radial=(down-axis*down.dot(axis)).normalized();p=center+radial*.5226
        distance=lm.road_distance(p.x,p.y)
        surface=lm.road_z(p.y)+.025+.065*max(0,1-(distance/3.6)**2)
        errors.append(p.z-surface)
check(min(errors)>-.04 and max(errors)<.04,'sampled bus tyre contact stays within four centimetres')
check(max(lane_errors)<2.6,'bus follows the right lane on the curved road')
for frame in range(615,637,3):
    scene.frame_set(frame);bpy.context.view_layer.update()
    a=scene.objects['PAZ_STAGING_ROOT'].location;b=scene.objects['CAR_01_NEAR_MISS'].location
    y=(a.y+b.y)/2;normal=Vector((1,-lm.road_slope(y),0)).normalized()
    near_gaps.append(abs((a-b).dot(normal))-(2.5/2+1.75/2))
check(min(near_gaps)>.4,'first car passes with clearance, no accidental first collision')

for marker in [m for m in scene.timeline_markers if m.camera]:
    for frame in [marker.frame,int(marker.camera['shot_end'])]:
        scene.frame_set(frame);bpy.context.view_layer.update();camera=marker.camera
        check(camera.location.z-lm.ground(camera.location.x,camera.location.y)>1,'camera remains above landscape '+str(frame))
check(scene.render.fps==30 and scene.frame_end==3300,'110-second approved montage preserved')
missing=[i.filepath for i in bpy.data.images if i.source=='FILE' and i.filepath and not i.packed_file and not Path(bpy.path.abspath(i.filepath)).is_file()]
check(not missing,'no missing texture files after new save path')
scene.frame_set(saved_frame)
report={'status':'automated landscape checks passed' if all(c['passed'] for c in checks) else 'failed','checks':checks,'trees':len(forest.objects),'height_range_m':[terrain['height_min'],terrain['height_max']],'tyre_clearance_m':[min(errors),max(errors)],'near_miss_min_gap_m':min(near_gaps),'not_verified':['final clothed survivors','final audio','Godot runtime','continuous owner playback approval']}
Path(bpy.data.filepath).with_name('landscape_checks.json').write_text(json.dumps(report,ensure_ascii=False,indent=2),encoding='utf-8')
print('LANDSCAPE_CHECKS',len(checks),'FAILURES',sum(not c['passed'] for c in checks))
for c in checks:
    if not c['passed']:print('FAILED',c['check'])
if any(not c['passed'] for c in checks):raise RuntimeError('Landscape check failed')
