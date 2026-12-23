extends Control

const JOYSTICK_RADIUS := 76.0
const LOOK_SENSITIVITY := 1.0
const WEAPON_BUTTON_RADIUS := 27.0

var joystick_finger := -1
var look_finger := -1
var joystick_origin := Vector2.ZERO
var joystick_vector := Vector2.ZERO
var held_buttons: Dictionary = {}

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	z_index = 100
	queue_redraw()

func _process(_delta: float) -> void:
	var player := Player.local
	if player == null:
		return
	player.input.mobile_movement = joystick_vector
	player.input.jumped = held_buttons.has("jump")
	player.input.crouched = held_buttons.has("crouch")
	player.input.firing_primary = held_buttons.has("fire")
	queue_redraw()

func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed:
			_begin_touch(event.index, event.position)
		else:
			_end_touch(event.index)
	elif event is InputEventScreenDrag:
		if event.index == joystick_finger:
			_update_joystick(event.position)
			get_viewport().set_input_as_handled()
		elif event.index == look_finger:
			var player := Player.local
			if player:
				player.view_pivot.rotate_from_touch(event.relative * LOOK_SENSITIVITY)
			get_viewport().set_input_as_handled()

func _begin_touch(index: int, pos: Vector2) -> void:
	var size := get_viewport_rect().size
	if pos.x < size.x * 0.43 and joystick_finger == -1:
		joystick_finger = index
		joystick_origin = pos
		_update_joystick(pos)
		get_viewport().set_input_as_handled()
		return

	var button := _button_at(pos, size)
	if button != "":
		held_buttons[button] = index
		if button.begins_with("weapon"):
			_select_weapon(button)
		get_viewport().set_input_as_handled()
		return

	if pos.x >= size.x * 0.43 and look_finger == -1:
		look_finger = index
		get_viewport().set_input_as_handled()

func _select_weapon(button: String) -> void:
	var player := Player.local
	if player == null:
		return
	var manager = player.weapon_manager
	match button:
		"weapon1":
			if manager.primary_weapon:
				manager.switch_to_by_path.rpc(manager.primary_weapon.get_path())
		"weapon2":
			if manager.secondary_weapon:
				manager.switch_to_by_path.rpc(manager.secondary_weapon.get_path())
		"weapon3":
			if manager.melee_weapon:
				manager.switch_to_by_path.rpc(manager.melee_weapon.get_path())
		"weapon4":
			var extra_weapon := manager.get_node_or_null("GrenadeLauncher")
			if extra_weapon:
				manager.switch_to_by_path.rpc(extra_weapon.get_path())

func _end_touch(index: int) -> void:
	if index == joystick_finger:
		joystick_finger = -1
		joystick_vector = Vector2.ZERO
	if index == look_finger:
		look_finger = -1
	for button in held_buttons.keys():
		if held_buttons[button] == index:
			held_buttons.erase(button)

func _update_joystick(pos: Vector2) -> void:
	var delta := pos - joystick_origin
	joystick_vector = Vector2(delta.x, delta.y) / JOYSTICK_RADIUS
	joystick_vector = joystick_vector.limit_length(1.0)
	if joystick_vector.length() < 0.12:
		joystick_vector = Vector2.ZERO

func _button_at(pos: Vector2, size: Vector2) -> String:
	if pos.distance_to(Vector2(size.x * 0.88, size.y * 0.73)) < 48.0:
		return "jump"
	if pos.distance_to(Vector2(size.x * 0.76, size.y * 0.88)) < 43.0:
		return "crouch"
	if pos.distance_to(Vector2(size.x * 0.88, size.y * 0.49)) < 48.0:
		return "fire"
	var weapon_y := size.y * 0.91
	for slot in range(4):
		var weapon_center := Vector2(size.x * (0.59 + slot * 0.095), weapon_y)
		if pos.distance_to(weapon_center) < WEAPON_BUTTON_RADIUS + 8.0:
			return "weapon%d" % (slot + 1)
	return ""

func _draw() -> void:
	var size := get_viewport_rect().size
	var center := joystick_origin if joystick_finger != -1 else Vector2(size.x * 0.16, size.y * 0.78)
	draw_circle(center, JOYSTICK_RADIUS, Color(0.08, 0.10, 0.13, 0.28))
	draw_arc(center, JOYSTICK_RADIUS, 0.0, TAU, 48, Color(1, 1, 1, 0.55), 2.0)
	draw_circle(center + joystick_vector * JOYSTICK_RADIUS, 29.0, Color(0.85, 0.9, 1, 0.48))
	_draw_button(Vector2(size.x * 0.88, size.y * 0.73), "JUMP", "jump")
	_draw_button(Vector2(size.x * 0.76, size.y * 0.88), "CROUCH", "crouch")
	_draw_button(Vector2(size.x * 0.88, size.y * 0.49), "FIRE", "fire")
	for slot in range(4):
		var key := "weapon%d" % (slot + 1)
		var weapon_center := Vector2(size.x * (0.59 + slot * 0.095), size.y * 0.91)
		_draw_button(weapon_center, str(slot + 1), key)

func _draw_button(center: Vector2, label: String, key: String) -> void:
	var active := held_buttons.has(key)
	var radius := WEAPON_BUTTON_RADIUS if key.begins_with("weapon") else (48.0 if key != "crouch" else 43.0)
	var fill := Color(0.18, 0.48, 0.72, 0.78) if active else Color(0.08, 0.10, 0.13, 0.48)
	draw_circle(center, radius, fill)
	draw_arc(center, radius, 0.0, TAU, 32, Color(1, 1, 1, 0.72), 2.0)
	var font := ThemeDB.fallback_font
	var font_size := 14 if not key.begins_with("weapon") else 18
	var text_width := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	draw_string(font, center + Vector2(-text_width * 0.5, font_size * 0.35), label, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color.WHITE)
