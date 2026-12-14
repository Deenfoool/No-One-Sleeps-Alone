"""Repair NLA evaluation and stage the escape, pursuit and staggered entry."""
import bpy, math, sys
from pathlib import Path
from mathutils import Vector
sys.path.insert(0,str(Path(__file__).parent))
import intro_landscape_math as land

s=bpy.context.scene
def curves(obj):
    action=obj.animation_data.action
    return [fc for layer in action.layers for st in layer.strips for bag in st.channelbags for fc in bag.fcurves]
def cut(obj,path,at):
    for fc in curves(obj):
        if fc.data_path!=path:continue
        for n in range(len(fc.keyframe_points)-1,-1,-1):
            if fc.keyframe_points[n].co.x>=at:
                fc.keyframe_points.remove(fc.keyframe_points[n],fast=True)
        fc.update()
def linear(obj,path,at):
    for fc in curves(obj):
        if fc.data_path==path:
            for k in fc.keyframe_points:
                if k.co.x>=at:k.interpolation='LINEAR'
def rig_of(obj):
    return next(c for c in obj.children if c.type=='ARMATURE')
def clip(rig,name,start,end,cycles=1,blend=0,phase=0,label=None,pace=None):
    action=bpy.data.actions[name]
    track=rig.animation_data.nla_tracks.new()
    track.name=label or name
    strip=track.strips.new(track.name,int(start),action)
    strip.action_slot=action.slots[0]
    strip.extrapolation='NOTHING'
    strip.frame_end=end
    strip.blend_in=blend
    begin,finish=action.frame_range
    strip.use_animated_time=True
    strip.use_animated_time_cyclic=cycles!=0
    frames=sorted(set(list(range(start,end,4))+[end]))
    for f in frames:
        p=(f-start)/(end-start)
        elapsed = pace(f) if pace else p*cycles*(finish-begin)
        strip.strip_time=begin+phase+elapsed if cycles else begin+p*(finish-begin)
        strip.keyframe_insert(data_path='strip_time',frame=f)
    for fc in strip.fcurves:
        if fc.data_path=='strip_time':
            for key in fc.keyframe_points:key.interpolation='LINEAR'
    return strip

def grounded(x,y):return (x,y,land.ground(x,y)+.015)
def path_at(points,t):
    # Cubic Hermite with bounded tangents around holds.
    i=next((i for i in range(len(points)-1) if points[i+1][0]>=t),len(points)-2)
    a,va=points[i];b,vb=points[i+1]
    d=(vb-va)/(b-a)
    w=(t-a)/(b-a)
    def tangent(j):
        if j==0 or j==len(points)-1:return Vector((0,0,0))
        left=(points[j][1]-points[j-1][1])/(points[j][0]-points[j-1][0])
        right=(points[j+1][1]-points[j][1])/(points[j+1][0]-points[j][0])
        return Vector((0,0,0)) if min(left.length,right.length)<1e-6 or left.dot(right)<=0 else (left+right)*.5
    return va.lerp(vb,w*w*(3-2*w))+(tangent(i)*(w*(1-w)**2)-tangent(i+1)*(w*w*(1-w)))*(b-a)

def bake_root(obj,points,ground_until,initial_yaw,turn=None):
    points=[(f,Vector(p)) for f,p in points]
    first,last=points[0][0],points[-1][0]
    cut(obj,'location',first);cut(obj,'rotation_euler',first)
    yaw=initial_yaw
    frames=sorted(set(range(first,last+1,3))|{f for f,_ in points})
    for f in frames:
        pos=path_at(points,f)
        delta=path_at(points,min(last,f+2))-path_at(points,max(first,f-2))
        if f<=ground_until:pos.z=land.ground(pos.x,pos.y)+.015
        if delta.xy.length>.025:
            desired=math.atan2(delta.x,-delta.y)
            yaw+=max(-.23,min(.23,math.atan2(math.sin(desired-yaw),math.cos(desired-yaw))))
        pitch=roll=0
        if turn:
            extra=turn(f,yaw)
            if extra is not None:pitch,roll,yaw,offset=extra;pos.z+=offset
        obj.location=pos;obj.rotation_euler=(pitch,roll,yaw)
        obj.keyframe_insert(data_path='location',frame=f)
        obj.keyframe_insert(data_path='rotation_euler',frame=f)
    linear(obj,'location',first);linear(obj,'rotation_euler',first)

def pace_path(points,start,end,stride,action_name):
    seq=[(f,Vector(p)) for f,p in points]
    act=bpy.data.actions[action_name]
    period=act.frame_range[1]-act.frame_range[0]
    distance=0
    old=path_at(seq,start)
    values={start:0}
    for f in range(start+1,end+1):
        p=path_at(seq,min(seq[-1][0],f))
        distance+=(p-old).xy.length;old=p
        values[f]=distance/stride*period
    return lambda f: values[f]

actors=[s.objects[f'SURVIVOR_SLOT_{n}'] for n in range(1,5)]
actors += [s.objects['NPC_01_FALLS'],s.objects['NPC_02_DISTRACTS']]
initial=[(13,8),(13.7,8.35),(14.4,8.7),(15.1,9.05),(11,8),(12,10)]
routes=[
 [(2055,24.5,8.55),(2191,37.5,8.55),(2470,62,8.8),(2851,92,12.6)],
 [(2070,24,9.6),(2191,35.6,9.8),(2470,58,9.5),(2851,90.5,13.4)],
 [(2078,23,10.65),(2191,33.7,10.3),(2470,55,10.1),(2851,88.5,12.2)],
 [(2075,21.5,7.85),(2191,30.5,7.65),(2470,51.5,8),(2851,85,11.4)],
 [(2065,21.1,8.45),(2191,31.8,8.50),(2262,39,8.2),(2281,41.5,8.0),(2290,42.15,8.02)],
 [(2072,22,10.9),(2191,33,11.15),(2420,53.0,10.3),(2468,57.1,10.03),(2490,58.4,10.1)],
]
waits=[(101.45,14.38),(100.38,15.70),(99.5,14.67),(98.75,16.0)]
arrive=[2963,2990,3020,3053]
entry=[2990,3039,3084,3129]
inside=[(105.4,14.18),(105.65,15.72),(104.92,14.6),(104.75,15.35)]
styles=[('Jog_Fwd_Loop',2.45,2),('Jog_Fwd_Loop',2.18,13),('Crouch_Fwd_Loop',1.72,24),('Walk_Loop',1.37,7),('Jog_Fwd_Loop',2.18,17),('Jog_Fwd_Loop',2.35,8)]


from mathutils import Quaternion
def pose(r,name,channels):
    # Local quaternion deltas composed above the existing locomotion.
    action=bpy.data.actions.new(name)
    slot=action.slots.new('OBJECT',r.name)
    bag=action.layers.new('Acting').strips.new(type='KEYFRAME').channelbags.new(slot)
    for bone,axis,keys in channels:
        b=r.pose.bones[bone]
        axis=b.bone.matrix_local.to_3x3().inverted()@Vector(axis)
        for j in range(4):
            fc=bag.fcurves.new(b.path_from_id('rotation_quaternion'),index=j)
            for f,a in keys:fc.keyframe_points.insert(f,Quaternion(axis,a)[j])
    track=r.animation_data.nla_tracks.new();track.name=name
    st=track.strips.new(name,int(action.frame_range.x),action)
    st.action_slot=slot;st.blend_type='COMBINE';st.extrapolation='NOTHING'

