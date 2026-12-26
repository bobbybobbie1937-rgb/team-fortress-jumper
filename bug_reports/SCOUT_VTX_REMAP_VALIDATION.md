# Scout VTX vertex remap and index validation

Branch: `android-port`

The VTX LOD 0 mesh groups were decoded using the 9-byte VTX vertex records and 16-bit index buffers.

## Vertex remap validation

Each VTX vertex's `origMeshVertID` was read as a 16-bit value at record offset +4. All remapped IDs fall within the corresponding MDL mesh's vertex range.

| MDL/VTX mesh | Group | VTX vertices | Unique original IDs | Original ID range |
|---|---:|---:|---:|---:|
| 0 | 0 | 4,547 | 4,497 | 0–7,870 |
| 1 | 0 | 1,059 | 1,059 | 0–2,226 |
| 1 | 1 | 472 | 472 | 1–2,174 |
| 2 | 0 | 18 | 18 | 0–26 |
| 3 | 0 | 18 | 18 | 0–26 |

No remapped original vertex ID exceeds its MDL mesh's vertex count. Mesh 1 is split into two VTX groups; both groups map to the same MDL mesh-local vertex space.

## Index validation

All VTX indices are 16-bit references into their corresponding strip-group vertex arrays. Every index is in range. Each strip is flagged as a triangle list, and the strip index counts match the parent group's index count.

| Mesh | Group | Indices | Triangles | Invalid index references |
|---|---:|---:|---:|---:|
| 0 | 0 | 15,360 | 5,120 | 0 |
| 1 | 0 | 5,574 | 1,858 | 0 |
| 1 | 1 | 2,388 | 796 | 0 |
| 2 | 0 | 60 | 20 | 0 |
| 3 | 0 | 60 | 20 | 0 |
| **Total** | | **23,442** | **7,814** | **0** |

## Reconstruction mapping

For each VTX index:
1. Resolve the index into the strip group's VTX vertex record.
2. Read that record's `origMeshVertID`.
3. Add the corresponding MDL mesh's VVD vertex offset (0, 7,871, 10,098, or 10,125).
4. Use that global VVD vertex to retrieve position, normal, UV, and skin weights.

The mapping is validated for all VTX vertex records and all indices. This establishes the topology-to-VVD lookup path needed for mesh reconstruction. It does not yet prove that the final exported rigged model renders correctly; bone palette handling and final Godot/glTF output still need implementation and testing.
