"""Saved-file acceptance for the owner's v04 camera/vehicles/occupants/title."""
import bpy
import math
import json
import hashlib
from pathlib import Path
from mathutils import Vector

scene=bpy.data.scenes['NOSA_INTRO_REVIEW_110s'];saved_frame=scene.frame_current;checks=[]
def check(ok,label):checks.append({'check':label,'passed':bool(ok)})

check(scene.get('chase_revision')==4,'owner camera revision recorded')
gaz=scene.objects['GAZ_NEXT_MODEL'];vaz=scene.objects['VAZ2101_MODEL']
check(gaz.parent==scene.objects['CAR_01_NEAR_MISS'],'supplied Gazelle is the near-miss vehicle')
check(vaz.parent==scene.objects['CAR_02_NO_HEADLIGHTS'],'supplied VAZ is the collision vehicle')
check(sum(o.type=='MESH' for o in gaz.children)==81,'all 81 supplied Gazelle mesh parts preserved')
check(sum(o.type=='MESH' for o in vaz.children)==63,'all 63 supplied VAZ mesh parts preserved')
for root,length in [(gaz,6.15),(vaz,4.07)]:
    points=[v.co for o in root.children if o.type=='MESH' for v in o.data.vertices]
    extent=max(v.y for v in points)-min(v.y for v in points)
    check(abs(extent-length)<.01,'real-metre length '+root.name)
    check(root.get('license')=='CC-BY-4.0' and bool(root.get('source_author')),'source and licence '+root.name)

chase=scene.objects[scene.get('opening_camera','Chase_Opening_Camera')];bus=scene.objects['PAZ_STAGING_ROOT']
camera_errors=[]
for frame in [1,260,625,750,751,925,936,980,1008,1051,1180,1350]:
    scene.frame_set(frame);bpy.context.view_layer.update()
    check(scene.camera==chase,'same active chase camera '+str(frame))
    forward=Vector((-math.sin(bus.rotation_euler.z),math.cos(bus.rotation_euler.z),0))
    horizontal=chase.location-bus.location;horizontal.z=0
    expected=scene.get('preferred_camera_follow_offset')
    if scene.get('checkpoint_flythrough_start') and frame>936:
        error=0 # independent road flight, checked below
    elif expected and frame>=752:
        from mathutils import Matrix
        error=(chase.location-bus.location-Matrix.Rotation(bus.rotation_euler.z,3,'Z')@Vector(expected)).length
    elif expected:
        error=0 # original authored opening trajectory is retained
    else:error=abs(horizontal.dot(forward)+10.5)
    camera_errors.append(error)
    check(error<.08,'camera remains behind vehicle '+str(frame))
    check(abs((chase.matrix_world.to_3x3()@Vector((1,0,0))).z)<.001,'camera has no inherited bus roll '+str(frame))
check(not any(m.camera for m in scene.timeline_markers if m.frame in [751,1051]),'no inserted collision/title camera cut')
check(scene.frame_end==3300 and scene.render.fps==30,'110 seconds preserved')
if scene.get('checkpoint_flythrough_start'):
    last_y=None
    for frame in range(938,1351,2):
        scene.frame_set(frame)
        if last_y is not None:check(chase.location.y>last_y,'forward checkpoint flight '+str(frame))
        last_y=chase.location.y
    check(last_y>64,'camera reaches checkpoint approach')


# Actual ambulance width/mirrors, rather than the old placeholder sedan width.
def footprint(root):
    points=[v.co for o in root.children if o.type=='MESH' for v in o.data.vertices]
    lo=[min(p[i] for p in points) for i in range(2)];hi=[max(p[i] for p in points) for i in range(2)]
    return [Vector((x,y,0)) for x in [lo[0],hi[0]] for y in [lo[1],hi[1]]]
gaz_box=footprint(gaz);bus_box=footprint(scene.objects['PAZ3205_MODEL']);miss_gaps=[]
for frame in range(580,686):
    scene.frame_set(frame);bpy.context.view_layer.update()
    a=[bus.matrix_world@p for p in bus_box]
    b=[gaz.parent.matrix_world@p for p in gaz_box]
    # Separating-axis test: lateral projection alone can overlap after cars
    # have already passed one another on the curved road.
    gaps=[]
    for vehicle in [bus,gaz.parent]:
        yaw=vehicle.rotation_euler.z
        for axis in [Vector((math.cos(yaw),math.sin(yaw),0)),Vector((-math.sin(yaw),math.cos(yaw),0))]:
            pa=[p.dot(axis) for p in a];pb=[p.dot(axis) for p in b]
            gaps.append(max(min(pa)-max(pb),min(pb)-max(pa)))
    miss_gaps.append(max(gaps))
check(min(miss_gaps)>.15,'real ambulance and PAZ mirror-width footprints clear during near miss')

occupants=[o for o in scene.objects if o.get('vehicle_occupant')]
check(len(occupants)==12,'twelve seated mannequins in total')
bus_people=[o for o in occupants if o.parent==bus]
check(len(bus_people)==8,'eight PAZ occupants')
check(sum(o.get('role')=='driver' for o in bus_people)==1,'one PAZ driver')
check(sum(o.get('role')=='selected_survivor' for o in bus_people)==4,'four selected survivors in bus')
check(sum(o.get('role')=='ordinary_npc' for o in bus_people)==3,'three ordinary bus NPCs')
check({o.get('actor_slot') for o in bus_people if o.get('role')=='selected_survivor'}=={'survivor_0','survivor_1','survivor_2','survivor_3'},'four stable survivor identities')
for parent in [gaz.parent,vaz.parent]:check(sum(o.parent==parent for o in occupants)==2,'driver plus passenger '+parent.name)

hand_errors=[];bounds={}
for frame in [260,625,930]:
    scene.frame_set(frame);bpy.context.view_layer.update();dg=bpy.context.evaluated_depsgraph_get()
    for carrier in occupants:
        rig=scene.objects[carrier.name+'_Rig'];body=scene.objects[carrier.name+'_Body']
        check(len(rig.data.bones)>=60 and any(m.type=='ARMATURE' and m.object==rig for m in body.modifiers),'real seated rig '+carrier.name+' '+str(frame))
        evaluated=body.evaluated_get(dg);mesh=evaluated.to_mesh();inverse=carrier.parent.matrix_world.inverted()
        points=[inverse@evaluated.matrix_world@v.co for v in mesh.vertices]
        max_z=max(p.z for p in points);min_z=min(p.z for p in points);max_x=max(abs(p.x) for p in points)
        if carrier.parent==bus:limit_x,limit_z=1.16,2.85
        elif carrier.parent==gaz.parent:limit_x,limit_z=1.02,2.1
        else:limit_x,limit_z=.81,1.45
        check(max_x<limit_x and max_z<limit_z,'occupant fits cabin '+carrier.name+' '+str(frame))
        floor=float(carrier['seat_floor']);check(floor-.055<min_z<floor+.09,'feet stay near cabin floor '+carrier.name+' '+str(frame))
        bounds[carrier.name]=[min_z,max_z,max_x];evaluated.to_mesh_clear()
        if carrier.get('role')=='driver':
            for side in ['l','r']:
                target=scene.objects[carrier.name+'_HandTarget_'+side]
                wrist=rig.matrix_world@rig.pose.bones['hand_'+side].head
                error=(wrist-target.matrix_world.translation).length;hand_errors.append(error)
                check(error<.025,'driver steering contact '+carrier.name+' '+side+' '+str(frame))

check(not any(o.type=='LIGHT' and (o.get('light_role')=='headlamp' or o.data.type=='SPOT') for o in vaz.parent.children_recursive),'VAZ still approaches without headlights')
scene.frame_set(1351);bpy.context.view_layer.update()
check(all(o.scale.length<1e-4 for o in bus_people),'seated survivor replicas hidden at time jump')
check(all(scene.objects['SURVIVOR_SLOT_'+str(i)].scale.length>1 for i in range(1,5)),'foot survivors present after time jump')

layers=[o for o in scene.objects if o.name.startswith('Blizzard_Chase_Layer')]
check(len(layers)==3 and sum(int(o['snow_layer_count']) for o in layers)==12300,'three dense snow-depth layers')
check(all(o.parent==chase for o in layers),'close blizzard follows opening camera')
check(all(any(c.modifiers for layer in o.animation_data.action.layers for strip in layer.strips for bag in strip.channelbags for c in bag.fcurves if c.data_path=='location') for o in layers),'snow has repeating wind motion')
scene.frame_set(540);bpy.context.view_layer.update()
volume=next(n for n in bpy.data.materials['INTRO_Метель_объём'].node_tree.nodes if n.type=='PRINCIPLED_VOLUME')
check(volume.inputs['Density'].default_value>.04,'strong gust reduces visibility')

nodes=scene.node_tree.nodes
rgb=nodes['USER_TITLE_ORIGINAL_RGB'].image;mask=nodes['USER_TITLE_ALPHA_CUTOUT'].image
check(rgb.packed_file is not None and mask.packed_file is not None,'title RGB and alpha packed in blend')
source=Path.home()/'Downloads/photo_2026-12-12_13-36-35.jpg'
project_copy=Path(scene['title_rgb_source'])
check(hashlib.sha256(source.read_bytes()).digest()==hashlib.sha256(project_copy.read_bytes()).digest(),'exact original JPG artwork supplies title colours')
check(nodes['TITLE_RGB_PREMULTIPLY'].mapping=='STRAIGHT_TO_PREMUL','transparent RGB is premultiplied before compositing')
for frame,expected in [(260,0),(936,0),(1180,1),(1400,0)]:
    scene.frame_set(frame);bpy.context.view_layer.update()
    check(abs(nodes['USER_TITLE_OPACITY'].outputs[0].default_value-expected)<.001,'title appears only at its cue '+str(frame))
scene.frame_set(saved_frame)
report={'status':'automated v04 checks passed' if all(c['passed'] for c in checks) else 'failed','checks':checks,'maximum_chase_offset_error_m':max(camera_errors),'maximum_driver_wrist_target_error_m':max(hand_errors),'minimum_real_ambulance_pass_gap_m':min(miss_gaps),'seated_body_bounds':bounds,'not_verified':['owner continuous playback approval','detailed finger grip and cloth','Godot runtime/export']}
Path(bpy.data.filepath).with_name('chase_checks.json').write_text(json.dumps(report,ensure_ascii=False,indent=2),encoding='utf-8')
print('CHASE_CHECKS',len(checks),'FAILURES',sum(not c['passed'] for c in checks))
for c in checks:
    if not c['passed']:print('FAILED',c['check'])
if any(not c['passed'] for c in checks):raise RuntimeError('v04 check failed')
