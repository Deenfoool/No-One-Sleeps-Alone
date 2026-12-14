# Quaternius mannequins and locomotion

Author: **Quaternius**. License: **CC0 1.0 Universal**. Commercial use, modification and redistribution permitted. Original license files are preserved alongside the assets.

Official sources:
- [Universal Animation Library](https://quaternius.com/packs/universalanimationlibrary.html): male mannequin and in-place idle, walk, jog, sprint, crouch, interaction and death clips.
- [Universal Animation Library 2](https://quaternius.com/packs/universalanimationlibrary2.html): female mannequin and `ClimbUp_1m`.
- [CC0 deed](https://creativecommons.org/publicdomain/zero/1.0/).

Downloaded 2026-12-10 from the [Atelier mirror](https://github.com/WaviestSun/atelier-packs), whose release files preserve the original archives. Checksums verified before use:

| Original file | SHA-256 |
|---|---|
| `UAL1_Standard.glb`, release `characters-1` | `69591853d817488edaa8fd9bf8fc1d821eaeaf789f8627b3cd23b41c4ed67997` |
| `Universal-Animation-Library-2-Standard.zip`, release `packs-2` | `4008ea208a604773a2b2177d965f0f5d3195498b5bf838c3f5785d68e95f2a68` |

Runtime files:
- `UAL1_Standard.glb` is a derivative containing eight selected clips, pruned and deduplicated with glTF Transform; original approximately 7.6 MB, derivative approximately 1.94 MB.
- `Mannequin_F.glb` is the unchanged `Female Mannequin/Unreal-Godot/Mannequin_F.glb` from the second archive.
- `UAL2_Climb.glb` retains only `ClimbUp_1m`, pruned with glTF Transform.

The adapters share animation data by compatible 65-bone identities and adjust position/rest-rotation keys to the female skeleton. Surface tint is per character; height comes from the existing character profile. No changes were made to generated names, sex, portraits, traits, or simulation.

These are neutral rigged mannequins, not final clothed survivor characters. `ClimbUp_1m` is a short climbing/mantling clip repeated during the current ladder transition, not a bespoke ladder hand/foot-contact animation.

2026-12-11 domestic interaction derivatives: `UAL1_Domestic.glb` retains Interact, Fixing_Kneeling, Sitting_Idle_Loop, PickUp_Table; `UAL2_Domestic.glb` retains Consume and LayToIdle from the same verified CC0 originals above. Runtime retargets the lying starting pose and sitting loop; hand contact is a generic interaction clip, not bespoke kitchen IK.

2026-12-11 interaction pass: domestic derivative additionally retains Sitting_Enter and Sitting_Exit from the same CC0 archive. Bed transitions blend the imported sitting clips and lying pose. Runtime-native FABRIK hand contact, wooden spoon/pan/log presentation and staged cancellation are project-authored adapters, not additional downloaded animation licenses.
