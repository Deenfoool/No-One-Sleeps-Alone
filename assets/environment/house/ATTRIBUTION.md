# Family house

House, yard, shed, fence, lighting fixtures and doors were authored for No One Sleeps Alone in Blender, from the owner's reference and revisions. The current editable source is in `source/family_house_central_wings.blend` (snapshot of the live Blender scene including unsaved edits); the previous `source/family_house.blend` is preserved; `.gdignore` keeps it out of Godot's automatic Blender importer. The runtime asset is `family_house.glb`.

The vehicle is adapted from [Low Poly Delivery Van by Mint](https://mint.gg/free-3d-models/low-poly-delivery-van), released under [CC0 1.0 Universal](https://creativecommons.org/publicdomain/zero/1.0/). It was resized, cleaned and its image textures replaced by plain color materials. This is a generic delivery truck, not an exact GAZ vehicle.

The exporter retains the current scene only, assigns stable ASCII node names, writes gameplay metadata to `house_manifest.json`, and records independent closed/open transforms. It does not modify the source file. Example:

```text
blender --background --python tools/export_house.py
```

An alternate Blender source may be passed after `--`. Run Godot import and integration tests after exporting. Custom Blender Python panels and drivers are not runtime game controllers; Godot builds its own per-door AnimationPlayers from the manifest.

## CENTRAL_WINGS furnishings

The owner supplied these assets in the Blender scene. Names, authors, sources and licenses below were read from the original downloaded GLB `asset.extras`; the same metadata is preserved in `asset_sources.json`. Placement, scale and selection of parts were adapted in Blender; textures are embedded in the exported house.

- [USSR Fridge](https://sketchfab.com/3d-models/ussr-fridge-5a0ba464174e4dbe94aecfe1a036ca6a) — LongLight (https://sketchfab.com/LongLight); CC-BY-4.0 (http://creativecommons.org/licenses/by/4.0/). Source file: `ussr_fridge.glb`.
- [Old USSR bath](https://sketchfab.com/3d-models/old-ussr-bath-4a37f0744b7043c0b52253d9cba02fbc) — TheUnrealFaiZ (https://sketchfab.com/TheUnrealFaiZ); CC-BY-4.0 (http://creativecommons.org/licenses/by/4.0/). Source file: `old_ussr_bath.glb`.
- [Russian food 2000's : Food Asset Pack](https://sketchfab.com/3d-models/russian-food-2000s-food-asset-pack-ad9aa4bbeadf48c189483c921ac7142a) — DANILHELG (https://sketchfab.com/danilhelg); CC-BY-4.0 (http://creativecommons.org/licenses/by/4.0/). Source file: `russian_food_2000s__food_asset_pack.glb`.
- [Soviet interior props (residential, commercial)](https://sketchfab.com/3d-models/soviet-interior-props-residential-commercial-b6a390d5bf674fecb80edf27b747e575) — Georgeous (https://sketchfab.com/intice184); SKETCHFAB Standard (https://sketchfab.com/licenses). Source file: `soviet_interior_props_residential_commercial.glb`.
- [Concrete Fences](https://sketchfab.com/3d-models/concrete-fences-a5519943ae244e20afa3fd154c423371) — Chepuha54 (https://sketchfab.com/flynnslayer); CC-BY-NC-4.0 (http://creativecommons.org/licenses/by-nc/4.0/). Source file: `concrete_fences.glb`.
- [Classical Guitar - PS1 Low Poly](https://sketchfab.com/3d-models/classical-guitar-ps1-low-poly-c0ae96b52bed4f5791cf6cea9f213694) — Wersaus33 (https://sketchfab.com/wersaus33); CC-BY-4.0 (http://creativecommons.org/licenses/by/4.0/). Source file: `classical_guitar_-_ps1_low_poly.glb`.
- [Sideboard of the USSR](https://sketchfab.com/3d-models/sideboard-of-the-ussr-ce00bacd5fe244709956f4c2e45352ae) — zxcharred (https://sketchfab.com/zxcharred); CC-BY-4.0 (http://creativecommons.org/licenses/by/4.0/). Source file: `sideboard_of_the_ussr.glb`.
- [Enamel Mugs Pack](https://sketchfab.com/3d-models/enamel-mugs-pack-663f67ac90c0451d94b44f73c37849a8) — morcowca62 (https://sketchfab.com/morcowca62); SKETCHFAB Standard (https://sketchfab.com/licenses). Source file: `enamel_mugs_pack.glb`.
- [Кресло СССР | USSR](https://sketchfab.com/3d-models/ussr-2940f09e319a44d3bab3b4793346e811) — Vladislav Horiainov (https://sketchfab.com/gradislav23); CC-BY-4.0 (http://creativecommons.org/licenses/by/4.0/). Source file: `2940f09e319a44d3bab3b4793346e811.glb`.

Concrete Fences is marked CC-BY-NC-4.0 in the supplied file: it remains a local prototype asset and needs replacement or separate commercial permission before a commercial release. The two Sketchfab Standard assets retain that license; purchase/entitlement records are not included in this repository.
