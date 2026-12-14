"""Run once on ESCAPE_v11. All times are at 30 fps."""
import sys, os, bmesh
sys.path.insert(0,os.path.dirname(__file__))
from escape_tracks import *
from mathutils import Quaternion
assert s['escape_motion_revision']==11
s.frame_set(1400)
terrain=s.objects['Terrain_440x560m']
from mathutils.bvhtree import BVHTree
bvh=BVHTree.FromObject(terrain,bpy.context.evaluated_depsgraph_get())
def floor(x,y):
    p,*_=bvh.ray_cast((x,y,20),(0,0,-1))
    return p.z if p is not None else land.ground(x,y)
def ground(x,y):return (x,y,floor(x,y)+.006)
# Rear glazing only, after the time cut.
glass=s.objects['PAZ3205_25_material_20']
broken=glass.copy();broken.data=glass.data.copy()
glass.users_collection[0].objects.link(broken)
bm=bmesh.new();bm.from_mesh(broken.data)
faces=[p for p in bm.faces if p.calc_center_median().y<-3]
assert len(faces)==6
bmesh.ops.delete(bm,geom=faces,context='FACES')
bm.to_mesh(broken.data);bm.free()
for q,old in [(broken,True),(glass,False)]:
    for f,h in [(1350,old),(1351,not old)]:
        for path in ['hide_render','hide_viewport']:
            setattr(q,path,h);q.keyframe_insert(data_path=path,frame=f)
bus=s.objects['PAZ_STAGING_ROOT'].matrix_world.copy()
def rim(x,y,z):return bus@Vector((x,y,z))
controls=bpy.data.collections.new('Побег • опоры рук и ног')
s.collection.children.link(controls)
def reach(r,bone,name,keys):
    target=bpy.data.objects.new(r.name+'_'+name,None)
    controls.objects.link(target);target.empty_display_size=.035
    c=r.pose.bones[bone].constraints.new('IK')
    c.name=name;c.target=target;c.chain_count=2;c.use_stretch=False
    for f,p,w in keys:
        target.location=p;target.keyframe_insert(data_path='location',frame=f)
        c.influence=w;c.keyframe_insert(data_path='influence',frame=f)
    for fc in curves(target):
        for k in fc.keyframe_points:k.handle_left_type=k.handle_right_type='AUTO_CLAMPED'
def strip(r,n,a,b,pts,stride,blend=0,phase=0):
    return clip(r,n,a,b,pace=pace_path(pts,a,b,stride,n),blend=blend,phase=phase)
starts=[1351,1413,1479,1547,1682,1619]
marks=[(14,7.8),(13.1,8.9),(12.3,9.7),(12.15,6.6),(10.55,5.9),(10.95,8.1)]
depart=[1904,1914,1924,1919,1931,1938]
# Lateral separation on the slope, then converge on the path.
routes[3][0]=(2075,21.5,6.85)
routes[4][0]=(2065,19.5,8.04)
routes[5][0]=(2072,20.2,11.55)
routes[5][2]=(2420,52.4,11.48)
routes[5][3]=(2468,56.9,10.36)
arrive=[2940,2968,2995,3022]
entry=[2950,3005,3055,3105]
inside=[(106.05,16.3),(106.0,14.4),(105.4,15.48),(104.57,15.64)]
door=s.objects['Entrance_Left_Door.001']
cut(door,'rotation_euler',2900)
angles=[(2900,0),(3008,0),(3030,-1.51),(3189,-1.51),(3214,0),(3300,0)]
for f,v in angles:
    door.rotation_euler.z=v;door.keyframe_insert(data_path='rotation_euler',index=2,frame=f)
for i,obj in enumerate(actors):
    print('actor',i,flush=True)
    r=rig_of(obj)
    for t in list(r.animation_data.nla_tracks):
        if i<4 or t.strips[0].frame_start<2200:r.animation_data.nla_tracks.remove(t)
    a=starts[i];d=depart[i];side=(-1)**i
    cut(obj,'scale',1350)
    for f,v in [(1350,0),(a-1,0),(a,1)]:
        obj.scale=(v,)*3;obj.keyframe_insert(data_path='scale',frame=f)
    lane=2.16+side*.035
    pts=[(a,rim(.73,-2.62,lane)),(a+14,rim(.76,-3.18,lane)),
         (a+28,rim(.77,-3.76,lane)),(a+38,rim(.81,-4.18,lane)),
         (a+45,ground(8.43,-2.48)),(a+57,ground(8.89,-2.59)),
         (a+81,ground(9.92+.19*(5-i),-1.95)),(a+111,ground(10.27+.38*(5-i),-.32))]
    m=a+int(119+math.dist(pts[-1][1][:2],marks[i])*15)
    pts.extend([(m,ground(*marks[i])),(d,ground(*marks[i]))])
    pts.extend((f,ground(x,y)) for f,x,y in routes[i])
    if i<4:
        e=entry[i];stop=arrive[i]
        wait=ground(*waits[i])
        pts.extend([(stop,wait),(e,wait),(e+25,ground(102.28,15.52)),
            (e+32,(102.56,15.52,.012)),(e+40,(102.88,15.52,.205)),
            (e+48,(103.2,15.52,.405)),(e+56,(103.52,15.52,.605))])
        if i==0:pts.extend([(e+63,(103.57,15.53,.605)),(e+76,(103.94,15.56,.605))])
        pts.extend([(e+81,(104.29,15.53,.605)),(e+101,(*inside[i],.605)),(3300,(*inside[i],.605))])
        end=stop
    else:
        end=2291 if i==4 else 2483
        # Preserve the fall and the second NPC's turn, including hand-off keys.
        pts.extend([(2297,ground(42.65,8.1)),(2307,ground(43.27,8.21)),(2320,ground(43.47,8.27)),(3300,ground(43.47,8.27))] if i==4 else [(2505,ground(58.65,10.41)),(2520,ground(58.39,10.59)),(2531,ground(58.14,10.49)),(3300,ground(58.14,10.49))])
    def turn(f,yaw):
        if i==4 and f>=2283:
            t=land.smooth(2283,2306,f);u=land.smooth(2306,2320,f)
            return (1.43*t+.11*u,-.15*t,1.52-t*.17,.26*t-.065*u)
        if i==5 and f>=2485:return (0,0,1.57+math.pi*land.smooth(2485,2531,f),0)
        if i==3 and f>e+80:return (0,0,1.57-3.12*land.smooth(e+80,e+96,f),0)
        if i<4 and e+25<=f<=e+79:return (0,0,1.57,0)
        if f<=a+38:return (.13,.025*side,.116,0)
        if f<m+2:return (0,0,yaw,0)
        if f<d+10:return (0,0,yaw+(1.45-yaw)*land.smooth(m,d,f),0)
        return (0,0,yaw,0)
    # Evaluate the actual triangulated snow, including the descent to the house.
    seq=[(f,Vector(p)) for f,p in pts]
    cut(obj,'location',1351);cut(obj,'rotation_euler',1351)
    yaw=.116
    for f in sorted(set(range(a,3301,2))|{f for f,_ in pts}):
        p=path_at(seq,f);v=path_at(seq,min(3300,f+2))-path_at(seq,max(a,f-2))
        if v.xy.length>.012:
            z=math.atan2(v.x,-v.y)-yaw
            yaw+=max(-.22,min(.22,math.atan2(math.sin(z),math.cos(z))))
        if a+45<=f and (i>=4 or f<=e+32):p.z=floor(p.x,p.y)+.006
        x,y,yaw,dz=turn(f,yaw);p.z+=dz
        obj.location=p;obj.rotation_euler=(x,y,yaw)
        for path in ['location','rotation_euler']:obj.keyframe_insert(data_path=path,frame=f)
    for path in ['location','rotation_euler']:linear(obj,path,a)
    strip(r,'Crouch_Fwd_Loop',a,a+49,pts,1.37,phase=4*i)
    clip(r,'Crouch_Idle_Loop',a+40,a+60,blend=7,cycles=.33)
    strip(r,'Walk_Loop' if i!=4 else 'Jog_Fwd_Loop',a+50,m+4,pts,1.47 if i!=4 else 2.03,9)
    clip(r,'Idle_Loop' if i!=2 else 'Crouch_Idle_Loop',m-7,d+8,cycles=(d-m+15)/(92+i*6),blend=10,phase=i*7)
    n,stride,phase=styles[i]
    if i in (2,3):n='Jog_Fwd_Loop';stride=[2.45,2.18,2.07,1.94][i]
    strip(r,n,d,end,pts,stride,8,phase)
    for hand,off in [('l',1),('r',-1)]:
        grip=rim(.27,-3.48,lane+.35*off)
        k=3*off*side
        reach(r,'lowerarm_'+hand,'Рама '+hand,[(a,grip,0),(a+12+k,grip,.97),(a+26+k,grip,.97),(a+35+k,grip,0)])
    glance=m+int((d-m)*.55)
    spine=[(a,.12),(a+22,.29),(a+37,.12),(a+47,.35),(a+68,.03),(m,.12),(d,.08),(d+20,[.07,.1,.22,.16,.12,.08][i]),(end,0)]
    look=[(a,0),(a+50,.23*side),(a+100,0),(m,0),(glance,-.68*side),(d,0),(d+84,0),(d+102,.38*side),(d+123,0)]
    lean=[(a,0),(a+29,side*.13),(a+48,-side*.12),(a+68,0)]
    if i==3:
        lean.extend((f,.065+.083*math.sin((f-d)*math.tau/26)) for f in range(d,end,4))
    if i<4:
        strip(r,'Walk_Loop',stop-17,stop+4,pts,1.42,10)
        clip(r,'Idle_Loop',stop-4,e+5,cycles=.6,blend=7)
        strip(r,'Jog_Fwd_Loop',e,e+31,pts,1.97,5)
        strip(r,'Walk_Loop',e+25,e+103,pts,.64,6)
        strip(r,'Walk_Loop',e+57,e+104,pts,1.39,5)
        clip(r,'Idle_Loop',e+96,3300,cycles=2,blend=8)
        look.extend([(stop,0),(e,-.42*side),(e+24,0),(e+47,.04),(e+85,0),(e+105,-.5*side),(3270,0)])
        spine.extend([(e+21,.08),(e+42,.19),(e+68,.06),(e+104,0)])
        for j,leg in enumerate(['r','l']):
            keys=[]
            for step in range(j,5,2):
                f=e+32+step*8
                pos=Vector((102.49+.32*step,15.52+(.104 if j else -.104),.11+.2*min(3,step)))
                if not keys:keys.append((f-7,pos+Vector((-.25,0,.06)),0))
                else:keys.append((f-5,pos+Vector((-.27,0,.12)),1))
                keys.extend([(f-2,pos,.99),(f+5,pos,.99)])
            keys.append((f+10,pos+Vector((.22,0,.11)),0))
            reach(r,'calf_'+leg,'Ступени '+leg,keys)
        if i in (0,3):
            keys=[]
            for f in (range(2999,3030,2) if i==0 else range(3183,3223,2)):
                ang=next(c for c in curves(door) if c.data_path=='rotation_euler').evaluate(f)
                p=Vector((104,15,1.6))+Quaternion((0,0,1),ang)@Vector((-.06 if i==0 else .06,.818,0))
                w=land.smooth(2999,3007,f)*(1-land.smooth(3017,3029,f)) if i==0 else land.smooth(3183,3194,f)*(1-land.smooth(3214,3221,f))
                keys.append((f,p,w))
            reach(r,'lowerarm_l' if i==0 else 'lowerarm_r','Ручка',keys)
    elif i==4:
        for k,leg in enumerate(['l','r']):
            pos=Vector(ground(44.77+k*.2,8.84-k*.63));pos.z+=.08
            reach(r,'lowerarm_'+leg,'Опора '+leg,[(2284,pos,0),(2303+k*2,pos,.96),(2311,pos,.94),(2331,pos,.44),(3300,pos,.44)])
        look.extend([(2280,0),(2307,.3),(2320,.92),(3300,.92)])
    else:
        look.extend([(2465,0),(2485,.84),(2521,0),(2560,-.43),(2600,.17),(2650,0)])
        reach(r,'lowerarm_l','Взмах',[(2520,(58,10,5),0),(2538,(57.81,10.07,5.97),.95),(2550,(57.74,10.31,6.04),.96),(2563,(57.85,9.98,5.88),.9),(2584,(57.87,10.1,5),0)])
    pose(r,'Игра корпуса '+str(i+1),[('spine_02',(1,0,0),spine),('Head',(0,0,1),look),('spine_01',(0,1,0),lean)])
    obj['escape_revision']=12;obj['exit_start']=a
s['escape_motion_revision']=12
cam=s.objects['04_Час_спустя']
cam.data.lens=37
cut(cam,'location',1351);cut(cam,'rotation_euler',1351)
for f,p,t in [(1351,(11,-8,2.1),(8,-1.7,1.45)),(1470,(12,-8.7,2.6),(8.3,-1.55,1.55)),(1650,(13,-9.6,3.4),(8.6,-1.1,1.6)),(1740,(14,-10,4),(9.2,-.25,1.8)),(1860,(16,-7,5.4),(11,4.1,2.5)),(1950,(18,-3.6,6.3),(13,8,3.6))]:
    cam.location=p;cam.rotation_euler=(Vector(t)-Vector(p)).to_track_quat('-Z','Y').to_euler()
    for path in ['location','rotation_euler']:cam.keyframe_insert(data_path=path,frame=f)
for fc in curves(cam):
    for k in fc.keyframe_points:k.handle_left_type=k.handle_right_type='AUTO_CLAMPED'
s.frame_set(1351);s.camera=cam
bpy.ops.wm.save_as_mainfile(filepath='D:/NoOneSleepsAlone/intro-cutscene/Intro_Cutscene_ESCAPE_v12b.blend',compress=True)




