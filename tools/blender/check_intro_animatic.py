"""Blender-side acceptance checks for the staging file (not final visual approval)."""
import bpy
import json
import math
from pathlib import Path

scene=bpy.data.scenes['NOSA_INTRO_REVIEW_110s']
saved_frame=scene.frame_current
checks=[]

def check(condition,label):
    checks.append({'check':label,'passed':bool(condition)})

check(scene.render.fps==30 and scene.frame_start==1 and scene.frame_end==3300,'110 seconds at 30 fps')
cameras=sorted([m for m in scene.timeline_markers if m.camera],key=lambda m:m.frame)
expected_shots=8 if scene.get('chase_revision',0)>=4 else 10
check(len(cameras)==expected_shots and cameras[0].frame==1,'camera-bound shots match approved revision')
for i,marker in enumerate(cameras):
    end=cameras[i+1].frame-1 if i+1<len(cameras) else scene.frame_end
    check(marker.camera['shot_start']==marker.frame and marker.camera['shot_end']==end,'contiguous shot '+marker.name)
    for frame in [marker.frame,end]:
        scene.frame_set(frame);bpy.context.view_layer.update()
        check(scene.camera==marker.camera and all(math.isfinite(v) for row in marker.camera.matrix_world for v in row),'finite active camera '+str(frame))

for i in range(1,5):
    root=scene.objects['SURVIVOR_SLOT_'+str(i)]
    rig=scene.objects[root.name+'_Rig'];body=scene.objects[root.name+'_Body']
    check(root.get('runtime_slot')=='survivor_'+str(i-1),'stable survivor slot '+str(i))
    check(len(body.data.vertices)>8000 and len(body.vertex_groups)>40,'actual rigged mannequin '+str(i))
    check(any(m.type=='ARMATURE' and m.object==rig for m in body.modifiers),'matching deformation rig '+str(i))
    clips={strip.action.name for track in rig.animation_data.nla_tracks for strip in track.strips}
    check(any('Jog' in clip for clip in clips) and not any('Death' in clip for clip in clips),'chosen survivor runs and never dies '+str(i))
    scene.frame_set(3300)
    check(root.location.x>=106 and abs(root.location.z-(.615 if scene.get('landscape_revision',0)>=2 else .6))<.01,'survivor reaches authored house floor '+str(i))

fall=scene.objects['NPC_01_FALLS_Rig'];distract=scene.objects['NPC_02_DISTRACTS_Rig']
check(any('Death' in strip.action.name for t in fall.animation_data.nla_tracks for strip in t.strips),'only fallen additional NPC has fall clip')
check(not any('Death' in strip.action.name for t in distract.animation_data.nla_tracks for strip in t.strips),'distracting NPC fate stays unresolved')
check('HANDOFF_GAMEPLAY' in scene.timeline_markers,'explicit gameplay handoff cue')
check('TIME_JUMP_1_HOUR' in scene.timeline_markers,'explicit one-hour time jump cue')
scene.frame_set(1400)
check(abs(scene.objects['PAZ_STAGING_ROOT'].rotation_euler.y-math.pi/2)<.01,'bus rests on its side after time jump')
second_car=scene.objects['CAR_02_NO_HEADLIGHTS']
check(not any(o.type=='LIGHT' and (o.get('light_role')=='headlamp' or o.data.type=='SPOT') for o in second_car.children_recursive),'second car has no headlights')
fronts=[o for o in scene.objects if str(o.get('house_source_object','')).startswith('FrontWall_')]
check(len(fronts)==5,'five authored front walls copied')
for frame,expected in [(1,1),(3300,0)]:
    scene.frame_set(frame)
    for wall in fronts:
        nodes=[n for m in wall.data.materials if m and m.use_nodes for n in m.node_tree.nodes if n.type=='BSDF_PRINCIPLED']
        check(bool(nodes) and all(abs(n.inputs['Alpha'].default_value-expected)<.01 for n in nodes),'wall fade '+wall.get('house_source_object')+' '+str(frame))

missing=[i.filepath for i in bpy.data.images if i.source=='FILE' and i.filepath and not i.packed_file and not Path(bpy.path.abspath(i.filepath)).is_file()]
check(not missing,'no missing texture files')
check('ANIMATIC' in scene.get('production_status',''),'staging status remains explicit')
house=scene.objects['SELECTED_HOUSE_SLOT']
check(Path(bpy.data.filepath).resolve()!=Path(house['source_blend']).resolve(),'separate output preserves original house file')
scene.frame_set(saved_frame)
report={'status':'automated staging checks passed' if all(c['passed'] for c in checks) else 'failed','checks':checks,'not_verified':['final visual quality','continuous owner playback acceptance','final vehicle and character art','audio','Godot runtime and skip integration']}
path=Path(bpy.data.filepath).parent/'staging_checks.json'
path.write_text(json.dumps(report,ensure_ascii=False,indent=2),encoding='utf-8')
print('INTRO_CHECKS',len(checks),'FAILURES',sum(not c['passed'] for c in checks))
for c in checks:
    if not c['passed']:print('FAILED',c['check'])
if any(not c['passed'] for c in checks):raise RuntimeError('Intro staging check failed: '+str(path))
