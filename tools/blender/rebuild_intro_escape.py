import sys, os
sys.path.insert(0,os.path.dirname(__file__))
from escape_tracks import *
for i,obj in enumerate(actors):
    rig=rig_of(obj)
    for track in list(rig.animation_data.nla_tracks):
        for st in track.strips:st.extrapolation='NOTHING'
        if track.strips and track.strips[0].frame_start>=1951:rig.animation_data.nla_tracks.remove(track)
    points=[(1951,grounded(*initial[i]))]+[(f,grounded(x,y)) for f,x,y in routes[i]]
    if i<4:
        a,e=arrive[i],entry[i]
        wx,wy=waits[i]
        points.extend([(a,(wx,wy,.015)),(e,(wx,wy,.015)),(e+18,(102.0,15,.015)),
            (e+32,(102.9,15,.17)),(e+44,(103.55,15,.33)),(e+56,(104.18,15,.615)),
            (e+72,(inside[i][0],inside[i][1],.615)),(3300,(inside[i][0],inside[i][1],.615))])
        end=a
    elif i==4:
        points.extend([(2297,grounded(42.65,8.10)),(2307,grounded(43.27,8.21)),
                       (2320,grounded(43.47,8.27)),(3300,grounded(43.47,8.27))])
        end=2291
    else:
        points.extend([(2505,grounded(58.65,10.41)),(2520,grounded(58.39,10.59)),
                       (2531,grounded(58.14,10.49)),(3300,grounded(58.14,10.49))])
        end=2483

    def turn(f,yaw,i=i):
        if i==4 and f>=2283:
            # Trip over the branch, throw body ahead, settle prone.
            t=land.smooth(2283,2308,f)
            settle=land.smooth(2308,2321,f)
            return (t*1.48+settle*.065,-.20*t,1.52-t*.17,.08*t+.14*settle)
        if i==5 and f>=2485:
            t=land.smooth(2485,2531,f)
            return (0,0,1.57+math.pi*t,0)
        if i==3 and f<arrive[3]:
            t=(f-1951)*math.tau/34
            return (.06+.068*math.sin(t),.075*math.sin(t+.5),yaw,0)
        return None

    bake_root(obj,points,2851 if i<4 else 3300,math.pi/2,turn)
    name,stride,phase=styles[i]
    speed=pace_path(points,1951,end,stride,name)
    if i==3:
        # Shorter weighted stance on the injured side.
        base=speed
        speed=lambda f,base=base:base(f)+2.5*math.sin((f-1951)*math.tau/32)
    clip(rig,name,1951,end,cycles=1,phase=phase,pace=speed,label='Побег по пройденному пути')
    if i<4:
        a,e=arrive[i],entry[i]
        clip(rig,'Walk_Loop',a-16,a+5,pace=pace_path(points,a-16,a+5,1.30,'Walk_Loop'),blend=10,label='Сбрасывает скорость')
        clip(rig,'Idle_Loop',a-3,e+4,cycles=.6,blend=7,label='Ждёт на своём месте')
        clip(rig,'Walk_Loop',e,e+74,pace=pace_path(points,e,e+74,1.15,'Walk_Loop'),blend=5,label='Проходит порог')
        clip(rig,'Idle_Loop',e+66,3300,cycles=2,blend=8,label='Останавливается внутри')
    elif i==4:
        stumble=clip(rig,'Interact',2284,2314,cycles=0,blend=7,label='Руки вперёд при падении')
        clip(rig,'Idle_Loop',2309,3300,cycles=.10,blend=5,label='Остаётся лежать')
    else:
        clip(rig,'Walk_Loop',2473,2532,pace=pace_path(points,2473,2532,1.05,'Walk_Loop'),blend=10,label='Тормозит и разворачивается шагами')
        clip(rig,'Interact',2527,2580,cycles=0,blend=6,label='Привлекает внимание')
        clip(rig,'Idle_Loop',2574,3300,cycles=7,blend=6,label='Удерживает внимание')
    obj['escape_revision']=11

for i in range(4):
    obj=s.objects[f'INFECTED_{i:02}'];rig=rig_of(obj)
    for track in list(rig.animation_data.nla_tracks):
        rig.animation_data.nla_tracks.remove(track)
    x0=-13-i;y0=1+i*.7
    pts=[(1351,grounded(x0,y0)),(1951,grounded(1-i,6+i*.8)),(2191,grounded(23-i,7.1+i*.85))]
    if i<2:
        pts += [(2290,grounded(39-i*.8,7.2+i*1.9)),(2350+i*16,grounded(43.0+i*.6,7.28+i*1.75)),
                (3300,grounded(43.0+i*.6,7.28+i*1.75))]
        stop=2350+i*16
    else:
        pts += [(2320,grounded(34-i,10.8+i*.35)),(2470,grounded(50-i*.5,10.9+i*.42)),
                (2570+i*12,grounded(57.1+i*.09,10.8+i*.52)),
                (3300,grounded(57.1+i*.09,10.8+i*.52))]
        stop=2570+i*12
    bake_root(obj,pts,3300,math.pi/2)
    clip(rig,'Walk_Loop',1351,1955,pace=pace_path(pts,1351,1955,1.38,'Walk_Loop'),phase=i*6,label='Сближение')
    clip(rig,'Jog_Fwd_Loop',1951,stop,pace=pace_path(pts,1951,stop,2.1,'Jog_Fwd_Loop'),phase=i*5,blend=5,label='Преследование')
    clip(rig,'Interact',stop-8,stop+49,cycles=0,blend=8,label='Дотягивается')
    clip(rig,'Idle_Loop',stop+42,3300,cycles=6,blend=8,label='Остаётся рядом')

# Entrance stays open while all four cross the threshold.
door=s.objects['Entrance_Left_Door.001']
data={fc.array_index:fc for fc in curves(door) if fc.data_path=='rotation_euler'}
if 2 in data:
    curve=data[2]
    values=[k.co.y for k in curve.keyframe_points]
    home=curve.evaluate(2851)
    opened=max(values,key=lambda v:abs(v-home))
    for f,value in [(1,home),(3020,home),(3043,opened),(3200,opened),(3230,home),(3300,home)]:
        door.rotation_euler.z=value;door.keyframe_insert(data_path='rotation_euler',index=2,frame=f)
    for j in range(len(curve.keyframe_points)-1,-1,-1):
        if curve.keyframe_points[j].co.x not in {1,3020,3043,3200,3230,3300}:
            curve.keyframe_points.remove(curve.keyframe_points[j],fast=True)
    curve.update()
for name,lens in [('05_Побег',32),('06_Падение_NPC',36),('07_Отвлечение',38)]:
    s.objects[name].data.lens=lens
# Frame the actual fall and turn, then keep the lane open for the pursuit.
for name,keys in {
    '06_Падение_NPC':[(2191,(30,-.8,6.6),(33,8.5,4.95)),(2259,(36,.0,6.4),(39,8.2,4.95)),
                       (2290,(39.0,.6,6.15),(42,8,4.8)),(2330,(40.25,1.3,5.9),(43.0,8.25,4.65)),
                       (2460,(41.3,1.0,6.05),(44,8.3,4.65))],
    '07_Отвлечение':[(2461,(53.4,-.9,6.7),(57,10.2,5.1)),(2510,(54.1,1.25,6.55),(58.35,10.4,5.12)),
                      (2550,(54.4,1.7,6.55),(57.65,10.7,5.1)),(2620,(58.7,.3,6.6),(60.3,10.25,5.1)),
                      (2850,(80.0,-.8,6.35),(84.0,11.3,5.2))],
}.items():
    cam=s.objects[name]
    cut(cam,'location',keys[0][0]);cut(cam,'rotation_euler',keys[0][0])
    for f,position,target in keys:
        cam.location=position
        cam.rotation_euler=(Vector(target)-Vector(position)).to_track_quat('-Z','Y').to_euler()
        cam.keyframe_insert(data_path='location',frame=f)
        cam.keyframe_insert(data_path='rotation_euler',frame=f)
    for fc in curves(cam):
        for key in fc.keyframe_points:
            key.interpolation='BEZIER'
            key.handle_left_type=key.handle_right_type='AUTO_CLAMPED'
s['escape_motion_revision']=11
s.frame_set(2130);s.camera=s.objects['05_Побег']
bpy.ops.wm.save_as_mainfile(filepath='D:/NoOneSleepsAlone/intro-cutscene/Intro_Cutscene_ESCAPE_v11.blend',compress=True)
print('ESCAPE_V11_SAVED')

