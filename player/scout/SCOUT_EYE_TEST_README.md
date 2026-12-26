# Scout eye material test (experimental)

This is an isolated approximation for Scout's Source `EyeRefract` material. It does not alter the live Scout MDL model or the main menu.

## What it uses
- `bug_reports/eye-iris-blue.vtf` for iris color
- `bug_reports/eye-extra.vtf` for ambient occlusion
- `bug_reports/eye-cornea.vtf` for the cornea normal/data channels

The eye-lightwarp VTF is intentionally not applied yet; its Source lighting ramp needs a separate shader-lighting implementation. This shader is an approximation, not a pixel-identical port of Source's EyeRefract shader.

## How to test
Attach `scout_eye_test.gd` to the root of a temporary scene that instances `bug_reports/Scout.fbx`. The script searches descendants of nodes named `eyeball_l` or `eyeball_r` and assigns the material to their MeshInstance3D children.

Check the Godot output for the number of eye meshes found and inspect the result in the preview. If the eye nodes are named differently by the FBX importer, adjust the name matching only after inspecting the imported node tree.
