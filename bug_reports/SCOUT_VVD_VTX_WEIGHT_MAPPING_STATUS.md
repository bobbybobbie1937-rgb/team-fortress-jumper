# Scout VVD/VTX weight mapping — validation status

Branch: `android-port`

## Confirmed source layout

The Scout source files still agree on checksum `-265699351`:

- MDL v48: 623,312 bytes; one bodypart/model; 64 bones.
- VVD v4: 650,032 bytes; 10,152 highest-detail vertices; vertex data begins at byte 304.
- VTX v7 DX90: 279,739 bytes; LOD 0 has four meshes and six strips.

The MDL model's `vertexindex` is 0 bytes, so the model's global vertex base is 0. Its four mesh `vertexoffset` / `numvertices` pairs are:

| Mesh | vertexoffset | numvertices |
|---|---:|---:|
| 0 | 0 | 7,871 |
| 1 | 7,871 | 2,227 |
| 2 | 10,098 | 27 |
| 3 | 10,125 | 27 |

These values confirm the previously used mesh-local-to-model-global vertex ranges.

## VVD fixup table

The VVD header reports 20 fixups at byte 64 and a vertex-data start at byte 304. The 20 fixup ranges cover 10,152 source vertex IDs in total. The source ID ranges are unique in this file (no overlap), but they are listed in LOD-related order rather than simple ascending order.

Important: a converter must implement the VVD LOD fixup rules deliberately. It must not casually treat the fixup table as an ordinary sorted index list. The highest-detail vertex count is 10,152, matching the MDL model's vertex count.

## VTX relative offsets

VTX structures are byte-packed. The VTX strip header is 27 bytes. Its `boneStateChangeOffset` is relative to the strip header, not an absolute file offset. For example, the first strip begins at byte 938 and its relative palette offset is 276,537; the actual palette begins at byte 277,475. Its first mappings decode as hardware IDs 0, 1, 2, 3 to model bone IDs 11, 12, 6, 13.

This confirms that strip palette offsets must be resolved as:

`palette_file_offset = strip_file_offset + boneStateChangeOffset`

## Remaining blocker — weight-slot cross-validation

The VTX vertex records expose `boneWeightIndex[3]`, `numBones`, `origMeshVertID`, and `boneID[3]`. The intended mesh mapping is:

`model_vertex_id = mesh.vertexoffset + origMeshVertID`

The strip's bone-state-change records map hardware bone IDs to model bone IDs. However, the first-pass comparison between VTX weight slots, VVD bone-weight slots, and strip palette mappings did not produce a clean one-to-one match. It also produced inconsistent apparent influence counts. Therefore the current comparison is **not accepted as validation**, and no rigged GLB should be generated from those assumptions yet.

Next required work:
1. Re-check the VTX vertex record interpretation and the VVD fixup application against the Source SDK structures.
2. Confirm each active VTX weight slot resolves to the correct VVD weight and model bone.
3. Only then build the rigged mesh and skeleton.

No gameplay scene, FBX preview, or main-menu startup setting was changed by this analysis.
