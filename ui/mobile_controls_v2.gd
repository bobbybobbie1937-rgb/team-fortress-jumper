extends Control

const JOYSTICK_RADIUS := 78.0
const DEAD_ZONE := 0.12
const SETTINGS_BUTTON := Vector2(0.90, 0.12)
const SETTINGS_SLIDER_Y := 0.46
const QUALITY_ROW_Y := 0.68
const QUALITY_LEVELS := ["very_low", "low", "medium", "high"]
const QUALITY_LABELS := ["VERY LOW", "LOW", "MEDIUM", "HIGH"]
const BUTTON_RADIUS := 43.0
const WEAPON_RADIUS := 22.0
const WEAPON_START_X := 0.47
const WEAPON_GAP := 0.075
const WEAPON_Y := 0.91

var touch_sensitivity := 2.5
var settings_open := false
var quality_level := "medium"
var settings_touch_id := -1
var held_buttons: Dictionary = {}

var joystick_touch_id := -1
var look_touch_id := -1
var joystick_origin := Vector2.ZERO
var joystick_vector := Vector2.ZERO
var _logged_first_touch := false
var _logged_first_look := false

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	position = Vector2.ZERO
	size = get_viewport_rect().size
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = true
	get_viewport().size_changed.connect(_sync_viewport_size)
	_log_debug("READY | viewport=%s | control_size=%s" % [get_viewport_rect().size, size])
	var config := ConfigFile.new()
	if config.load("user://mobile_settings.cfg") == OK:
		quality_level = str(config.get_value("graphics", "quality", "medium"))
	if not QUALITY_LEVELS.has(quality_level):
		quality_level = "medium"
	_apply_quality()
	queue_redraw()

func _sync_viewport_size() -> void:
	position = Vector2.ZERO
	size = get_viewport_rect().size
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	queue_redraw()
	_log_debug("RESIZED | viewport=%s | control_size=%s" % [get_viewport_rect().size, size])

func _process(_delta: float) -> void:
	var player := Player.local
	if player != null:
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
		if event.index == joystick_touch_id:
			_update_joystick(event.position)
			get_viewport().set_input_as_handled()
		elif event.index == look_touch_id:
			var player := Player.local
			if player != null:
				player.view_pivot.rotate_from_touch(event.relative * touch_sensitivity)
			if not _logged_first_look:
				_log_debug("FIRST_LOOK_DRAG | relative=%s | player_ready=%s" % [event.relative, player != null])
				_logged_first_look = true
			get_viewport().set_input_as_handled()
		elif event.index == settings_touch_id:
			_update_sensitivity(event.position)
			get_viewport().set_input_as_handled()

func _begin_touch(index: int, pos: Vector2) -> void:
	var viewport_size := get_viewport_rect().size
	if settings_open:
		if pos.distance_to(_point(SETTINGS_BUTTON, viewport_size)) < 48.0:
			settings_open = false
		elif _settings_slider_hit(pos, viewport_size):
			settings_touch_id = index
			_update_sensitivity(pos)
		else:
			var selected_quality := _quality_at(pos, viewport_size)
			if selected_quality != "":
				_set_quality(selected_quality)
		get_viewport().set_input_as_handled()
		return

	if pos.distance_to(_point(SETTINGS_BUTTON, viewport_size)) < 46.0:
		settings_open = true
		get_viewport().set_input_as_handled()
		return

	if pos.x < viewport_size.x * 0.45 and joystick_touch_id == -1:
		joystick_touch_id = index
		joystick_origin = pos
		_update_joystick(pos)
		_log_debug("JOYSTICK_TOUCH_START | id=%d | pos=%s" % [index, pos])
		get_viewport().set_input_as_handled()
		return

	var button := _button_at(pos, viewport_size)
	if button != "":
		held_buttons[button] = index
		if button.begins_with("weapon"):
			_select_weapon(button)
		get_viewport().set_input_as_handled()
		return

	if pos.x >= viewport_size.x * 0.45 and look_touch_id == -1:
		look_touch_id = index
		if not _logged_first_touch:
			_log_debug("LOOK_TOUCH_START | id=%d | pos=%s" % [index, pos])
			_logged_first_touch = true
		get_viewport().set_input_as_handled()

func _end_touch(index: int) -> void:
	if index == joystick_touch_id:
		joystick_touch_id = -1
		joystick_vector = Vector2.ZERO
		var player := Player.local
		if player != null:
			player.input.mobile_movement = Vector2.ZERO
		_log_debug("JOYSTICK_TOUCH_END | id=%d" % index)
	if index == look_touch_id:
		look_touch_id = -1
		_log_debug("LOOK_TOUCH_END | id=%d" % index)
	if index == settings_touch_id:
		settings_touch_id = -1
	for button in held_buttons.keys():
		if held_buttons[button] == index:
			held_buttons.erase(button)

func _update_joystick(pos: Vector2) -> void:
	var offset := pos - joystick_origin
	joystick_vector = (offset / JOYSTICK_RADIUS).limit_length(1.0)
	if joystick_vector.length() < DEAD_ZONE:
		joystick_vector = Vector2.ZERO

func _log_debug(message: String) -> void:
	var file := FileAccess.open("user://mobile_debug.log", FileAccess.READ_WRITE)
	if file == null:
		file = FileAccess.open("user://mobile_debug.log", FileAccess.WRITE)
	if file == null:
		return
	file.seek_end()
	file.store_line("[%d] %s" % [Time.get_ticks_msec(), message])
	file.close()

func _point(normalized: Vector2, viewport_size: Vector2) -> Vector2:
	return Vector2(viewport_size.x * normalized.x, viewport_size.y * normalized.y)

func _button_at(pos: Vector2, viewport_size: Vector2) -> String:
	if pos.distance_to(_point(Vector2(0.88, 0.73), viewport_size)) < 48.0:
		return "jump"
	if pos.distance_to(_point(Vector2(0.76, 0.88), viewport_size)) < 44.0:
		return "crouch"
	if pos.distance_to(_point(Vector2(0.88, 0.49), viewport_size)) < 48.0:
		return "fire"
	for slot in range(4):
		var center := _point(Vector2(WEAPON_START_X + slot * WEAPON_GAP, WEAPON_Y), viewport_size)
		if pos.distance_to(center) < WEAPON_RADIUS + 10.0:
			return "weapon%d" % (slot + 1)
	return ""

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

func _settings_slider_hit(pos: Vector2, viewport_size: Vector2) -> bool:
	return absf(pos.y - viewport_size.y * SETTINGS_SLIDER_Y) < 65.0 and pos.x > viewport_size.x * 0.28 and pos.x < viewport_size.x * 0.72

func _update_sensitivity(pos: Vector2) -> void:
	var viewport_size := get_viewport_rect().size
	var amount := clampf((pos.x / viewport_size.x - 0.30) / 0.40, 0.0, 1.0)
	touch_sensitivity = lerpf(0.5, 5.0, amount)

func _quality_rect(index: int, viewport_size: Vector2) -> Rect2:
	var button_width := viewport_size.x * 0.17
	var gap := viewport_size.x * 0.015
	var total_width := button_width * 4.0 + gap * 3.0
	var start_x := (viewport_size.x - total_width) * 0.5
	return Rect2(Vector2(start_x + index * (button_width + gap), viewport_size.y * (QUALITY_ROW_Y - 0.045)), Vector2(button_width, viewport_size.y * 0.09))

func _quality_at(pos: Vector2, viewport_size: Vector2) -> String:
	for i in range(QUALITY_LEVELS.size()):
		if _quality_rect(i, viewport_size).has_point(pos):
			return QUALITY_LEVELS[i]
	return ""

func _set_quality(level: String) -> void:
	if not QUALITY_LEVELS.has(level):
		return
	quality_level = level
	_apply_quality()
	var config := ConfigFile.new()
	config.set_value("graphics", "quality", quality_level)
	config.save("user://mobile_settings.cfg")

func _apply_quality() -> void:
	var viewport := get_viewport()
	viewport.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
	match quality_level:
		"very_low":
			viewport.scaling_3d_scale = 0.55
			viewport.msaa_3d = Viewport.MSAA_DISABLED
			Engine.max_fps = 30
		"low":
			viewport.scaling_3d_scale = 0.70
			viewport.msaa_3d = Viewport.MSAA_DISABLED
			Engine.max_fps = 45
		"medium":
			viewport.scaling_3d_scale = 0.85
			viewport.msaa_3d = Viewport.MSAA_2X
			Engine.max_fps = 60
		"high":
			viewport.scaling_3d_scale = 1.0
			viewport.msaa_3d = Viewport.MSAA_4X
			Engine.max_fps = 60

func _draw() -> void:
	var viewport_size := get_viewport_rect().size
	var base := joystick_origin if joystick_touch_id != -1 else Vector2(viewport_size.x * 0.16, viewport_size.y * 0.78)
	draw_circle(base, JOYSTICK_RADIUS, Color(0.035, 0.055, 0.085, 0.42))
	draw_arc(base, JOYSTICK_RADIUS, 0.0, TAU, 56, Color(0.75, 0.86, 1.0, 0.78), 2.5)
	draw_circle(base + joystick_vector * JOYSTICK_RADIUS, 30.0, Color(0.22, 0.62, 0.95, 0.78))
	draw_arc(base + joystick_vector * JOYSTICK_RADIUS, 30.0, 0.0, TAU, 40, Color(1, 1, 1, 0.85), 2.0)
	_draw_button(_point(Vector2(0.88, 0.73), viewport_size), "JUMP", "jump")
	_draw_button(_point(Vector2(0.76, 0.88), viewport_size), "CROUCH", "crouch")
	_draw_button(_point(Vector2(0.88, 0.49), viewport_size), "FIRE", "fire")
	for slot in range(4):
		_draw_button(_point(Vector2(WEAPON_START_X + slot * WEAPON_GAP, WEAPON_Y), viewport_size), str(slot + 1), "weapon%d" % (slot + 1))
	_draw_button(_point(SETTINGS_BUTTON, viewport_size), "MENU", "menu")
	if settings_open:
		_draw_settings(viewport_size)

func _draw_button(center: Vector2, label: String, key: String) -> void:
	var active := held_buttons.has(key)
	var radius := WEAPON_RADIUS if key.begins_with("weapon") else (44.0 if key == "crouch" else BUTTON_RADIUS)
	if key == "menu":
		radius = 40.0
	var fill := Color(0.18, 0.48, 0.72, 0.82) if active else Color(0.08, 0.10, 0.13, 0.55)
	draw_circle(center, radius, fill)
	draw_arc(center, radius, 0.0, TAU, 32, Color(1, 1, 1, 0.78), 2.0)
	var font := ThemeDB.fallback_font
	var font_size := 14 if not key.begins_with("weapon") else 17
	var text_width := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	draw_string(font, center + Vector2(-text_width * 0.5, font_size * 0.35), label, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color.WHITE)

func _draw_settings(viewport_size: Vector2) -> void:
	var panel := Rect2(viewport_size * Vector2(0.12, 0.24), viewport_size * Vector2(0.76, 0.52))
	draw_rect(panel, Color(0.035, 0.045, 0.065, 0.96), true)
	draw_rect(panel, Color(0.85, 0.9, 1.0, 0.85), false, 2.0)
	var font := ThemeDB.fallback_font
	draw_string(font, Vector2(viewport_size.x * 0.20, viewport_size.y * 0.34), "GAME SETTINGS", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color.WHITE)
	draw_string(font, Vector2(viewport_size.x * 0.20, viewport_size.y * 0.41), "Camera sensitivity: %.1fx" % touch_sensitivity, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color.WHITE)
	var left := viewport_size.x * 0.30
	var right := viewport_size.x * 0.70
	var y := viewport_size.y * SETTINGS_SLIDER_Y
	draw_line(Vector2(left, y), Vector2(right, y), Color(0.7, 0.75, 0.85, 0.9), 7.0)
	var knob_x := lerpf(left, right, (touch_sensitivity - 0.5) / 4.5)
	draw_circle(Vector2(knob_x, y), 13.0, Color(0.25, 0.72, 1.0, 1.0))
	draw_string(font, Vector2(left, y + 34.0), "SLOW", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color.WHITE)
	draw_string(font, Vector2(right - 40.0, y + 34.0), "FAST", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color.WHITE)
	draw_string(font, Vector2(viewport_size.x * 0.20, viewport_size.y * 0.60), "GAME QUALITY: " + quality_level.to_upper().replace("_", " "), HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color.WHITE)
	for i in range(QUALITY_LEVELS.size()):
		var rect := _quality_rect(i, viewport_size)
		var selected := quality_level == QUALITY_LEVELS[i]
		draw_rect(rect, Color(0.16, 0.48, 0.72, 0.95) if selected else Color(0.12, 0.15, 0.20, 0.95), true)
		draw_rect(rect, Color(0.85, 0.9, 1.0, 0.75), false, 1.5)
		var label := QUALITY_LABELS[i]
		var label_size := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
		draw_string(font, Vector2(rect.position.x + (rect.size.x - label_size) * 0.5, rect.position.y + rect.size.y * 0.58), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color.WHITE)
