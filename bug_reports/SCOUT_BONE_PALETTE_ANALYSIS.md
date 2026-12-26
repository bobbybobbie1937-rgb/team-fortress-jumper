# Scout VTX bone palette decode

Branch: `android-port`

This pass decodes the per-strip bone-state-change tables and validates VTX vertex hardware bone IDs against them.

## VTX vertex record

LOD 0 uses 9-byte VTX vertex records:
- byte 0–2: `boneWeightIndex[3]`
- byte 3: `numBones`
- bytes 4–5: `origMeshVertID` (uint16)
- byte 6–8: `boneID[3]`

The earlier vertex-remap validation confirmed every `origMeshVertID` maps into the matching MDL mesh's VVD vertex range.

## Per-strip hardware bone palettes

The strip's bone-state-change table maps each hardware bone ID to the actual MDL skeleton bone index. Each strip must be checked only against the VTX vertices in that strip's own vertex range, not every vertex in the parent group.

| Mesh/group | Strip | Strip vertices | Bone-state entries | Distinct hardware IDs used | Missing palette entries |
|---|---:|---:|---:|---:|---:|
| 0/0 | 0 | 3,658 | 53 | 53 | 0 |
| 0/0 | 1 | 889 | 17 | 17 | 0 |
| 1/0 | 0 | 1,059 | 3 | 3 | 0 |
| 1/1 | 0 | 472 | 3 | 3 | 0 |
| 2/0 | 0 | 18 | 1 | 1 | 0 |
| 3/0 | 0 | 18 | 1 | 1 | 0 |

All palette target bone indices are in the valid 0–63 range for Scout's 64-bone MDL skeleton. Every hardware bone ID actually used by a vertex in each strip has a corresponding entry in that strip's palette.

## Confirmed reconstruction procedure

For each strip:
1. Read its vertex range and bone-state-change table.
2. Build a hardware-ID-to-skeleton-bone-index map from the table.
3. For each VTX vertex in that strip, read `numBones`, `boneWeightIndex[3]`, and `boneID[3]`.
4. Map each active hardware `boneID` through the strip palette to the MDL skeleton bone index.
5. Resolve `origMeshVertID` through the MDL mesh's VVD vertex offset.
6. Read that VVD vertex's weight values and apply the VTX `boneWeightIndex` slot mapping.
7. Emit the triangle indices from the strip-group's 16-bit index buffer, offsetting each group-local VTX vertex index by the group's vertex base in the generated surface.

## Scope

The bone palettes and their referenced IDs are now validated against the 64-bone skeleton. This confirms the necessary remapping information is present. It is not yet a generated GLB/FBX and is not a visual render test. The next implementation pass must combine VVD weight slots with the VTX bone indices and palette mappings, then serialize a skinned mesh and skeleton.
