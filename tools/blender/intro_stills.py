import bpy
s=bpy.context.scene
s.render.resolution_x=800;s.render.resolution_y=450;s.render.resolution_percentage=100
s.render.image_settings.file_format='PNG';s.eevee.taa_render_samples=3
s.render.use_motion_blur=False
for f in [1372,1434,1500,1568,1640,1703,2100,2307,2330,2539,3298]:
    s.frame_set(f)
    s.render.filepath='D:/NoOneSleepsAlone/intro-cutscene/eevee%d_%d.png'%(s['cinema_pass'],f)
    bpy.ops.render.render(write_still=True)

