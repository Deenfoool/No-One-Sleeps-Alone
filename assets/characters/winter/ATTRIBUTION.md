# Winter wardrobe

The user supplied the following GLBs on 2026-12-12. Original authors and redistribution permissions have not been independently verified. Keep these derivatives local until publication rights are confirmed. The CC0 string in a filename alone does not establish a license.

| Output | Source |
|---|---|
| gear_0 | full_sail_university_bomber_jacket.glb and byte-identical full_sail_university_bomber_jacket(1).glb |
| gear_1 | heavy_worn_jacket.glb |
| gear_2 | modern_denim_jacket_mirtebotman.glb |
| gear_3 | tommy_hilfiger_jacket.glb |
| gear_4 | green_shirt_hood_scan_medpoly.glb |
| gear_5 | old_backpack__renewed_hope.glb |
| gear_6 | clothing_and_character_kit_1.0_fbx_cc0.glb, cut and reshaped with an added folded edge and crown |

Bodies use the Ara assets documented in ../ara/ATTRIBUTION.md with the shared Quaternius rig documented in ../quaternius/ATTRIBUTION.md. Source bodies remain unchanged. Generate wear.blend with tools/blender/wardrobe_sources.py and run wardrobe_fit.py on the v14 scene. Exported GLBs use named binds and embedded textures. Preserve the .glb.import files for embedded image handling.
## RigModels cast (local project only)

User-supplied ZIPs, 2026-12-12. Publication and redistribution rights unverified. No license was provided with the archives. Check rights before distribution. The original model and JPG files stay outside the repository.

| Input archive | Extract as | Usage |
| --- | --- | --- |
| 380S6OMZCIB5I21RNXXITH7WJ_Injured Idle.zip | cast0 | Beatrice, projected JPG, injured idle |
| KX5M6LOD8J9GXOBEJHOUMU4N8_Running.zip | cast1 | Thomas, projected JPG, run |
| R540JYEP9RI2EHO7FELVU4UJ7_Multi-Animations.zip | cast2 | Dennis, walk, injured walk with blended arms |
| PGV6NUCV9PATC0NPDB1GLXMWU_Multi-Animations.zip | cast3 | Young man, original color map |

Extract each pair as castN.glb and castN.jpg into the same external input directory. From project root run python tools/rigmodels_cast.py INPUT_DIRECTORY with NumPy, SciPy and Pillow. Requires winter bodies from wardrobe_fit.py. Outputs contain scanned heads, cuffs and winter bodies. cast2.glb also carries shared in-place animations. Do not edit the numeric mapping of saved cast IDs in civilian_models.gd.
