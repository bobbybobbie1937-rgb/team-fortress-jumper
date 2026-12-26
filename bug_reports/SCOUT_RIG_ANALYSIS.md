# Scout rig extraction analysis

Branch: `android-port`

## Source files checked
- `player/scout/scout.mdl` — Source Studio Model v48, 623,312 bytes
- `player/scout/scout.vvd` — VVD v4, 650,032 bytes
- `player/scout/scout.dx90.vtx` — VTX v7, 279,739 bytes

All three files have the same checksum: `-265699351`. This confirms they belong to the same model build.

## Skeleton
The MDL header declares **64 bones**. The hierarchy was read from the MDL bone table. Examples:
- `bip_pelvis` (root)
- `bip_spine_0` → `bip_spine_1` → `bip_spine_2` → `bip_spine_3`
- `bip_neck` → `bip_head`
- left and right hip, knee, foot, collar, upper arm, lower arm and hand bones
- finger chains, dogtag bones, pack bones, weapon bones and forearm helper bones

## Skin weights
The highest-detail VVD LOD contains **10,152 vertices**. Each VVD vertex stores:
- 3 floating-point weight slots
- 3 byte-sized bone indices
- 1 byte influence count

Decoded results:
- 7,723 vertices have 1 bone influence
- 1,974 vertices have 2 bone influences
- 455 vertices have 3 bone influences
- No vertex has more than 3 influences
- Every vertex's active weights sum to approximately 1.0
- All referenced bone indices are within the 64-bone skeleton

61 of the 64 bones are referenced by vertex skin weights. The three unused bones are `bip_dogtag_0`, `weapon_bone`, and `weapon_bone_1`; these can still be useful attachment/animation bones.

## Conclusion
**The original Scout MDL + VVD contain a complete usable skeleton and skin-weight data.** We do not need to invent a new rig or manually weight the Scout mesh.

## Next extraction stage
Reconstruct the render mesh:
1. Decode MDL bodyparts, models, meshes and material assignments.
2. Decode VTX strip/group index data into triangle indices, matching VVD vertices.
3. Apply VVD fixups for the selected LOD.
4. Build a rigged mesh with the MDL bone hierarchy and VVD weights.
5. Export to glTF/GLB or FBX and verify in Godot.

No live Scout model, gameplay scene, or project startup setting was changed during this analysis.
