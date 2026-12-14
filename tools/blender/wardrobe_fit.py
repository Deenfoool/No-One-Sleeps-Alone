import bpy,os,math,bmesh
from mathutils import Vector,Matrix
from math import sin,cos,pi
D='D:/NoOneSleepsAlone/intro-cutscene/'
OUT=os.path.abspath('assets/characters/winter')
os.makedirs(OUT,exist_ok=True)
s=bpy.context.scene
ref=s.objects['SURVIVOR_SLOT_1_Rig']
assert s['cinema_pass']==14
with bpy.data.libraries.load(D+'wear.blend') as (src,dst):
    dst.objects=['Wear'+str(i) for i in range(7)]
wear=dst.objects
def smooth(a,b,x):
    t=max(0,min(1,(x-a)/(b-a)))
    return t*t*(3-2*t)
def weights(q,v,group):
    for name,val in group.items():
        if val>.0001:
            g=q.vertex_groups.get(name) or q.vertex_groups.new(name=name)
            g.add([v.index],val,'REPLACE')
def fit(q,i):
    q.matrix_world=Matrix.Identity(4)
    q.data.materials[0].name='Winter_'+str(i)
    for m in q.data.materials:m.use_backface_culling=False
    if i==6:
        bm=bmesh.new();bm.from_mesh(q.data)
        bmesh.ops.delete(bm,geom=[v for v in bm.verts if not (.337<v.co.x<.366 and -.121<v.co.z<-.071)],context='VERTS')
        bm.to_mesh(q.data);bm.free()
        pts=[v.co.copy() for v in q.data.vertices]
        lo=Vector([min(p[k] for p in pts) for k in range(3)]);hi=Vector([max(p[k] for p in pts) for k in range(3)])
        print('CAP',len(pts),lo,hi,flush=True)
        for v in q.data.vertices:
            v.co=Vector([(v.co[k]-lo[k])/(hi[k]-lo[k])*[.213,.245,.152][k] for k in range(3)])+Vector((-.1065,-.137,1.66))
            u=(v.co.z-1.66)/.152
            theta=math.atan2(v.co.y+.014,v.co.x)
            rad=1-.07*u-.92*smooth(.45,1,u)
            v.co=(.108*rad*math.cos(theta),-.014+.121*rad*math.sin(theta),1.658+u*.15)
            weights(q,v,{'Head':1})
        m=q.data.materials[0].copy();q.data.materials[0]=m
        shader=next(x for x in m.node_tree.nodes if x.type=='BSDF_PRINCIPLED')
        shader.inputs['Base Color'].default_value=(.031,.041,.046,1);shader.inputs['Roughness'].default_value=.87
        # Folded knit edge and crown on the kit headpiece.
        bm=bmesh.new();bm.from_mesh(q.data)
        layers=[]
        for h,rad in [(1.665,.97),(1.653,1.016),(1.655,1.047),(1.692,1.036),(1.696,1.025),(1.696,.956)]:
            layers.append([bm.verts.new((.108*rad*math.cos(j*pi/64)*(1+.013*(-1)**j),-.014+.121*rad*math.sin(j*pi/64)*(1+.013*(-1)**j),h)) for j in range(128)])
        for a,b in zip(layers,layers[1:]):
            for j in range(128):bm.faces.new([a[j-1],a[j],b[j],b[j-1]])
        bmesh.ops.create_uvsphere(bm,u_segments=32,v_segments=16,radius=1,matrix=Matrix.Translation((0,-.014,1.703))@Matrix.Diagonal((.104,.117,.101,1)))
        bm.to_mesh(q.data);bm.free()
        q.vertex_groups['Head'].add(list(range(len(q.data.vertices))),1,'REPLACE')
        for v in q.data.vertices:
            v.co.z+=.012-.007*smooth(1.69,1.81,v.co.z)
            v.co.x*=.893
            v.co.y=v.co.y*.91+.017
            v.co.z+=.009
    elif i==5:
        for v in q.data.vertices:
            x,y,z=v.co
            v.co=(-x*.57,.186-y*.598,1.219+z*.595)
            weights(q,v,{'spine_03':1})
    else:
        shoulder=[.135,.121,.133,.119,.157][i]
        wrist=[-.067,-.104,-.075,-.11,-.148][i]
        for v in q.data.vertices:
            x,y,z=v.co;side='l' if x>=0 else 'r';sign=1 if x>=0 else -1
            u=abs(x)
            arm=smooth(.108,.199,u)*smooth(-.095,.055,z+(u-.18)*.9)
            along=(u-.16)/.31
            line=shoulder+(wrist-shoulder)*along
            ang=math.atan2(shoulder-wrist,.31)
            radial=(z-line)*cos(ang)
            sleeve_x=.204+(.534*along-(z-line)*sin(ang)*1.24)
            sleeve_z=1.435+radial*[1.25,1.32,1.33,1.36,1.12][i]
            sleeve_y=.047+(y-(.031-.075*along))*[1.25,1.28,1.31,1.29,1.08][i]
            bx=u*[1.36,1.58,1.56,1.55,1.31][i]
            by=-.016+y*[1.26,1.16,1.36,1.41,1.09][i]
            by+=.038*(1-smooth(-.223,-.101,z)) if y>0 else 0
            bz=1.227+z*[1.31,1.34,1.31,1.33,1.015][i]
            v.co=(sign*(bx*(1-arm)+sleeve_x*arm),by*(1-arm)+sleeve_y*arm,bz*(1-arm)+sleeve_z*arm)
            elbow=smooth(.392,.534,abs(v.co.x))
            arm=smooth(.145,.26,abs(v.co.x))*smooth(1.19,1.35,v.co.z)
            torso=1-arm
            pelvis=1-smooth(.94,1.145,v.co.z);chest=smooth(1.11,1.34,v.co.z)
            weights(q,v,{'pelvis':torso*pelvis,'spine_02':torso*(1-pelvis)*(1-chest),'spine_03':torso*chest*(1-pelvis),'upperarm_'+side:arm*(1-elbow),'lowerarm_'+side:arm*elbow})
    if i<5:
        for v in q.data.vertices:
            u=abs(v.co.x)
            v.co.x*=1-.063*smooth(.46,.77,u)
            factor=1-.14*smooth(.17,.33,u)-.10*smooth(.60,.76,u)
            v.co.y=.04+(v.co.y-.04)*factor
            v.co.z=1.435+(v.co.z-1.435)*factor
        for mat in q.data.materials:
            bs=next((n for n in mat.node_tree.nodes if n.type=='BSDF_PRINCIPLED'),None)
            if bs:
                for key,val in [('Roughness',.76),('Metallic',.02)]:
                    for link in list(bs.inputs[key].links):mat.node_tree.links.remove(link)
                    bs.inputs[key].default_value=val
    q.data.update()
    q.data.validate()
    for poly in q.data.polygons:poly.use_smooth=True
    if q.data.has_custom_normals:
        q.data.normals_split_custom_set([(0,0,0)]*len(q.data.loops))
for i,q in enumerate(wear):fit(q,i)
print('FIT',flush=True)
def trim(q):
    bm=bmesh.new();bm.from_mesh(q.data)
    mats=q.data.materials
    for m in mats:
        if m.name.startswith('Fatigue pants'):
            bs=next(n for n in m.node_tree.nodes if n.type=='BSDF_PRINCIPLED')
            for link in list(bs.inputs['Normal'].links):m.node_tree.links.remove(link)
            bs.inputs['Roughness'].default_value=.92

    trousers=any(m.name.startswith('Suit trousers') for m in mats)
    discard=[]
    for f in bm.faces:
        name=mats[f.material_index].name
        x,y,z=f.calc_center_median()
        if name.startswith(('Techwear','Silk','Overcoat','Shirt','Blouse','T-shirt','Sweater','Jacket','Hoodie','Tank')):
            discard.append(f)
        elif trousers and name.startswith('Boot shafts') and z>.156:
            discard.append(f)
        elif name.startswith('Skin') and z<1.53 and .19<abs(x)<.714:
            discard.append(f)
    for v in bm.verts:
        x,y,z=v.co
        if abs(x)<.175 and z>1.53:
            a=.119*smooth(1.53,1.59,z)
            v.co.y=y*cos(a)+(z-1.6)*sin(a)
            v.co.z=1.6+(z-1.6)*cos(a)-y*sin(a)
        if abs(x)<.24 and .73<z<.93:
            v.co.y=.018+(y-.018)*(1-.18*smooth(.73,.84,z)*(1-smooth(.86,.93,z)))
        if abs(x)<.23 and .83<z<1.53:
            scale=smooth(.83,1.01,z)*(1-smooth(1.46,1.53,z))
            v.co.y=.018+(y-.018)*(1-.59*scale)
            v.co.x*=1-.14*scale
    bmesh.ops.delete(bm,geom=discard,context='FACES')
    bmesh.ops.delete(bm,geom=[v for v in bm.verts if not v.link_faces],context='VERTS')
    # Continuous knitted pullover with a folded neck, skinned to the torso.
    tone=[(.065,.049,.039),(.047,.063,.071),(.084,.035,.024),(.042,.051,.035)][int(q['preset'][-1])]
    wool=bpy.data.materials.new('Wool_'+q['preset']); wool.use_nodes=True
    bs=next(n for n in wool.node_tree.nodes if n.type=='BSDF_PRINCIPLED')
    bs.inputs['Base Color'].default_value=(*tone,1);bs.inputs['Roughness'].default_value=.96
    mats.append(wool)
    prev=[]
    for z,rx,ry in [(.931,.137,.102),(.95,.149,.112),(1.13,.14,.109),(1.32,.161,.128),(1.39,.166,.136),(1.43,.164,.125),(1.47,.128,.108),(1.474,.136,.119),(1.484,.139,.118),(1.496,.121,.11),(1.504,.117,.106),(1.517,.122,.111),(1.529,.111,.099),(1.535,.092,.084),(1.49,.018,.018)]:
        row=[]
        for j in range(128):
            a=j*pi/64
            r=(1+.012*(-1)**j+.018*sin(5*a+z*28))*(.68 if z>1.46 else .54)
            row.append(bm.verts.new((rx*r*cos(a),(-.014 if z>1.46 else .006)+ry*r*sin(a),z+.033*smooth(1.43,1.52,z)+(.013*sin(a)+.007*cos(a+z*44) if z>1.4 else 0))))
        if prev:
            for j in range(128):
                f=bm.faces.new((prev[j-1],prev[j],row[j],row[j-1]))
                f.material_index=len(mats)-1;f.smooth=True
        prev=row
    bm.to_mesh(q.data);bm.free();q.data.update()
    for v in q.data.vertices:
        if not v.groups:
            z=v.co.z
            p=1-smooth(.94,1.145,z);c=smooth(1.11,1.34,z)
            weights(q,v,{'pelvis':p,'spine_02':(1-p)*(1-c),'spine_03':c})

sources={}
for q in list(s.objects):
    if not q.name.startswith('Civilian_'):continue
    preset=q['preset']
    if preset not in sources:
        print(preset,[m.name for m in q.data.materials],flush=True)
        trim(q);sources[preset]=q
    elif q.data!=sources[preset].data:trim(q)
# Common rest skeleton for the swappable garment meshes and all eight bodies.
stage=bpy.data.scenes.new('ExportWinter')
bpy.context.window.scene=stage
rig=bpy.data.objects.new('WinterRig',ref.data.copy())
stage.collection.objects.link(rig)
print('BONES',len(rig.data.bones),flush=True)
def export(src,name):
    q=src.copy();stage.collection.objects.link(q);q.parent=rig;q.matrix_parent_inverse=Matrix.Identity(4);q.matrix_basis=Matrix.Identity(4)
    q.modifiers.clear();q.modifiers.new('Skin','ARMATURE').object=rig
    q.name='Wardrobe_'+name
    bpy.ops.object.select_all(action='DESELECT');rig.select_set(True);q.select_set(True);bpy.context.view_layer.objects.active=rig
    bpy.ops.export_scene.gltf(filepath=OUT+'/'+name+'.glb',use_active_scene=True,use_selection=True,export_animations=False,export_all_influences=False,export_image_format='AUTO',export_cameras=False,export_lights=False)
    bpy.data.objects.remove(q,do_unlink=True)
for name,q in sources.items():export(q,name)
for i,q in enumerate(wear):export(q,'gear_'+str(i))
bpy.context.window.scene=s
bpy.data.objects.remove(rig,do_unlink=True)
bpy.data.scenes.remove(stage)
# Match seated and fleeing roles.
order={'male_0':0,'female_1':1,'male_2':2,'female_3':3,'male_1':4,'female_0':5,'male_3':1,'female_2':3}
sets=[[0],[1,6],[2,5],[3],[4],[0,5,6]]
for q in list(s.objects):
    if not q.name.startswith('Civilian_'):continue
    role=q.parent.parent.name
    q['outfit_variant']=order[q['preset']]
    for i in sets[q['outfit_variant']]:
        garment=wear[i].copy();q.users_collection[0].objects.link(garment)
        garment.parent=q.parent;garment.name='Gear_'+str(i)+'_'+role
        garment.modifiers.new('Skin','ARMATURE').object=q.parent
s['cinema_pass']=16
s.frame_set(1372);s.camera=s.objects['04_Час_спустя']
bpy.ops.wm.save_as_mainfile(filepath=D+'Intro_Cutscene_ESCAPE_v16.blend',compress=True)





