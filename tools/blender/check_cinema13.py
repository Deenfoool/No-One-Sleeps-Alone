import bpy,os,runpy
s=bpy.context.scene
assert s['cinema_pass']in (13,14)
cast=[q for q in s.objects if q.name.startswith('Civilian_')]
assert len(cast)==22
assert len(set(q['preset'] for q in cast))==8
for q in cast:
    assert q.modifiers[0].object==q.parent
    assert all(c.hide_render for c in q.parent.children if c.type=='MESH' and c!=q)
assert any(sound.packed_file for sound in bpy.data.sounds)
assert len([q for q in s.objects if q.name.startswith('Снег • след')])>400
runpy.run_path(os.path.join(os.path.dirname(__file__),'check_intro_escape.py'))
print('PASS CAST',flush=True)
s.render.engine='BLENDER_WORKBENCH'
s.render.resolution_x=720;s.render.resolution_y=405;s.render.resolution_percentage=100
s.render.image_settings.file_format='PNG';s.render.use_compositing=False
s.display.render_aa='FXAA'
s.display.shading.color_type='MATERIAL'
for f in [1372,1434,1500,1568,1703,1640,2100,2106,2307,2539,3050,3200,3298]:
    s.frame_set(f)
    s.render.filepath='D:/NoOneSleepsAlone/intro-cutscene/pose%d_%d.png'%(s["cinema_pass"],f)
    bpy.ops.render.render(write_still=True)

