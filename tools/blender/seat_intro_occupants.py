"""Twelve rigged, seated mannequins: eight PAZ, two GAZ, two VAZ.

Four bus passengers reference the four existing survivor slots. Seated staging
representations vanish at the one-hour transition, when the foot actors appear.
No additional NPC death or gameplay state is invented.
"""
import bpy
import math
from pathlib import Path
from mathutils import Vector

scene=bpy.data.scenes['NOSA_INTRO_REVIEW_110s'];bpy.context.window.scene=scene
archive=next(c for c in scene.collection.children if c.name.startswith('90_'))
col=bpy.data.collections.new('20_Seated_Vehicle_Occupants');scene.collection.children.link(col)
rig_source=next((o for o in bpy.data.objects if o.type=='ARMATURE' and o.get('v4_domestic_template')),None)
if rig_source is None:
    before=set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=str(Path(__file__).resolve().parents[2]/'assets/characters/quaternius/UAL1_Domestic.glb'))
    added=set(bpy.data.objects)-before
    rig_source=next(o for o in added if o.type=='ARMATURE');rig_source['v4_domestic_template']=True
body_source=next(o for o in rig_source.children if o.type=='MESH' and any(m.type=='ARMATURE' and m.object==rig_source for m in o.modifiers))
action=next(a for a in bpy.data.actions if a.name.startswith('Sitting_Idle_Loop'))

def mat(name,color):
    m=bpy.data.materials.new(name);m.use_nodes=True;m.diffuse_color=(*color,1)
    p=next(n for n in m.node_tree.nodes if n.type=='BSDF_PRINCIPLED');p.inputs['Base Color'].default_value=(*color,1);p.inputs['Roughness'].default_value=.82
    return m

neutral=[mat('Occupant_DriverGrey',(.25,.29,.30)),mat('Occupant_NPC_Brown',(.34,.27,.20)),mat('Occupant_NPC_Green',(.23,.29,.23)),mat('Occupant_NPC_Blue',(.22,.27,.34))]

def target(name,vehicle,point):
    o=bpy.data.objects.new(name,None);col.objects.link(o);o.parent=vehicle;o.location=point;o.empty_display_size=.025;o.hide_render=True
    return o

def seat(name,vehicle,at,scale,face_plus_y,color,role,slot='',wheel=None,floor=None,hide_after=None):
    carrier=bpy.data.objects.new(name,None);col.objects.link(carrier);carrier.parent=vehicle;carrier.location=at
    carrier.rotation_euler.z=math.pi if face_plus_y else 0;carrier.scale=(scale,)*3
    carrier['vehicle_occupant']=True;carrier['role']=role;carrier['actor_slot']=slot;carrier['seat_floor']=floor if floor is not None else at[2]
    carrier['source']='Quaternius CC0 — UAL1_Domestic, Sitting_Idle_Loop'
    rig=rig_source.copy();rig.data=rig_source.data.copy();col.objects.link(rig);rig.animation_data_clear();rig.animation_data_create();rig.parent=carrier;rig.location=(0,0,0);rig.rotation_euler=(0,0,0);rig.scale=(1,1,1);rig.name=name+'_Rig'
    track=rig.animation_data.nla_tracks.new();track.name='Seated_Idle'
    strip=track.strips.new('Seated_Idle',1,action);strip.action_slot=action.slots[0];strip.repeat=3300/max(1,action.frame_range.y-action.frame_range.x)+1;strip.frame_end=3300;strip.extrapolation='NOTHING'
    body=body_source.copy();body.data=body_source.data.copy();col.objects.link(body);body.parent=rig;body.location=(0,0,0);body.rotation_euler=(0,0,0);body.scale=(1,1,1);body.name=name+'_Body'
    for modifier in body.modifiers:
        if modifier.type=='ARMATURE':modifier.object=rig
    body.data.materials.clear();body.data.materials.append(color)
    if hide_after:
        for f,value in [(1,scale),(hide_after-1,scale),(hide_after,0),(3300,0)]:carrier.scale=(value,)*3;carrier.keyframe_insert(data_path='scale',frame=f)
        for layer in carrier.animation_data.action.layers:
            for strip_action in layer.strips:
                for bag in strip_action.channelbags:
                    for curve in bag.fcurves:
                        for k in curve.keyframe_points:k.interpolation='CONSTANT'
    if wheel:
        wx,wy,wz=wheel
        for suffix,sign in [('l',1),('r',-1)]:
            vehicle_sign=sign*(-1 if face_plus_y else 1)
            t=target(name+'_HandTarget_'+suffix,vehicle,(wx+vehicle_sign*.145,wy,wz+.035))
            constraint=rig.pose.bones['lowerarm_'+suffix].constraints.new('IK');constraint.name='SteeringContact_'+suffix;constraint.target=t;constraint.chain_count=2;constraint.use_tail=True;constraint.iterations=128
    if floor is not None:
        for suffix,sign in [('l',1),('r',-1)]:
            vehicle_sign=sign*(-1 if face_plus_y else 1)
            foot_y=at[1]+(.37 if face_plus_y else -.25)
            t=target(name+'_FootTarget_'+suffix,vehicle,(at[0]+vehicle_sign*.15,foot_y,floor+.10))
            constraint=rig.pose.bones['calf_'+suffix].constraints.new('IK');constraint.name='CabinFloorContact_'+suffix;constraint.target=t;constraint.chain_count=2;constraint.use_tail=True;constraint.iterations=128
    return carrier

bus=scene.objects['PAZ_STAGING_ROOT'];gaz=scene.objects['CAR_01_NEAR_MISS'];vaz=scene.objects['CAR_02_NO_HEADLIGHTS']
# Source seating pose has a pelvis 0.54 m above its foot origin and 0.33 m behind it.
seat('PAZ_Driver',bus,(-.63,2.36,.88),.96,True,neutral[0],'driver',wheel=(-.63,2.55,1.64),hide_after=1351)
rows=[(-.62,.98),(.62,.98),(-.62,-.17),(.62,-.17),(-.62,-1.32),(.62,-1.32),(-.62,-2.36)]
for i,(x,seat_y) in enumerate(rows):
    if i<4:
        slot='survivor_'+str(i);color=scene.objects['SURVIVOR_SLOT_'+str(i+1)+'_Body'].data.materials[0];role='selected_survivor'
    else:slot='npc_'+str(i-3);color=neutral[(i-3)%len(neutral)];role='ordinary_npc'
    seat('PAZ_Passenger_%02d'%(i+1),bus,(x,seat_y+.33*.96,.88),.96,True,color,role,slot,hide_after=1351)

seat('GAZ_Driver',gaz,(.54,-1.69,.40),1,False,neutral[0],'driver',wheel=(.565,-1.94,1.40),floor=.56)
seat('GAZ_Passenger',gaz,(-.56,-1.65,.40),1,False,neutral[2],'passenger',floor=.56)
seat('VAZ_Driver',vaz,(.40,-.697,.044),.90,False,neutral[0],'driver',wheel=(.416,-.804,.90),floor=.21)
seat('VAZ_Passenger',vaz,(-.40,-.697,.044),.90,False,neutral[1],'passenger',floor=.21)

# Add a visible steering rim in the simplified PAZ cabin. Other vehicles retain theirs.
bpy.ops.mesh.primitive_torus_add(major_radius=.18,minor_radius=.018,major_segments=24,minor_segments=8)
rim=bpy.context.object;rim.name='PAZ_Driver_SteeringRim'
for c in list(rim.users_collection):c.objects.unlink(rim)
col.objects.link(rim);rim.parent=bus;rim.location=(-.63,2.55,1.64);rim.rotation_euler=(math.radians(65),0,0);rim.data.materials.append(neutral[0])
for vehicle,position,energy in [(bus,(0,-.8,2.76),22),(gaz,(0,-1.45,1.94),8),(vaz,(0,0,1.36),3.5)]:
    d=bpy.data.lights.new('Cabin_Light','AREA');d.energy=energy;d.color=(1,.76,.49);d.size=.50
    o=bpy.data.objects.new('Cabin_Light',d);col.objects.link(o);o.parent=vehicle;o.location=position;o['light_role']='interior'
    if vehicle==bus:
        for f,value in [(1,energy),(936,energy),(942,0),(3300,0)]:d.energy=value;d.keyframe_insert(data_path='energy',frame=f)

for o in [rig_source]+list(rig_source.children_recursive):
    for c in list(o.users_collection):c.objects.unlink(o)
    archive.objects.link(o)
scene['occupant_manifest']='PAZ: driver + 4 survivor slots + 3 ordinary NPC; GAZ: driver + passenger; VAZ: driver + passenger'
scene['vehicle_occupant_count']=12;scene['paz_occupant_count']=8
scene.frame_set(260);scene.camera=scene.objects['Chase_Opening_Camera']
bpy.ops.wm.save_as_mainfile(filepath=bpy.data.filepath)
print('OCCUPANTS_READY',sum(bool(o.get('vehicle_occupant')) for o in col.objects))
