extends Node3D
## Experimental Godot approximation for Source's EyeRefract material.
## Attach this script to the root of an FBX preview scene containing the Scout model.

const EYE_SHADER: Shader = preload("res://player/scout/scout_eye_refract_approx.gdshader")

@export var model_root: NodePath = NodePath(".")

var _eye_material: ShaderMaterial

func _ready() -> void:
	_eye_material = ShaderMaterial.new()
	_eye_material.shader = EYE_SHADER

	var iris := _load_vtf("res://bug_reports/eye-iris-blue.vtf")
	var ao := _load_vtf("res://bug_reports/eye-extra.vtf")
	var cornea := _load_vtf("res://bug_reports/eye-cornea.vtf")
	var lightwarp := _load_vtf("res://bug_reports/eye_lightwarp.vtf")

	if not iris or not ao or not cornea or not lightwarp:
		push_error("Scout eye test: one or more required VTF textures could not be loaded.")
		return

	_eye_material.set_shader_parameter("iris_texture", iris)
	_eye_material.set_shader_parameter("ambient_occlusion_texture", ao)
	_eye_material.set_shader_parameter("cornea_texture", cornea)
	_eye_material.set_shader_parameter("lightwarp_texture", lightwarp)

	var root := get_node_or_null(model_root)
	if not root:
		push_error("Scout eye test: model_root path was not found.")
		return

	var found := _apply_to_eye_meshes(root, false)
	if found == 0:
		push_warning("Scout eye test: no MeshInstance3D under nodes named eyeball_l or eyeball_r was found.")
	else:
		print("Scout eye test: applied experimental EyeRefract approximation to ", found, " eye mesh(es).")

func _load_vtf(path: String) -> Texture2D:
	var vtf: VTFLoader = VTFLoader.create(path)
	if vtf == null:
		push_error("Scout eye test: failed to open " + path)
		return null
	var texture: Texture2D = vtf.compile_texture(VTFLoader.SRGBConversionMethod.DURING_IMPORT) as Texture2D
	vtf.done()
	return texture

func _apply_to_eye_meshes(node: Node, inside_eye: bool) -> int:
	var eye_context := inside_eye
	var lower_name := String(node.name).to_lower()
	if lower_name.contains("eyeball_l") or lower_name.contains("eyeball_r"):
		eye_context = true

	var applied := 0
	if eye_context and node is MeshInstance3D and node.mesh:
		node.material_override = _eye_material
		applied += 1

	for child in node.get_children():
		applied += _apply_to_eye_meshes(child, eye_context)
	return applied
