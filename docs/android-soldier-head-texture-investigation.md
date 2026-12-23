# Android Soldier head texture investigation

## Reproduction

On the Android APK tested on an OPPO A3x, gameplay otherwise works, but the Soldier's head renders white. The eye textures remain visible.

## Findings on `android-port`

- `player/soldier/mat/head_mat.tres` references `res://player/soldier/mat/soldier_head.png` as its albedo texture.
- `player/body/BodyModel.tscn` assigns `head_mat.tres` to mesh surface 2; the eye material is assigned to surfaces 1 and 3.
- `player/soldier/mat/soldier_head.png.import` declares `metadata.imported_formats = ["lossless"]` and `vram_texture = false`, while also listing platform-specific `path.s3tc` and `path.etc2` outputs. This combination needs verification against a clean Godot 4.5 import and Android export.
- Disabling generated LODs in `player/soldier/soldier.glb.import` was tested in an APK and did not resolve the white head.

## Next diagnostic steps

1. Verify that the head PNG is imported and packaged in the Android export with the expected texture format.
2. Inspect the imported Soldier mesh surface/material mapping after a clean import.
3. Make one targeted change only after identifying which stage loses the head texture, then build and test another APK.

## Status

**Unresolved.** No fix is claimed. The next change should be based on the import/export and mesh inspection above, not another blind material tweak.
