# Scout VVD/VTX weight mapping — validation status

Branch: `android-port`

## Confirmed source layout

The Scout source files agree on checksum `-265699351`:

- MDL v48: 623,312 bytes; one bodypart/model; 64 bones.
- VVD v4: 650,032 bytes; 10,152 highest-detail vertices; vertex data begins at byte 304.
- VTX v7 DX90: 279,739 bytes; LOD 0 has four meshes and six strips.

The four mesh `vertexoffset` / `numvertices` pairs are:

| Mesh | vertexoffset | numvertices |
|---|---:|---:|
| 0 | 0 | 7,871 |
| 1 | 7,871 | 2,227 |
| 2 | 10,098 | 27 |
| 3 | 10,125 | 27 |

## VVD fixups — correctly applied

The VVD header reports 20 fixups at byte 64 and vertex data at byte 304. The fixups must be applied in their stored order for root LOD 0, following Valve's `Studio_LoadVertexes` logic: skip entries below the requested root LOD, copy each source range to the next consecutive target range, and advance the target count.

This creates a target-to-source vertex lookup for the 10,152 model vertices. The raw VVD file order must not be treated as the final mesh order.

## VTX relative offsets — verified

VTX structures are byte-packed. The strip header is 27 bytes. The Source SDK defines the strip's `vertOffset` as an offset into the strip-group vertex array, and the strip's bone-state-change offset as relative to the strip header.

Therefore:
- Strip vertex record start = strip-group vertex-array start + strip.vertOffset × 9 bytes.
- Bone palette start = strip file offset + strip.boneStateChangeOffset.

All six strips were parsed using these rules.

## Weight-slot cross-validation — passed

For every VTX vertex:
1. Resolve `origMeshVertID` through its MDL mesh's `vertexoffset`.
2. Apply the VVD root-LOD-0 fixup lookup to find the correct raw VVD source vertex.
3. Map each VTX hardware bone ID through that strip's bone-state-change palette.
4. Compare the mapped model bone IDs against the VVD bone-index slots selected by `boneWeightIndex`.

Results:

| Validation | Result |
|---|---:|
| VTX vertices checked | 6,114 |
| Exact weight-slot and bone matches | 6,114 |
| Invalid vertex ranges | 0 |
| Invalid original mesh vertex IDs | 0 |
| Missing strip-palette mappings | 0 |
| Invalid influence counts | 0 |

The six strips contain 3,658 + 889 + 1,059 + 472 + 18 + 18 vertices. Every checked VTX weight slot maps to the corresponding VVD weight and model bone exactly.

**Conclusion:** the Scout source mesh-to-skeleton skin-weight mapping is validated. The next step is to generate a rigged interchange model (preferably GLB/glTF) with the 64-bone hierarchy, mesh geometry, skin weights, and materials. Animation extraction and Godot runtime testing remain separate tasks.

## References

- Valve Source SDK 2013 `studio.h`: VVD fixup structure and `Studio_LoadVertexes`.
- Valve Source SDK `optimize.h`: packed VTX structures, strip vertex offsets, and bone-state-change offsets.

No gameplay scene, FBX preview, or main-menu startup setting was changed by this analysis.
