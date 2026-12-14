"""Saved scene regressions for the owner's v05 polish and viewport title."""
import bpy,json,math
from pathlib import Path
s=bpy.data.scenes['NOSA_INTRO_REVIEW_110s'];saved=s.frame_current;checks=[]
def check(ok,label):checks.append({'check':label,'passed':bool(ok)})
check(s.get('intro_polish_revision')==5,'revision 5 recorded')
forest=next(c for c in bpy.data.collections if len(c.objects)>=7500)
new=[o for o in forest.objects if o.get('supplied_snow_pine')]
check(len(new)==s.get('supplied_snow_pines') and len(new)>500,'supplied pine instances replace foreground trees')
check(len({o.data.as_pointer() for o in new})==2,'two shared supplied pine meshes')
check(all(not o.hide_get() for o in forest.objects),'full forest visible in viewport')
check(all(abs(o.rotation_euler.x)<1e-5 and abs(o.rotation_euler.y)<1e-5 for o in new),'new pines stand upright')
check(all(len(o.data.uv_layers)>0 for o in new),'source pine UVs retained')
for mesh in {o.data for o in new}:
    check(min(v.co.z for v in mesh.vertices)>-.025,'pine root at ground '+mesh.name)
    check(mesh.get('license')=='CC-BY-4.0','pine licence '+mesh.name)
    check(max(v.co.z for v in mesh.vertices)>4,'pine is full-height geometry '+mesh.name)
check(s.get('viewport_preview_mode')=='FULL_RENDERED','full rendered viewport requested')
for o in s.objects:
    if o.name=='Метель_дымка' or o.name.startswith('Blizzard_Chase_Layer_'):
        check(not o.hide_get(),'weather visible '+o.name)
hood=s.objects['VAZ2101_Part_31'];base=hood.data.shape_keys.key_blocks[0];key=hood.data.shape_keys.key_blocks['Crash_CrumpledNose']
check(max(v.co.z-b.co.z for v,b in zip(key.data,base.data))<.10,'hood fold below 100mm')
check(max(abs(v.co.y-b.co.y) for v,b in zip(key.data,base.data))<.43,'hood compression below 430mm')
check(max(abs(v.co.x-b.co.x) for v,b in zip(key.data,base.data))<.02,'hood has no sinusoidal side warp')
for f,value in [(930,0),(936,0),(950,1),(1290,1)]:
    s.frame_set(f);check(abs(key.value-value)<1e-4,'damage timing '+str(f))
card=next(o for o in s.objects if o.name.startswith('ЗАСТАВКА_ЛОГОТИП'))
check(card.parent==s.objects[s['opening_camera']],'title attached to active camera')
check(not card.hide_get() and not card.hide_render,'title visible to viewport and render')
check(-1<card.location.z<-.1,'title between near clip and nearest scenery')
mat=card.data.materials[0]
check(any(n.type=='EMISSION' for n in mat.node_tree.nodes),'title independent of lighting')
check(len([n for n in mat.node_tree.nodes if n.type=='TEX_IMAGE' and n.image.packed_file])==2,'original artwork and alpha packed')
for f,visible in [(260,False),(936,False),(1180,True),(1290,True),(1400,False)]:
    s.frame_set(f)
    check((card.scale.x>.5)==visible,'viewport title scale cue '+str(f))
    opacity=mat.node_tree.nodes['Title_Opacity'].outputs[0].default_value
    check((opacity>.99)==visible,'viewport title opacity cue '+str(f))
for m in [bpy.data.materials['PAZ_Заводская_слоновая_кость'],bpy.data.materials['PAZ_Заводская_красная_полоса']]:
    p=next(n for n in m.node_tree.nodes if n.type=='BSDF_PRINCIPLED')
    check(p.inputs['Base Color'].is_linked,'continuous paint mask '+m.name)
    check(p.inputs['Metallic'].default_value==0,'dielectric bus enamel '+m.name)
s.frame_set(saved)
report={'status':'passed' if all(c['passed'] for c in checks) else 'failed','checks':checks,'tree_count':len(new),'not_verified':['owner playback acceptance','stable real-time FPS','Godot runtime']}
Path(bpy.data.filepath).with_name('polish_checks.json').write_text(json.dumps(report,ensure_ascii=False,indent=2),encoding='utf-8')
print('POLISH_CHECKS',len(checks),'FAILURES',sum(not c['passed'] for c in checks))
for c in checks:
    if not c['passed']:print('FAILED',c['check'])
if not all(c['passed'] for c in checks):raise RuntimeError('v05 polish regression')
