"""Finish the supplied checkpoint and tie its apron into the existing road."""
import bpy, math, sys
from pathlib import Path
from mathutils import Matrix, Vector
sys.path.insert(0,str(Path(__file__).parent))
import intro_landscape_math as land

s=bpy.context.scene
o=s.objects['КПП_из_GLБ_пользователя']
x,y,z=land.road_point(95)
angle=math.pi-math.atan(land.road_slope(95))
base_z=land.ribbon_point(77,0)[2]-.025
o.matrix_world=Matrix.Translation(Vector((x,y,base_z)))@Matrix.Rotation(angle,4,'Z')@Matrix.Scale(.31,4)@Matrix.Translation(Vector((-19.9,0,.036)))
bpy.context.view_layer.update()
inverse=o.matrix_world.inverted()
front=o.matrix_world@Vector((19.9,57.8,0))
title=s.objects['ЗАСТАВКА_НАД_КПП']
title.location.z=base_z+8.0
title.location.x=land.road_point(82)[0]
title.location.y=82
title.data.transform(Matrix.Scale(.91,4))

def finish(name,low,high,rough,metal,grain,bump):
    m=bpy.data.materials.new(name)
    m.diffuse_color=(*high,1);m.use_nodes=True
    n=m.node_tree.nodes; l=m.node_tree.links
    p=next(v for v in n if v.type=='BSDF_PRINCIPLED')
    p.inputs['Roughness'].default_value=rough
    p.inputs['Metallic'].default_value=metal
    coord=n.new('ShaderNodeTexCoord')
    weather=n.new('ShaderNodeTexNoise');weather.inputs['Scale'].default_value=2.7
    l.new(coord.outputs['Object'],weather.inputs['Vector'])
    ramp=n.new('ShaderNodeValToRGB')
    ramp.color_ramp.elements[0].position=.16;ramp.color_ramp.elements[0].color=(*low,1)
    ramp.color_ramp.elements[1].position=.84;ramp.color_ramp.elements[1].color=(*high,1)
    l.new(weather.outputs['Fac'],ramp.inputs[0]);l.new(ramp.outputs[0],p.inputs['Base Color'])
    fine=n.new('ShaderNodeTexNoise');fine.inputs['Scale'].default_value=grain
    l.new(coord.outputs['Object'],fine.inputs['Vector'])
    relief=n.new('ShaderNodeBump');relief.inputs['Strength'].default_value=.31
    relief.inputs['Distance'].default_value=bump
    l.new(fine.outputs['Fac'],relief.inputs['Height']);l.new(relief.outputs[0],p.inputs['Normal'])
    return m

asphalt=finish('КПП | Мокрый асфальт',(.027,.031,.033),(.089,.087,.078),.75,.0,18,.022)
concrete=finish('КПП | Потёртый бетон',(.126,.127,.117),(.39,.38,.32),.86,0,13,.018)
metal=finish('КПП | Краска тёмная сталь',(.045,.054,.043),(.19,.21,.15),.62,.45,10,.012)
roof=finish('КПП | Высветленная кровля',(.14,.17,.18),(.37,.40,.39),.72,.24,16,.012)
snow=finish('КПП | Снег и грязная кромка',(.22,.27,.31),(.65,.72,.76),.89,0,14,.025)
mark=finish('КПП | Старая разметка',(.27,.20,.083),(.62,.47,.222),.8,0,15,.013)
o.data.materials.clear()
for mat in [asphalt,concrete,metal,roof,snow,mark]:o.data.materials.append(mat)
# Recover disconnected parts of the single-material import using coincident vertices.
mesh=o.data
parent=list(range(len(mesh.vertices)))
def find(i):
    while parent[i]!=i:
        parent[i]=parent[parent[i]];i=parent[i]
    return i
def union(a,b):
    parent[find(a)]=find(b)
seen={}
for v in mesh.vertices:
    key=tuple(round(q,4) for q in v.co)
    other=seen.setdefault(key,v.index)
    union(other,v.index)
for e in mesh.edges:union(*e.vertices)
bounds={}
for v in mesh.vertices:
    i=find(v.index)
    if i not in bounds:bounds[i]=[list(v.co),list(v.co)]
    lo,hi=bounds[i]
    for axis in range(3):
        lo[axis]=min(lo[axis],v.co[axis]);hi[axis]=max(hi[axis],v.co[axis])
for p in mesh.polygons:
    lo,hi=bounds[find(p.vertices[0])]
    dx,dy,dz=[b-a for a,b in zip(lo,hi)]
    h=p.center.z
    if h<.40:p.material_index=0 if abs(p.center.x-19.9)<37 else 1
    elif dz<.35 and h<1.6:p.material_index=5
    elif min(dx,dy)<1.9 and (dz>1 or max(dx,dy)>3):p.material_index=2
    elif p.normal.z>.56 and h>8:p.material_index=3
    elif h>4.4 and dz<4.2:p.material_index=2
    else:p.material_index=1
mesh.update()
terrain=s.objects['Terrain_440x560m']
road=s.objects['Road_Winding_555m']
shoulders=[obj for obj in s.objects if obj.type=='MESH' and obj.name.startswith('Road_Снежная_обочина')]
# Flatten the footprint and gently blend its perimeter into the winter terrain.
for v in terrain.data.vertices:
    w=terrain.matrix_world@v.co
    p=inverse@w
    blend=1-land.smooth(0,6,max(abs(p.x-19.9)*.31-16.5,abs(p.y)*.31-17.7))
    if blend:
        w.z=w.z*(1-blend)+(base_z-.07)*blend
        v.co=terrain.matrix_world.inverted()@w
terrain.data.update()

# Transition from 7.2 m road to the wider apron, with continuous shoulder grades.
for obj in [road]+shoulders:
    inv=obj.matrix_world.inverted()
    for v in obj.data.vertices:
        w=obj.matrix_world@v.co
        blend=land.smooth(58,front.y,w.y)*(1-land.smooth(102,124,w.y))
        if not blend:continue
        center=land.road_x(w.y)
        target_center=(o.matrix_world@Vector((19.9,(inverse@w).y,0))).x
        w.x=(1-blend)*w.x+blend*(target_center+(w.x-center)*1.62)
        if obj==road:
            w.z=(1-blend)*w.z+blend*(base_z-.018)
        else:
            local_lane=abs(w.x-target_center)
            edge_rise=land.smooth(5.9,10.5,local_lane)*.20
            w.z=(1-blend)*w.z+blend*(base_z-.045+edge_rise)
        v.co=inv@w
    obj.data.update()

for obj in s.objects:
    if obj.name.startswith('Road_Разметка'):
        center=sum((obj.matrix_world@v.co for v in obj.data.vertices),Vector())/len(obj.data.vertices)
        if 62<center.y<118:
            obj.hide_render=True;obj.hide_set(True)
forest=next(c for c in s.collection.children if c.name.startswith('12_Густой'))
for obj in forest.objects:
    p=inverse@obj.location
    if abs(p.x-19.9)<63 and abs(p.y)<64:
        obj.hide_render=True;obj.hide_set(True)
        obj['checkpoint_clearance']=True
# Keep the approach clear but add a compact strip of old stop paint.
for k,lane in enumerate([-3.0,3.0]):
    xx,yy,zz=land.road_point(front.y-1.6,lane)
    bpy.ops.mesh.primitive_cube_add(size=1,location=(xx,yy,base_z+.014))
    line=bpy.context.object;line.name=f'КПП_Стоп_линия_{k+1}'
    line.scale=(4.8,.24,.012);line.rotation_euler.z=-math.atan(land.road_slope(front.y))
    line.data.materials.append(mark)
s['intro_checkpoint_revision']=8
s.frame_set(1300);s.camera=s.objects['01_ПАЗ_в_пурге']
bpy.ops.wm.save_as_mainfile(filepath='D:/NoOneSleepsAlone/intro-cutscene/Intro_Cutscene_CHECKPOINT_v08.blend',compress=True)
print('V08',tuple(o.dimensions),'approach',tuple(front))
