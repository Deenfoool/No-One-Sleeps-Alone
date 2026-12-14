"""Replace only the opposing sedan's box stand-ins with an authored sedan shell.

Run after upgrade_intro_crash.py, while its transient build namespace is present.
Uses project-authored geometry/materials; no extra third-party asset or licence.
"""
import bpy
import bmesh
import math
from mathutils import Vector

g=bpy.app.driver_namespace['nosa_crash_build'];car=g['car'];col=g['damage_col'];archive=g['archive'];I=g['I']
paint=bpy.data.objects['CAR_02_NO_HEADLIGHTS_кузов'].data.materials[0]
for o in list(car.children_recursive):
    if 'колесо' in o.name:continue
    o.parent=None
    for c in list(o.users_collection):c.objects.unlink(o)
    archive.objects.link(o)

def make(name,verts,faces,material):
    return g['mesh_object'](name,verts,faces,material,col,car)

def damage(o):
    bm=bmesh.new();bm.from_mesh(o.data);bmesh.ops.subdivide_edges(bm,edges=list(bm.edges),cuts=2,use_grid_fill=True);bm.to_mesh(o.data);bm.free()
    base=o.shape_key_add(name='Basis');key=o.shape_key_add(name='Crash_CrumpledNose')
    for i,v in enumerate(base.data):key.data[i].co=g['car_crush'](v.co)
    for f,value in [(1,0),(I,0),(I+6,1),(3300,1)]:key.value=value;key.keyframe_insert(data_path='value',frame=f)
    return o

stations=[(-2.10,.73,.85),(-1.83,.84,1.02),(-1.0,.86,1.10),(.82,.86,1.10),(1.72,.84,1.01),(2.05,.75,.88)]
verts=[]
for y,w,z in stations:verts.extend([(-w,y,.43),(w,y,.43),(w,y,z),(-w,y,z)])
faces=[]
for j in range(len(stations)-1):
    for k in range(4):
        a=j*4+k;b=j*4+(k+1)%4;faces.append((a,b,b+4,a+4))
faces.extend([(3,2,1,0),(20,21,22,23)])
faces=[tuple(reversed(face)) for face in faces]
shell=make('ImpactSedan_SteelShell',verts,faces,paint)
# Four wheel arches cut into the body, rather than tyres intersecting a solid box.
for x in [-.89,.89]:
    for y in [-1.3,1.3]:
        bpy.ops.mesh.primitive_cylinder_add(vertices=24,radius=.405,depth=.60,location=(0,0,0));cutter=bpy.context.object
        cutter.parent=car;cutter.location=(x,y,.39);cutter.rotation_euler.y=math.pi/2
        modifier=shell.modifiers.new('WheelArch','BOOLEAN');modifier.operation='DIFFERENCE';modifier.object=cutter
        bpy.context.view_layer.objects.active=shell
        with bpy.context.temp_override(object=shell,active_object=shell):bpy.ops.object.modifier_apply(modifier=modifier.name)
        bpy.data.objects.remove(cutter,do_unlink=True)
damage(shell)
bevel=shell.modifiers.new('PanelEdges','BEVEL');bevel.width=.018;bevel.segments=2

roof=make('ImpactSedan_Roof',[(-.70,-.60,1.62),(.70,-.60,1.62),(.70,.65,1.62),(-.70,.65,1.62)],[(0,1,2,3)],paint)
solid=roof.modifiers.new('SteelThickness','SOLIDIFY');solid.thickness=.025

glass=g['material']('ImpactSedan_Glass',(.025,.055,.065),.16,.15,alpha=.72)
windshield=make('ImpactSedan_Windscreen',[(-.78,-.96,1.10),(.78,-.96,1.10),(.69,-.61,1.60),(-.69,-.61,1.60)],[(0,1,2,3)],glass)
make('ImpactSedan_RearGlass',[(-.69,.67,1.60),(.69,.67,1.60),(.78,1.04,1.10),(-.78,1.04,1.10)],[(0,1,2,3)],glass)
for sign in [-1,1]:
    make('ImpactSedan_SideGlass',[(sign*.79,-.91,1.11),(sign*.70,-.59,1.59),(sign*.70,.64,1.59),(sign*.79,1.0,1.11)],[(0,1,2,3)],glass)
    for y1,y2 in [(-.96,-.60),(-.05,-.05),(1.04,.65)]:
        g['polyline']('ImpactSedan_Pillar',[(sign*.79,y1,1.09),(sign*.70,y2,1.63)],.026,paint,parent=car)
    for y in [-.42,.62]:
        g['polyline']('ImpactSedan_DoorSeam',[(sign*.865,y,.5),(sign*.865,y,1.09)],.003,g['black'],parent=car)
    for y in [-.34,.66]:g['polyline']('ImpactSedan_DoorHandle',[(sign*.873,y,1.0),(sign*.873,y+.13,1.0)],.008,g['metal'],parent=car)

for y in [-2.11,2.06]:
    bumper=make('ImpactSedan_Bumper',[(-.82,y,.50),(.82,y,.50),(.82,y,.61),(-.82,y,.61)],[(0,1,2,3)],g['metal']);damage(bumper)
for x in [-.57,.57]:
    lens=make('ImpactSedan_UnlitHeadlight',[(x-.18,-2.115,.77),(x+.18,-2.115,.77),(x+.18,-2.115,.93),(x-.18,-2.115,.93)],[(0,1,2,3)],g['scratch']);damage(lens)
for x in [-.33,-.22,-.11,0,.11,.22,.33]:
    grille=make('ImpactSedan_Grille',[(x-.025,-2.12,.70),(x+.025,-2.12,.70),(x+.025,-2.12,.91),(x-.025,-2.12,.91)],[(0,1,2,3)],g['black']);damage(grille)

for wheel in [o for o in car.children if 'колесо' in o.name]:
    x,y,z=wheel.location
    x+=.115 if x>0 else -.115
    verts=[(x,y,z)]+[(x,y+math.cos(k*math.tau/16)*.215,z+math.sin(k*math.tau/16)*.215) for k in range(16)]
    faces=[(0,k+1,(k+1)%16+1) for k in range(16)]
    make('ImpactSedan_WheelRim',verts,faces,g['metal'])

for j in range(15):
    angle=j*math.tau/15;points=[]
    for k in range(1,8):
        x=-.30+math.cos(angle)*k*.065;z=1.35+math.sin(angle)*k*.053
        if abs(x)>.68 or not 1.12<z<1.58:break
        y=-.96+(z-1.10)*.70
        points.append((x,y-.002,z))
    o=g['polyline']('ImpactSedan_CrackedWindscreen',points,.0015,g['glass_edge'],parent=car)
    if o:g['reveal'](o,I+1)
car['visual_revision']='Authored six-station sedan shell, wheel arches, glazing, trim and keyed frontal crush'
print('SEDAN_DETAILED',len(car.children))
