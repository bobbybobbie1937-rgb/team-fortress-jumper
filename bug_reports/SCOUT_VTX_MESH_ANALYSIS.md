# Scout rig reconstruction — VTX and MDL mesh decode

Branch: `android-port`

## Verified source files

- `player/scout/scout.mdl` — Source Studio Model v48, 623,312 bytes.
- `player/scout/scout.vvd` — VVD v4, 650,032 bytes.
- `player/scout/scout.dx90.vtx` — VTX v7, 279,739 bytes.
- All three carry checksum `-265699351`.

## MDL bodypart and mesh layout

The MDL has one bodypart named `scout`, with one model and four meshes. The four mesh material indices and MDL vertex counts are:

| Mesh | Material index | MDL vertex count |
|---|---:|---:|
| 0 | 0 | 7,871 |
| 1 | 1 | 2,227 |
| 2 | 2 | 27 |
| 3 | 3 | 27 |

The model's 11 texture directory entries include `scout_red`, `scout_head_red`, `eyeball_l`, and `eyeball_r`, plus blue/invulnerability variants. The four mesh material indices map to the first four entries in this directory.

## VTX LOD 0 layout

The VTX header contains one bodypart, one model, seven LODs. LOD 0 has four meshes, matching the four MDL meshes. The VTX strip groups decode as follows:

| Mesh | Group | VTX vertices | Indices | Strips |
|---|---:|---:|---:|---:|
| 0 | 0 | 4,547 | 15,360 | 2 |
| 1 | 0 | 1,059 | 5,574 | 1 |
| 1 | 1 | 472 | 2,388 | 1 |
| 2 | 0 | 18 | 60 | 1 |
| 3 | 0 | 18 | 60 | 1 |

All five strips are flagged as triangle lists. The two strips in mesh 0 contain 12,435 and 2,925 indices respectively; their index ranges are contiguous within the strip-group index buffer. The strip header is 27 bytes, with a 16-bit bone count, one-byte flags field, and relative index/vertex offsets.

## Important validation note

The MDL and VTX each describe four corresponding meshes, and VTX LOD 0 provides the index/strip topology needed to reconstruct them. However, VTX group vertex counts do not simply equal the MDL per-mesh vertex counts. Reconstruction must use each VTX vertex's `origMeshVertID` to map back into the MDL/VVD mesh vertex space; do not assume the VTX vertex index is a direct VVD vertex index.

The previous VVD analysis established that its 10,152 vertices contain valid skin weights referencing the 64-bone skeleton. The next implementation task is to decode each VTX group's vertex remap records and 16-bit index buffers, map those records through `origMeshVertID`, and then emit triangle surfaces with the matching VVD positions, normals, UVs, and skin weights.

No gameplay scene, current FBX preview, or main-menu startup setting was changed during this analysis.
