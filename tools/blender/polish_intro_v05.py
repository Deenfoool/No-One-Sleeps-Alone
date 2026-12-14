"""Owner visual revision: supplied roadside pines, PAZ paint, VAZ hood, viewport title."""
import bpy,bmesh,math,random,json,hashlib,sys
from pathlib import Path
from mathutils import Vector,Matrix
sys.path.insert(0,str(Path(__file__).parent))
import intro_landscape_math as land
s=bpy.data.scenes['NOSA_INTRO_REVIEW_110s'];bpy.context.window.scene=s
archive=next(c for c in s.collection.children if c.name.startswith('90_'))
s.frame_set(260)
for o in s.objects:
    if 'nosa_previous_view_hide' in o:o.hide_set(bool(o['nosa_previous_view_hide']))
for screen in bpy.data.screens:
    for a in screen.areas:
        if a.type=='VIEW_3D' and screen.name=='Layout':
            a.spaces.active.shading.type='RENDERED'
            a.spaces.active.region_3d.view_perspective='CAMERA'
s['viewport_preview_mode']='FULL_RENDERED'
s.sync_mode='AUDIO_SYNC'
source_file=Path.home()/'Downloads/snow_pine_tree_and_bush_pack_lowpoly.glb'
source_names=bpy.app.driver_namespace.get('new_snow_sources')
if not source_names:
    before=set(bpy.data.objects);bpy.ops.import_scene.gltf(filepath=str(source_file));source_names=[o.name for o in set(bpy.data.objects)-before]
sources=[bpy.data.objects[n] for n in source_names]
# Bake correct world orientation and a ground-level trunk pivot, preserving UVs.
prototypes=[]
for stem in ['SnowTree1','SnowTree2']:
    root=next(o for o in sources if o.name==stem)
    parts=[o for o in root.children_recursive if o.type=='MESH']
    trunk=next(o for o in parts if 'Trunk' in o.name)
    trunk_points=[trunk.matrix_world@v.co for v in trunk.data.vertices]
    low=min(p.z for p in trunk_points)
    foot=[p for p in trunk_points if p.z<low+.08]
    pivot=Vector((sum(p.x for p in foot)/len(foot),sum(p.y for p in foot)/len(foot),low))
    bm=bmesh.new();materials=[]
    for part in parts:
        mesh=part.data.copy();mesh.transform(Matrix.Translation(-pivot)@part.matrix_world)
        mapping=[]
        for mat in mesh.materials:
            if mat not in materials:materials.append(mat)
            mapping.append(materials.index(mat))
        for face in mesh.polygons:face.material_index=mapping[face.material_index]
        bm.from_mesh(mesh);bpy.data.meshes.remove(mesh)
    data=bpy.data.meshes.new('EFX_'+stem+'_Upright_UV');bm.to_mesh(data);bm.free()
    for mat in materials:data.materials.append(mat)
    data['source']=str(source_file);data['license']='CC-BY-4.0';data['author']='EFX'
    prototypes.append(data)
for o in sources:
    for c in list(o.users_collection):c.objects.unlink(o)
    archive.objects.link(o)
forest=next(c for c in bpy.data.collections if len(c.objects)>=7500)
changed=0
for o in sorted(forest.objects,key=lambda o:o.name):
    if land.road_distance(o.location.x,o.location.y)<40 and -245<o.location.y<115:
        rng=random.Random(o.name);old_height=o.dimensions.z
        o['previous_tree_mesh']=o.data.name
        o.data=prototypes[changed%2]
        height=max(7.5,min(13.5,old_height))
        h=max(v.co.z for v in o.data.vertices)
        scale=height/h
        o.scale=(scale,)*3;o.rotation_euler=(0,0,rng.uniform(-math.pi,math.pi))
        o.location.z=land.ground(o.location.x,o.location.y)-.025
        o['supplied_snow_pine']=True;o.hide_set(False);changed+=1
s['supplied_snow_pines']=changed
for data in prototypes:
    for mat in data.materials:
        if mat.use_nodes:
            p=next(n for n in mat.node_tree.nodes if n.type=='BSDF_PRINCIPLED')
            p.inputs['Roughness'].default_value=.85;p.inputs['Metallic'].default_value=0
            # Source foliage uses alpha-cut cards; keep their alpha texture.
            if p.inputs['Alpha'].is_linked:
                mat.use_backface_culling=False
# Continuous paint boundaries in bus coordinates, not per-face stair steps.
model=s.objects['PAZ3205_MODEL']
for name in ['PAZ_Заводская_слоновая_кость','PAZ_Заводская_красная_полоса']:
    mat=bpy.data.materials[name];mat.use_nodes=True;n=mat.node_tree.nodes;n.clear();links=mat.node_tree.links
    out=n.new('ShaderNodeOutputMaterial');p=n.new('ShaderNodeBsdfPrincipled');links.new(p.outputs['BSDF'],out.inputs['Surface'])
    p.inputs['Metallic'].default_value=0;p.inputs['Roughness'].default_value=.34
    tc=n.new('ShaderNodeTexCoord');tc.object=model
    xyz=n.new('ShaderNodeSeparateXYZ');links.new(tc.outputs['Object'],xyz.inputs[0])
    bands=[]
    for lo,hi in [(.42,.82),(1.24,1.51)]:
        a=n.new('ShaderNodeMath');a.operation='GREATER_THAN';a.inputs[1].default_value=lo;links.new(xyz.outputs['Z'],a.inputs[0])
        b=n.new('ShaderNodeMath');b.operation='LESS_THAN';b.inputs[1].default_value=hi;links.new(xyz.outputs['Z'],b.inputs[0])
        c=n.new('ShaderNodeMath');c.operation='MULTIPLY';links.new(a.outputs[0],c.inputs[0]);links.new(b.outputs[0],c.inputs[1]);bands.append(c)
    add=n.new('ShaderNodeMath');add.operation='MAXIMUM';links.new(bands[0].outputs[0],add.inputs[0]);links.new(bands[1].outputs[0],add.inputs[1])
    mix=n.new('ShaderNodeMixRGB');mix.blend_type='MIX';mix.inputs[1].default_value=(.82,.80,.71,1);mix.inputs[2].default_value=(.32,.018,.012,1)
    links.new(add.outputs[0],mix.inputs[0]);links.new(mix.outputs[0],p.inputs['Base Color'])
    noise=n.new('ShaderNodeTexNoise');noise.inputs['Scale'].default_value=170
    links.new(tc.outputs['Object'],noise.inputs['Vector'])
    bump=n.new('ShaderNodeBump');bump.inputs['Strength'].default_value=.12;bump.inputs['Distance'].default_value=.00025
    links.new(noise.outputs['Fac'],bump.inputs['Height']);links.new(bump.outputs[0],p.inputs['Normal'])
    mat.diffuse_color=(.82,.80,.71,1) if 'кость' in name else (.32,.018,.012,1)
def plain(name,color,rough):
    mat=bpy.data.materials.get(name) or bpy.data.materials.new(name);mat.use_nodes=True
    p=next(n for n in mat.node_tree.nodes if n.type=='BSDF_PRINCIPLED');p.inputs['Base Color'].default_value=(*color,1);p.inputs['Roughness'].default_value=rough
    mat.diffuse_color=(*color,1);return mat
seat=plain('PAZ_Салон_серосиний_дерматин',(.075,.105,.115),.68)
inner=plain('PAZ_Салон_светлые_панели',(.52,.49,.40),.65)
floor=plain('PAZ_Салон_резиновый_пол',(.035,.04,.038),.87)
for o in model.children:
    if o.type!='MESH' or o.get('source_material')!='FrontColor':continue
    for mat in [seat,inner,floor]:
        if mat.name not in o.data.materials:o.data.materials.append(mat)
    indexes={m.name:i for i,m in enumerate(o.data.materials)}
    for face in o.data.polygons:
        c=sum((o.data.vertices[i].co for i in face.vertices),Vector())/len(face.vertices)
        exterior=abs(c.x)>.99 or abs(c.y)>3.28 or c.z>2.63
        if exterior:face.material_index=0
        elif c.z<.89:face.material_index=indexes[floor.name]
        elif c.z<1.60 and c.y<2.65:face.material_index=indexes[seat.name]
        else:face.material_index=indexes[inner.name]
# A broad controlled hood fold, not sinusoidal rubber-like warping.
vaz=s.objects['VAZ2101_MODEL']
for o in vaz.children:
    if o.type!='MESH' or not o.data.shape_keys:continue
    key=o.data.shape_keys.key_blocks.get('Crash_CrumpledNose')
    if not key:continue
    basis=o.data.shape_keys.key_blocks[0]
    for i,v in enumerate(basis.data):
        p=v.co.copy();t=max(0,min(1,(-p.y-1.02)/1.015));w=t*t*(3-2*t)
        q=p.copy();q.y+=.42*w;q.x*=1-.025*w
        q.z-=.055*w
        if o.name=='VAZ2101_Part_31':
            cross=max(0,1-(abs(p.x)/.67)**4)
            q.z+=.095*math.sin(math.pi*t)**1.4*cross
        else:q.z+=.025*w*(1-w)
        key.data[i].co=q
    o['damage_revision']='v05 coherent 420mm nose compression, 95mm broad hood fold, edges aligned with fenders'
s['hood_damage_revision']=5
# Actual camera-attached transparent card: visible during normal rendered playback.
cam=s.objects['01_ПАЗ_в_пурге'];nodes=s.node_tree.nodes
rgb=nodes['USER_TITLE_ORIGINAL_RGB'].image;mask=nodes['USER_TITLE_ALPHA_CUTOUT'].image
mat=bpy.data.materials.new('TITLE_Viewport_And_Render');mat.use_nodes=True;n=mat.node_tree.nodes;n.clear();links=mat.node_tree.links
tex=n.new('ShaderNodeTexImage');tex.image=rgb;alpha=n.new('ShaderNodeTexImage');alpha.image=mask
opacity=n.new('ShaderNodeValue');opacity.name='Title_Opacity'
for f,v in [(1,0),(1070,0),(1100,1),(1318,1),(1338,0),(3300,0)]:opacity.outputs[0].default_value=v;opacity.outputs[0].keyframe_insert(data_path='default_value',frame=f)
mul=n.new('ShaderNodeMath');mul.operation='MULTIPLY';links.new(alpha.outputs['Alpha'],mul.inputs[0]);links.new(opacity.outputs[0],mul.inputs[1])
em=n.new('ShaderNodeEmission');em.inputs['Strength'].default_value=1;links.new(tex.outputs['Color'],em.inputs['Color'])
trans=n.new('ShaderNodeBsdfTransparent');mix=n.new('ShaderNodeMixShader');links.new(mul.outputs[0],mix.inputs[0]);links.new(trans.outputs[0],mix.inputs[1]);links.new(em.outputs[0],mix.inputs[2])
out=n.new('ShaderNodeOutputMaterial');links.new(mix.outputs[0],out.inputs['Surface'])
methods=[i.identifier for i in mat.bl_rna.properties['surface_render_method'].enum_items]
if 'BLENDED' in methods:mat.surface_render_method='BLENDED'
mat.use_backface_culling=False
# Keep the checkpoint readable around the original artwork.
depth=.6;width=2*depth*math.tan(cam.data.angle_x/2)*.65;height=width*(rgb.size[1]/rgb.size[0])
mesh=bpy.data.meshes.new('Title_Camera_Card');mesh.from_pydata([(-width/2,-height/2,0),(width/2,-height/2,0),(width/2,height/2,0),(-width/2,height/2,0)],[],[(0,1,2,3)])
uv=mesh.uv_layers.new(name='UVMap')
for loop,coord in zip(uv.data,[(0,0),(1,0),(1,1),(0,1)]):loop.uv=coord
mesh.materials.append(mat);card=bpy.data.objects.new('ЗАСТАВКА_ЛОГОТИП_видна_при_воспроизведении',mesh);s.collection.objects.link(card);card.parent=cam;card.location=(0,.025,-depth)
if hasattr(card,'visible_shadow'):card.visible_shadow=False
for f,v in [(1,0),(1069,0),(1070,1),(1338,1),(1339,0),(3300,0)]:card.scale=(v,)*3;card.keyframe_insert(data_path='scale',frame=f)
for layer in card.animation_data.action.layers:
    for strip in layer.strips:
        for bag in strip.channelbags:
            for curve in bag.fcurves:
                for key in curve.keyframe_points:key.interpolation='CONSTANT'
# Do not draw the same title twice in final compositing.
for node in nodes:
    if node.type=='ALPHAOVER' and any(link.from_node.type=='TRANSFORM' for link in node.inputs[2].links):
        node.inputs[0].default_value=0
s['title_display']='camera-attached transparent emission card; viewport and render; former compositor overlay disabled'
s['intro_polish_revision']=5
entry={'file':str(source_file),'sha256':hashlib.sha256(source_file.read_bytes()).hexdigest(),'author':'EFX','license':'CC-BY-4.0','source':'https://sketchfab.com/3d-models/snow-pine-tree-and-bush-pack-lowpoly-7afc4ca23dd84adea90dc0ba8506c500','replaced_roadside_trees':changed}
text=bpy.data.texts.get('ASSETS_ИСТОЧНИКИ_И_ЛИЦЕНЗИИ');text.write('\nV05 '+json.dumps(entry,ensure_ascii=False)+'\n')
s['snow_pine_source_manifest']=json.dumps(entry,ensure_ascii=False)
for img in bpy.data.images:
    if img.source=='FILE' and img.has_data and not img.packed_file:
        try:img.pack()
        except RuntimeError:pass
s.frame_set(1290);s.camera=cam
bpy.ops.wm.save_as_mainfile(filepath=str(Path(bpy.data.filepath).with_name('Intro_Cutscene_POLISH_v05.blend')))
print('V05_SAVED','trees',changed,'shared new meshes',len(prototypes),'title',card.name)
