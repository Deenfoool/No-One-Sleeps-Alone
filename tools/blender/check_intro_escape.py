"""Regression checks for the escape shot after opening the saved blend."""
import bpy
import math
from mathutils import Vector

s=bpy.context.scene
assert s["escape_motion_revision"] in (11,12)
roots=[s.objects[f"SURVIVOR_SLOT_{n}"] for n in range(1,5)] + [s.objects["NPC_01_FALLS"],s.objects["NPC_02_DISTRACTS"]]
poses={o.name:[] for o in roots}
for f in [2020,2024,2028,2032,2036,2040]:
    s.frame_set(f)
    for o in roots:
        rig=next(c for c in o.children if c.type=="ARMATURE")
        poses[o.name].append(rig.pose.bones["ball_l"].head.copy())
        assert all(st.extrapolation=="NOTHING" for track in rig.animation_data.nla_tracks for st in track.strips)
for name,values in poses.items():
    assert max((p-values[0]).length for p in values)>.07,name
fallen=roots[4]
s.frame_set(2280);before=fallen.location.copy()
s.frame_set(2322)
assert fallen.location.x>before.x+1.5 and fallen.rotation_euler.x>1.45
s.frame_set(2340);prone=fallen.location.copy()
s.frame_set(2450);assert (fallen.location-prone).length<.01
npc=roots[5]
s.frame_set(2480);ahead=Vector((math.sin(npc.rotation_euler.z),-math.cos(npc.rotation_euler.z)))
s.frame_set(2540);back=Vector((math.sin(npc.rotation_euler.z),-math.cos(npc.rotation_euler.z)))
assert ahead.dot(back)<-.9
door=s.objects['Entrance_Left_Door.001']
s.frame_set(2980);closed=door.rotation_euler.z
s.frame_set(3125);assert abs(door.rotation_euler.z-closed)>.6
s.frame_set(3240);assert abs(door.rotation_euler.z-closed)<.01
entry_times=[]
for i,obj in enumerate(roots[:4]):
    times=[]
    for f in range(2990,3210,3):
        s.frame_set(f)
        if obj.location.x>=104.18:times.append(f);break
    assert times,obj.name
    entry_times+=times
assert all(b-a>=30 for a,b in zip(entry_times,entry_times[1:])),entry_times
assert s.frame_end==3300
print("PASS: six evaluated gaits, advancing fall and hold, reversal, door and staggered entry",entry_times)

if s["escape_motion_revision"]==12:
    bus=s.objects['PAZ_STAGING_ROOT']
    assert len(set(q['exit_start'] for q in roots))==6
    for i,q in enumerate(roots):
        a=q['exit_start']
        if a>1351:
            s.frame_set((1351+a)//2);assert q.scale.length<.01
        s.frame_set(a-1);assert q.scale.length<.01
        s.frame_set(a);assert (bus.matrix_world.inverted()@q.location).y>-3
        s.frame_set(a+21)
        rig=next(c for c in q.children if c.type=='ARMATURE')
        for side in ['l','r']:
            hand=rig.matrix_world@rig.pose.bones['hand_'+side].head
            target=rig.pose.bones['lowerarm_'+side].constraints['Рама '+side].target
            assert (hand-target.location).length<.04,(i,side)
            print('Grip',i,side,round((hand-target.location).length,3))
        s.frame_set(a+45);assert (bus.matrix_world.inverted()@q.location).y<-4
        if i<4:
            e=[2950,3005,3055,3105][i]
            for j in range(1,4):
                s.frame_set(e+32+j*8)
                foot=rig.matrix_world@rig.pose.bones['foot_'+('l' if j%2 else 'r')].head
                print('Step',i,j,tuple(round(x,3) for x in foot))
                assert abs(foot.z-.11-.2*j)<.12
            s.frame_set(entry_times[i]);assert 15.18<q.location.y<15.82
    print('PASS v12: six rear exits and twelve stair contacts')


