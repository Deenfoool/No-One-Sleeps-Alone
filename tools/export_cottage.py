"""Run in a separate Blender process; never changes the author's .blend."""
import bpy,json,hashlib
from pathlib import Path
from mathutils import Matrix
ROOT=Path(__file__).resolve().parents[1]
OUT=ROOT/'assets/environment/cottage';OUT.mkdir(parents=True,exist_ok=True)
SOURCE=Path(r'C:/Users/salum/Documents/Codex/2026-12-11/reference-cottage/Village_house_REFERENCE.blend')
bpy.ops.wm.open_mainfile(filepath=str(SOURCE))
s=bpy.context.scene
# Resolve Blender's alpha-mask/palette wallpaper graph into glTF-compatible opaque PBR.
# Its UV pattern is fract(UV*scale), cropped to the middle 62.5% of the source image.
import numpy as np
wallpaper_scales={}
for material in bpy.data.materials:
 if not material.use_nodes or not material.name.startswith('Обои '):continue
 nt=material.node_tree
 palette=next((n for n in nt.nodes if n.type=='MIX_RGB'),None)
 image_node=next((n for n in nt.nodes if n.type=='TEX_IMAGE' and n.image),None)
 scaling=next((n for n in nt.nodes if n.type=='VECT_MATH' and n.operation=='SCALE'),None)
 if not palette or not image_node or not scaling:continue
 source=image_node.image;w,h=source.size
 px=np.empty(w*h*4,dtype=np.float32);source.pixels.foreach_get(px);px=px.reshape(h,w,4)
 size=512;xs=np.minimum((np.arange(size)+.5)*w/size,w-1).astype(int)
 ys=np.minimum((.1875+(np.arange(size)+.5)/size*.625)*h,h-1).astype(int)
 alpha=np.clip(px[ys[:,None],xs[None,:],3]*1.6,0,1)[...,None]
 a=np.array(palette.inputs[1].default_value[:3]);b=np.array(palette.inputs[2].default_value[:3])
 colors=np.ones((size,size,4),dtype=np.float32);colors[:,:,:3]=a*(1-alpha)+b*alpha
 key='wallpaper_'+hashlib.sha1(material.name.encode()).hexdigest()[:10]
 baked=bpy.data.images.new(key,width=size,height=size,alpha=False);baked.pixels.foreach_set(colors.ravel())
 baked.filepath_raw=str(OUT/(key+'.png'));baked.file_format='PNG';baked.save()
 wallpaper_scales[material.name]=scaling.inputs['Scale'].default_value
 nt.nodes.clear();out=nt.nodes.new('ShaderNodeOutputMaterial');bs=nt.nodes.new('ShaderNodeBsdfPrincipled');tex=nt.nodes.new('ShaderNodeTexImage');tex.image=baked
 nt.links.new(tex.outputs['Color'],bs.inputs['Base Color']);nt.links.new(bs.outputs[0],out.inputs['Surface']);bs.inputs['Roughness'].default_value=.94
processed_meshes=set()
for obj in s.objects:
 if obj.type!='MESH' or not obj.data.uv_layers.active:continue
 if obj.data.as_pointer() in processed_meshes:continue
 processed_meshes.add(obj.data.as_pointer())
 uv=obj.data.uv_layers.active
 for poly in obj.data.polygons:
  if poly.material_index>=len(obj.data.materials):continue
  material=obj.data.materials[poly.material_index]
  if material and material.name in wallpaper_scales:
   for li in poly.loop_indices:uv.data[li].uv*=wallpaper_scales[material.name]
C=Matrix(((1,0,0,0),(0,0,1,0),(0,-1,0,0),(0,0,0,1)))
def transform(m):
 p,q,z=(C@m@C.inverted()).decompose()
 return {'position':list(p),'rotation':[q.x,q.y,q.z,q.w]}
objects=[o for o in s.objects if o.type in {'MESH','EMPTY'} and not o.hide_render]
for o in list(objects):
 p=o.parent
 while p:
  if p not in objects:objects.append(p)
  p=p.parent
names={o.name:'c_'+hashlib.sha1(o.name.encode()).hexdigest()[:12] for o in objects}
roles={};doors=[]
for o in objects:
 old=o.name;role='detail'
 if old.startswith('Floor_'):role='floor'
 if old in ['Partition_1','Partition_2','Partition_3','Partition_4']:role='wall'
 roles[names[old]]={'role':role,'source':old,'cutaway':old.startswith('Air_')}
 if 'open_amount' in o:
  saved=o['open_amount'];poses=[]
  for value in [0,1]:
   o['open_amount']=value;o.update_tag();bpy.context.view_layer.update();poses.append(transform(o.matrix_basis))
  o['open_amount']=0;o.update_tag();bpy.context.view_layer.update()
  p=o.matrix_world.translation
  doors.append({'id':old,'node':names[old],'label':old,'position':[p.x,p.z,-p.y],'parts':[{'node':names[old],'closed':poses[0],'open':poses[1]}]})
for o in s.objects:o.select_set(False)
for o in objects:
 old=o.name;o.name=names[old]
 if o.animation_data:o.animation_data_clear()
 o.hide_set(False);o.hide_viewport=False;o.select_set(True)
for c in bpy.data.collections:c.hide_viewport=False
manifest={'version':1,'location_id':'village_cottage','source':str(SOURCE),'roles':roles,'doors':doors,'lights':[],'floors':[-1.65,.60,3.425]}
(OUT/'cottage_manifest.json').write_text(json.dumps(manifest,ensure_ascii=False,indent=2),encoding='utf-8')
for name in ['COTTAGE_ASSET_SOURCES','HOUSE_REFERENCE_README']:
 if name in bpy.data.texts:(OUT/(name+'.txt')).write_text(bpy.data.texts[name].as_string(),encoding='utf-8')
bpy.ops.export_scene.gltf(filepath=str(OUT/'village_cottage.glb'),export_format='GLB',use_selection=True,export_animations=False,export_cameras=False,export_lights=False,export_yup=True)
print('COTTAGE_EXPORTED',len(objects),len(doors))
