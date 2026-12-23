extends Control

const JOYSTICK_RADIUS := 76.0
const LOOK_SENSITIVITY := 1.0

var joystick_finger := -1
var look_finger := -1
var joystick_origin := Vector2.ZERO
var joystick_vector := Vector2.ZERO
var held_buttons: Dictionary = {}
var switch_cooldown := 0.0

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	z_index = 100
	queue_redraw()

func _process(delta: float) -> void:
	switch_cooldown = maxf(0.0, switch_cooldown - delta)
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
		elif event.index == look_finger:
			var player := Player.local
			if player:
				player.view_pivot.rotate_from_touch(event.relative * LOOK_SENSITIVITY)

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
		if button == "switch" and switch_cooldown <= 0.0:
			var player := Player.local
			if player:
				var manager := player.weapon_manager
				if manager.held_weapon == manager.primary_weapon:
					manager.switch_to_by_path.rpc(manager.secondary_weapon.get_path())
				elif manager.held_weapon == manager.secondary_weapon:
					manager.switch_to_by_path.rpc(manager.melee_weapon.get_path())
				else:
					manager.switch_to_by_path.rpc(manager.primary_weapon.get_path())
				switch_cooldown = 0.35
		get_viewport().set_input_as_handled()
		return

	if pos.x >= size.x * 0.43 and look_finger == -1:
		look_finger = index
		get_viewport().set_input_as_handled()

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
	if pos.distance_to(Vector2(size.x * 0.72, size.y * 0.59)) < 42.0:
		return "switch"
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
	_draw_button(Vector2(size.x * 0.72, size.y * 0.59), "SWAP", "switch")

func _draw_button(center: Vector2, label: String, key: String) -> void:
	var active := held_buttons.has(key)
	var fill := Color(0.18, 0.48, 0.72, 0.72) if active else Color(0.08, 0.10, 0.13, 0.42)
	var radius := 48.0 if key != "crouch" and key != "switch" else 42.0
	draw_circle(center, radius, fill)
	draw_arc(center, radius, 0.0, TAU, 32, Color(1, 1, 1, 0.72), 2.0)
	var font := ThemeDB.fallback_font
	var font_size := 14
	draw_string(font, center + Vector2(-font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x * 0.5, 5.0), label, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color.WHITE)
