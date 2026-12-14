"""Blender 4.4. Six independent, distance-driven escape performances on the v13 cast."""
import sys,os,math
from math import sin,cos,pi,atan2,acos,hypot
sys.path.insert(0,os.path.dirname(__file__))
from escape_tracks import *
from mathutils import Quaternion as Q
D='D:/NoOneSleepsAlone/intro-cutscene/'
assert s['cinema_pass']==13
X=lambda a:Q((1,0,0),a)
Y=lambda a:Q((0,1,0),a)
Z=lambda a:Q((0,0,1),a)
def mix(keys,t):
    for (a,x),(b,y) in zip(keys,keys[1:]):
        if t<=b:return x+(y-x)*land.smooth(a,b,t)
    return keys[-1][1]
# Travel per two steps, stance fraction, heel recovery, torso lean, shoulder sweep,
# elbow flexion, lateral weight transfer, exit side and initial shoulder twist.
profiles=[
 ('Рывок',2.26,.322,.34,.25,.72,1.43,.017,1,.10),
 ('Защищает бок',1.96,.367,.24,.14,.53,1.62,.026,-1,-.28),
 ('Низкий бег',2.09,.34,.30,.34,.62,1.36,.021,-1,.33),
 ('Щадит левую ногу',1.75,.41,.177,.19,.44,1.24,.056,1,-.37),
 ('Срывается с шага',2.13,.345,.33,.23,.69,1.22,.033,1,.22),
 ('Прикрывает группу',2.04,.38,.26,.17,.59,1.50,.028,-1,-.16)]
def layer(r,title,frames,fn,fadein=0,fadeout=0):
    act=bpy.data.actions.new(title)
    slot=act.slots.new('OBJECT',r.name)
    bag=act.layers.new('Performance').strips.new(type='KEYFRAME').channelbags.new(slot)
    cache={};last={}
    for f in frames:
        loc,rot=fn(f)
        for k,q in rot.items():
            b=r.data.bones[k]
            rest=b.matrix_local.to_quaternion()
            parent=rot.get(b.parent.name,Q()) if b.parent else Q()
            local=rest.inverted()@parent.inverted()@q@rest
            if k in last:local.make_compatible(last[k])
            last[k]=local
            path=r.pose.bones[k].path_from_id('rotation_quaternion')
            cache.setdefault(path,[]).append((f,local))
        cache.setdefault('pose.bones["pelvis"].location',[]).append((f,r.data.bones['pelvis'].matrix_local.inverted()@loc))
    for path,samples in cache.items():
        for j in range(len(samples[0][1])):
            fc=bag.fcurves.new(path,index=j)
            fc.keyframe_points.add(len(samples))
            fc.keyframe_points.foreach_set('co',[x for f,v in samples for x in (f,v[j])])
            for k in fc.keyframe_points:k.interpolation='LINEAR'
            fc.update()
    track=r.animation_data.nla_tracks.new();track.name=title
    st=track.strips.new(title,frames[0],act);st.action_slot=slot
    st.extrapolation='NOTHING';st.blend_in=fadein;st.blend_out=fadeout
    return st
def upper(lean,roll,twist,look):
    out={'root':Q(),'pelvis':Q()}
    for k,t in [('spine_01',.48),('spine_02',.83),('spine_03',1)]:
        out[k]=Z(twist*t)@Y(roll*t)@X(lean*t)
    out['neck_01']=Z(twist*.6+look*.35)@X(lean*.53)
    out['Head']=Z(look)@X(.06+lean*.12)
    return out
def arm(out,side,back,bend,spread,inward=0):
    k='_l' if side>0 else '_r'
    chest=out['spine_03']
    out['clavicle'+k]=chest
    base=Z(-inward*side)@Y(.36*side*spread)@X(back)
    # T-pose arms point along +/-X. Keep the elbow below the shoulder.
    down=Y(side*(pi*.5-spread))
    out['upperarm'+k]=base@down
    out['lowerarm'+k]=base@X(-bend)@down
    out['hand'+k]=out['lowerarm'+k]
def leg(out,side,hip,fy,fz,tip,splay=0):
    k='_l' if side>0 else '_r'
    dy=fy-hip.y+.0515;dz=fz-hip.z-.0155
    a,b=.4003,.4295
    length=min(a+b-.0005,max(.14,hypot(dy,dz)))
    axis=atan2(dy,-dz)
    thigh=axis-acos((a*a+length*length-b*b)/(2*a*length))
    shin=axis+acos((b*b+length*length-a*a)/(2*b*length))
    out['thigh'+k]=Y(-side*splay)@X(thigh-.007)
    out['calf'+k]=X(shin-.080)
    out['foot'+k]=X(tip)
    out['ball'+k]=X(tip*.45)
def running(i,phase,f,infected=False):
    name,stride,contact,lift,lean,swing,bend,shift,lead,tw=profiles[i]
    if infected:lean+=.095
    angle=phase*math.tau
    wave=cos(angle-.97)
    limp=(.5+.5*wave) if i==3 else 0
    hip=Vector((shift*wave,.049,.815-.042*cos(2*angle-1.91)-.043*limp))
    look=.065*sin(f*.14+i)
    if i==3:look-=.94*(land.smooth(2277,2306,f)-land.smooth(2328,2367,f))
    if i==5:look+=.91*(land.smooth(2391,2445,f)-land.smooth(2464,2483,f))
    twist=-.15*cos(angle-.45)+.25*look
    out=upper(lean+.027*sin(2*angle)+.05*limp,.032*wave+.105*limp,twist,look)
    for side in [1,-1]:
        t=(phase+(0 if side==1 else .5))%1
        length=contact*stride
        if t<contact:
            fy=(t-contact*.5)*stride
            tip=.23*land.smooth(.62,1,t/contact)
            fz=.098+.145*tip
        else:
            u=(t-contact)/(1-contact)
            fy=mix([(0,length*.5),(.23,.48),(.55,.02),(.81,-length*.54),(1,-length*.5)],u)
            tip=mix([(0,.23),(.25,.96),(.66,.09),(.88,-.14),(1,0)],u)
            height=lift*(.55 if i==3 and side==1 else 1)
            fz=.098+mix([(0,.033),(.28,height),(.61,height*.61),(.89,.049),(1,0)],u)
        leg(out,side,hip,fy,fz,tip,.014+.016*max(0,sin(t*math.tau)))
        drive=cos(t*math.tau+.32)
        back=.33+swing*drive
        flex=bend-.16*drive
        spread=.09+.055*drive
        inward=.12+.1*(1-drive)
        if i==1 and side==1:back=.05+.075*drive;flex=1.38;inward=.82
        if i==2:back+=.11;spread+=.09
        if i==3 and side==-1:spread+=.19;flex-=.27
        if i==4:spread+=.12*max(0,sin(f*.19))
        if i==5 and side==1:spread+=abs(look)*.36;flex-=abs(look)*.42
        if i==2 and side==-1:
            guard=land.smooth(1950,1970,f)-land.smooth(2050,2072,f)+land.smooth(2115,2140,f)-land.smooth(2208,2229,f)
            back+=( -.53-back)*guard;flex+=(2.04-flex)*guard;inward+=.1*guard
        if infected:back-=.76;flex*=.48;spread+=.14
        arm(out,side,back,flex,spread,inward)
    return hip,out
def leave(i,t):
    lead,tw=profiles[i][-2:]
    delay=[0,3,-2,4,1,-1][i]
    lateral=mix([(0,-.04),(14,.04),(24,.082),(37,-.057),(45,-.03),(57,0)],t)*lead
    hip=Vector((lateral,mix([(0,.16),(16,.12),(30,.085),(44,.07),(55,.11)],t),
        mix([(0,.61),(12,.53),(23,.55+tw*.09),(34,.68),(42,.77),(48+delay*.35,.534),(59,.84)],t)))
    twist=tw*mix([(0,.36),(16,1),(29,-.48),(44,.12),(59,0)],t)
    lean=mix([(0,.52),(11,.86),(24,.79),(37,.43),(43,.27),(49,.68),(59,.17)],t)
    # The window is narrow. Each person commits their weight differently.
    squeeze=land.smooth(3,14,t)*(1-land.smooth(24,36,t))
    landweight=land.smooth(31,45,t)*(1-land.smooth(48,58,t))
    if i==0:
        hip.y-=.055*squeeze;lean+=.095*squeeze
    elif i==1:
        hip.z-=.055*squeeze;twist-=.28*squeeze;lean+=.07*landweight
    elif i==2:
        lean+=.24*squeeze;hip.z-=.036*squeeze
    elif i==3:
        hip.x-=.07*landweight;hip.z-=.074*landweight;lean+=.22*landweight
    elif i==4:
        lean+=.26*landweight;hip.y-=.09*landweight
    else:
        twist+=.42*landweight;hip.z+=.033*landweight
    out=upper(lean,-lateral*1.3,twist,twist+.24*lead*sin(t*.14)+(.88*landweight if i==5 else 0))

    for side in (1,-1):
        leading=side==lead
        if leading:
            fy=mix([(0,.07),(9,.19),(19+delay,-.30),(32,-.02),(42,-.22),(46,-.19),(58,.17)],t)
            fz=mix([(0,.10),(10,.105),(16+delay,.25),(22+delay,.10),(31,.10),(37,.23),(45,.10),(59,.105)],t)
        else:
            fy=mix([(0,-.21),(15,.23),(24,.38),(34,.18),(44,.24),(53,-.25),(59,-.09)],t)
            fz=mix([(0,.1),(21,.11),(31,.265),(40,.3),(48,.16),(54,.10)],t)
        leg(out,side,hip,fy,fz,.33*max(0,(fz-.10)/.20),.105 if t<35 else .035)
        sweep=mix([(0,-.27),(16,-.63),(27,.21),(37,.6),(46,-.41 if leading else .38),(59,.1)],t)
        spread=.135+(.3 if leading else .19)*landweight
        flex=.5+.18*sin(t*.17+side)
        if i==0:sweep+=side*.53*landweight
        if i==1 and side==1:flex+=1.17*landweight;spread-=.16*landweight
        if i==2 and side<0:sweep-=.81*landweight;flex+=.72*landweight
        if i==3 and side==1:spread+=.51*landweight
        if i==4:sweep-=.73*landweight;spread+=.21*landweight
        if i==5 and side>0:sweep+=.73*landweight
        arm(out,side,sweep,flex,spread,.37*landweight if i==1 and side==1 else 0)

    return hip,out
for i,q in enumerate(actors+[s.objects['INFECTED_%02d'%j] for j in range(4)]):
    r=rig_of(q)
    j=i if i<6 else [2,3,4,1][i-6]
    name,stride,*_=profiles[j]
    xyz=sorted([fc for fc in curves(q) if fc.data_path=='location'],key=lambda c:c.array_index)
    def position(f):return Vector([fc.evaluate(f) for fc in xyz])
    if i<6:
        a=q['exit_start']
        layer(r,'Выход '+str(i+1)+' • '+name,list(range(a,a+60)),lambda f:leave(i,f-a),0,10)
        # Push off from the bus, take short urgent steps, then decelerate at the lane.
        m=next(int(t.strips[0].frame_start)+7 for t in r.animation_data.nla_tracks if t.strips[0].action.name in ['Idle_Loop','Crouch_Idle_Loop'] and a+120<t.strips[0].frame_start<1951)
        dist=0;prev=position(a+51);phase_exit={}
        for f in range(a+51,m+1):
            p=position(f);dist+=(p-prev).xy.length;prev=p;phase_exit[f]=dist/stride+.5*(i%2)
        layer(r,'Отрыв от ПАЗа '+str(i+1),list(range(a+51,m+1)),lambda f:running(i,phase_exit[f],f),8,16)
        for side,suffix in [(1,'l'),(-1,'r')]:
            c=r.pose.bones['lowerarm_'+suffix].constraints['Рама '+suffix]
            for fc in curves(c.target):
                if fc.data_path=='location' and fc.array_index==2:
                    for point in fc.keyframe_points:point.co.y+=.21
                    fc.update()
            path=c.path_from_id('influence')
            cut(r,path,a)
            early=side==profiles[i][-2]
            for t,w in [(0,0),(8+i%3 if early else 14+i%4,1),(21+i%2 if early else 23+i%2,1),(27+i%2 if early else 30+i%3,0)]:
                c.influence=w;c.keyframe_insert(data_path='influence',frame=a+t)
        q['performance']=name
    start=[1904,1914,1924,1919,1931,1938,1951,1951,1951,1951][i]
    end=[2936,2964,2991,3018,2292,2482,2350,2366,2594,2606][i]
    phase=.151*i
    sampled={}
    prev=position(start)
    for f in range(start,end+1):
        p=position(f)
        phase+=(p-prev).xy.length/stride
        prev=p
        sampled[f]=phase
    layer(r,'Погоня '+str(i+1)+' • '+name,list(range(start,end+1,2))+([] if (end-start)%2==0 else [end]),lambda f:running(j,sampled[f],f,i>=6),10,12)
    if i<4:
        e=[2950,3005,3055,3105][i]
        layer(r,'К крыльцу '+str(i+1),list(range(e,e+31)),lambda f:running(i,(position(f)-position(e)).xy.length/stride,f),5,7)
    print(i,name,flush=True)
# Preserve lengths at shoulders and soften the former hard bend into the neck.
seen=set()
for q in s.objects:
    if not q.name.startswith('Civilian_') or q.data in seen:continue
    seen.add(q.data)
    assert q.data.shape_keys is None
    ids={g.index:g.name for g in q.vertex_groups}
    for v in q.data.vertices:
        x,y,z=v.co
        if z<1.17:continue
        neck=sum(w.weight for w in v.groups if ids[w.group] in ['Head','neck_01'])
        shoulder=land.smooth(1.19,1.43,z)*(1-land.smooth(.22,.37,abs(x)))
        v.co.z+=.039*neck-.055*shoulder*(1-neck)
    # Fit the long coat as a hip-length winter jacket. A shared hem cannot
    # follow two independent knees without tearing across its centre seam.
    mat=q.data.materials
    coat={idx for p in q.data.polygons if mat[p.material_index].name.startswith('Overcoat') for idx in p.vertices}
    for idx in coat:
        v=q.data.vertices[idx]
        if v.co.z>=1.01:continue
        v.co.z=1.01-(1.01-v.co.z)*.35
        v.co.y*=1.08
        for gi in [w.group for w in v.groups]:
            q.vertex_groups[gi].remove([idx])
        q.vertex_groups['pelvis'].add([idx],1,'REPLACE')
    # Preserve the authored finger spacing rather than applying the longer
    # Quaternius phalanges to the shorter Ara fingers.
    for side in ['l','r']:
        fingers=[g for g in q.vertex_groups if g.name.endswith('_'+side) and g.name.startswith(('thumb','index','middle','ring','pinky'))]
        ids_f={g.index for g in fingers}
        for v in q.data.vertices:
            w=sum(g.weight for g in v.groups if g.group in ids_f)
            if w>0:q.vertex_groups['hand_'+side].add([v.index],w,'ADD')
        for g in fingers:
            indices=[v.index for v in q.data.vertices if any(w.group==g.index for w in v.groups)]
            if indices:g.remove(indices)
    if coat:
        # Keep a close fit at the jacket hem, including the old rear vent.
        for idx in coat:
            v=q.data.vertices[idx]
            if v.co.z<1.01:
                v.co.y=max(-.148,min(.178,v.co.y))
                v.co.x=max(-.212,min(.212,v.co.x))
        for slot in q.material_slots:
            if not slot.material.name.startswith('Suit trousers'):continue
            mat=slot.material
            bs=next(n for n in mat.node_tree.nodes if n.type=='BSDF_PRINCIPLED')
            col=bs.inputs['Base Color']
            for link in list(col.links):mat.node_tree.links.remove(link)
            rgb={'female_1':(.075,.105,.135),'female_3':(.091,.077,.061),'male_1':(.058,.071,.056)}.get(q['preset'],(.062,.074,.09))
            col.default_value=(*[x*(.79 if 'creases' in mat.name else 1) for x in rgb],1)
            bs.inputs['Roughness'].default_value=.86
            mat.diffuse_color=col.default_value
    # Fold fingertips gently toward the palm in the bind pose.
    for v in q.data.vertices:
        x,y,z=v.co
        if abs(x)>.80 and z>1.31:
            tip=land.smooth(.80,.92,abs(x))
            v.co.x*=1-.044*tip
            v.co.y-=.036*tip
    q.data.update()

import bmesh
glass=s.objects['CrashGlass_GroundContact']
bm=bmesh.new();bm.from_mesh(glass.data)
rear=[face for face in bm.faces if face.calc_center_median().y<-3.21]
assert rear
bmesh.ops.delete(bm,geom=rear,context='FACES')
bm.to_mesh(glass.data);bm.free()
glass.data.update()

# More leg clearance for the person who falls. Let the body settle from the
# outstretched catch onto a turned cheek rather than standing in a rotated idle.
def prone(f):
    drop=land.smooth(2305,2326,f)
    out=upper(-.06*drop,-.08,.04,.94*drop)
    for side in [1,-1]:
        arm(out,side,-1.62-.92*drop if side==1 else -1.32-.28*drop,.46+.38*drop,.27)
        leg(out,side,Vector((0,.05,.91)),.10 if side==1 else -.07,.14 if side==1 else .11,.72,.125)
    return Vector((0,.05,.91)),out
layer(rig_of(actors[4]),'Удар и затихание',list(range(2297,2332))+[3300],prone,10)
for q in actors:
    q['motion_version']=14
# Scattered soft fill from the snowbank in the rear-window shot.
data=bpy.data.lights.new('Отражение снега','AREA')
data.color=(.64,.77,1);data.shape='DISK';data.size=5
fill=bpy.data.objects.new('Отражение снега',data);s.collection.objects.link(fill)
fill.location=(10,-5,4.2);fill.rotation_euler=(Vector((8,-1,1.6))-fill.location).to_track_quat('-Z','Y').to_euler()
for f,value in [(1350,0),(1351,102),(1750,102),(1900,0)]:
    data.energy=value;data.keyframe_insert(data_path='energy',frame=f)

# The last camera aligns to the reference gameplay perspective.
cam=s.objects['10_Передача_управления']
cam.location=(108.6,-6.0,2.45)
cam.rotation_euler=(Vector((113,16.5,1.85))-cam.location).to_track_quat('-Z','Y').to_euler()
for path in ['location','rotation_euler']:cam.keyframe_insert(data_path=path,frame=3300)
cam.data.lens=37.8
s['cinema_pass']=14
s.frame_set(1372);s.camera=s.objects['04_Час_спустя']
bpy.ops.wm.save_as_mainfile(filepath=D+'Intro_Cutscene_ESCAPE_v14.blend',compress=True)





