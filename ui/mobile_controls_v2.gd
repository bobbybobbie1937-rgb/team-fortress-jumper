extends Control

# Keep the proven Build #30 touch foundation intact.
const JOYSTICK_RADIUS := 78.0
const DEAD_ZONE := 0.12
const SETTINGS_BUTTON := Vector2(0.90, 0.12)
const MAIN_MENU_SCENE := "res://ui/MainMenu.tscn"
const NOCLIP_BUTTON := Vector2(0.75, 0.50)
const BOT_BUTTON := Vector2(0.75, 0.65)
const CAM_BUTTON := Vector2(0.75, 0.35)
const MAP_F2_BUTTON := Vector2(0.10, 0.16)
const MAP_CTRL_F2_BUTTON := Vector2(0.10, 0.27)
const MAP_SHIFT_F2_BUTTON := Vector2(0.10, 0.38)
const SETTINGS_SLIDER_Y := 0.52
const BUTTON_RADIUS := 43.0
const WEAPON_RADIUS := 22.0
const WEAPON_START_X := 0.47
const WEAPON_GAP := 0.075
const WEAPON_Y := 0.91

var touch_sensitivity := 2.5
var settings_open := false
var settings_touch_id := -1
var held_buttons: Dictionary = {}

var joystick_touch_id := -1
var look_touch_id := -1
var joystick_origin := Vector2.ZERO
var joystick_vector := Vector2.ZERO
var _logged_first_touch := false
var _logged_first_look := false

func _ready() -> void:
	var saved_settings := ConfigFile.new()
	if saved_settings.load("user://mobile_settings.cfg") == OK:
		touch_sensitivity = clampf(float(saved_settings.get_value("touch", "sensitivity", touch_sensitivity)), 0.5, 5.0)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	position = Vector2.ZERO
	size = get_viewport_rect().size
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = true
	get_viewport().size_changed.connect(_sync_viewport_size)
	_log_debug("READY | viewport=%s | control_size=%s" % [get_viewport_rect().size, size])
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
		if _main_menu_button_rect(viewport_size).has_point(pos):
			settings_open = false
			get_viewport().set_input_as_handled()
			_log_debug("RETURN_TO_MAIN_MENU")
			get_tree().change_scene_to_file(MAIN_MENU_SCENE)
			return
		if pos.distance_to(_point(SETTINGS_BUTTON, viewport_size)) < 48.0:
			settings_open = false
		elif _settings_slider_hit(pos, viewport_size):
			settings_touch_id = index
			_update_sensitivity(pos)
		get_viewport().set_input_as_handled()
		return

	var map_button := _map_button_at(pos, viewport_size)
	if map_button != "":
		_change_map(map_button)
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
		if button == "noclip":
			_toggle_noclip()
		elif button == "bot":
			_spawn_fake_player()
		elif button == "cam":
			_cycle_camera_mode()
		else:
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
		_save_settings()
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
	if pos.distance_to(_point(Vector2(0.76, 0.88), viewport_size)) < 48.0:
		return "crouch"
	if pos.distance_to(_point(Vector2(0.88, 0.49), viewport_size)) < 48.0:
		return "fire"
	if pos.distance_to(_point(CAM_BUTTON, viewport_size)) < 38.0:
		return "cam"
	if pos.distance_to(_point(NOCLIP_BUTTON, viewport_size)) < 38.0:
		return "noclip"
	if pos.distance_to(_point(BOT_BUTTON, viewport_size)) < 38.0:
		return "bot"
	for slot in range(4):
		var center := _point(Vector2(WEAPON_START_X + slot * WEAPON_GAP, WEAPON_Y), viewport_size)
		if pos.distance_to(center) < WEAPON_RADIUS + 10.0:
			return "weapon%d" % (slot + 1)
	return ""

func _map_button_at(pos: Vector2, viewport_size: Vector2) -> String:
	if pos.distance_to(_point(MAP_F2_BUTTON, viewport_size)) < 37.0:
		return "f2"
	if pos.distance_to(_point(MAP_CTRL_F2_BUTTON, viewport_size)) < 37.0:
		return "ctrl_f2"
	if pos.distance_to(_point(MAP_SHIFT_F2_BUTTON, viewport_size)) < 37.0:
		return "shift_f2"
	return ""

func _change_map(map_button: String) -> void:
	var game := get_tree().current_scene
	if game == null or not game.has_method("set"):
		_log_debug("MAP_CHANGE_FAILED | game scene unavailable")
		return
	var map_path := "res://maps/ItemTest.tscn"
	match map_button:
		"ctrl_f2":
			map_path = "res://maps/KOTHHarvestFinal.tscn"
		"shift_f2":
			map_path = "res://maps/PLMinepit.tscn"
	if not ResourceLoader.exists(map_path):
		_log_debug("MAP_CHANGE_FAILED | missing map=%s" % map_path)
		return
	var map_resource := load(map_path)
	game.set("map_scene", map_resource)
	_log_debug("MAP_CHANGED | shortcut=%s | map=%s" % [map_button, map_path])

func _toggle_noclip() -> void:
	var player := Player.local
	if player == null:
		return
	player.noclip_enabled = not player.noclip_enabled
	_log_debug("NOCLIP_TOGGLE | enabled=%s" % player.noclip_enabled)

func _spawn_fake_player() -> void:
	var game := get_tree().current_scene
	if game == null or not multiplayer.is_server():
		_log_debug("BOT_SPAWN_BLOCKED | current scene is not server")
		return
	if not game.has_method("spawn_player"):
		_log_debug("BOT_SPAWN_FAILED | spawn_player method not found")
		return
	game.spawn_player.rpc(0)
	_log_debug("BOT_SPAWN_REQUESTED")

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

func _save_settings() -> void:
	var config := ConfigFile.new()
	config.set_value("touch", "sensitivity", touch_sensitivity)
	var error := config.save("user://mobile_settings.cfg")
	if error != OK:
		_log_debug("SETTINGS_SAVE_FAILED | error=%d" % error)
	else:
		_log_debug("SETTINGS_SAVED | sensitivity=%.2f" % touch_sensitivity)

func _cycle_camera_mode() -> void:
	var game := get_tree().current_scene
	if game == null:
		return
	var debugger := game.get_node_or_null("PlayerDebugger")
	if debugger == null:
		_log_debug("CAMERA_MODE_FAILED | PlayerDebugger not found")
		return
	var mode_count := 4
	debugger.view_mode = (int(debugger.view_mode) + 1) % mode_count
	_log_debug("CAMERA_MODE_CHANGED | mode=%d" % int(debugger.view_mode))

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
	_draw_button(_point(CAM_BUTTON, viewport_size), "CAM", "cam")
	_draw_button(_point(MAP_F2_BUTTON, viewport_size), "F2", "map_f2")
	_draw_button(_point(MAP_CTRL_F2_BUTTON, viewport_size), "CTRL+F2", "map_ctrl_f2")
	_draw_button(_point(MAP_SHIFT_F2_BUTTON, viewport_size), "SHIFT+F2", "map_shift_f2")
	_draw_button(_point(NOCLIP_BUTTON, viewport_size), "N", "noclip")
	_draw_button(_point(BOT_BUTTON, viewport_size), "BOT", "bot")
	for slot in range(4):
		_draw_button(_point(Vector2(WEAPON_START_X + slot * WEAPON_GAP, WEAPON_Y), viewport_size), str(slot + 1), "weapon%d" % (slot + 1))
	_draw_button(_point(SETTINGS_BUTTON, viewport_size), "MENU", "menu")
	if settings_open:
		_draw_settings(viewport_size)

func _draw_button(center: Vector2, label: String, key: String) -> void:
	var active := held_buttons.has(key)
	if key == "noclip":
		var player := Player.local
		active = player != null and player.noclip_enabled
	var radius := WEAPON_RADIUS if key.begins_with("weapon") else (30.0 if key in ["map_f2", "map_ctrl_f2", "map_shift_f2"] else (34.0 if key in ["noclip", "bot", "cam"] else (44.0 if key == "crouch" else BUTTON_RADIUS)))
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
	var panel := Rect2(viewport_size * Vector2(0.12, 0.28), viewport_size * Vector2(0.76, 0.44))
	draw_rect(panel, Color(0.035, 0.045, 0.065, 0.96), true)
	draw_rect(panel, Color(0.85, 0.9, 1.0, 0.85), false, 2.0)
	var font := ThemeDB.fallback_font
	draw_string(font, Vector2(viewport_size.x * 0.20, viewport_size.y * 0.39), "TOUCH SETTINGS", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color.WHITE)
	draw_string(font, Vector2(viewport_size.x * 0.20, viewport_size.y * 0.47), "Camera sensitivity: %.1fx" % touch_sensitivity, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color.WHITE)
	var left := viewport_size.x * 0.30
	var right := viewport_size.x * 0.70
	var y := viewport_size.y * SETTINGS_SLIDER_Y
	draw_line(Vector2(left, y), Vector2(right, y), Color(0.7, 0.75, 0.85, 0.9), 7.0)
	var knob_x := lerpf(left, right, (touch_sensitivity - 0.5) / 4.5)
	draw_circle(Vector2(knob_x, y), 13.0, Color(0.25, 0.72, 1.0, 1.0))
	draw_string(font, Vector2(left, y + 34.0), "SLOW", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color.WHITE)
	draw_string(font, Vector2(right - 40.0, y + 34.0), "FAST", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color.WHITE)
	var menu_button := _main_menu_button_rect(viewport_size)
	draw_rect(menu_button, Color(0.62, 0.22, 0.18, 0.96), true)
	draw_rect(menu_button, Color(0.92, 0.88, 0.78, 0.9), false, 1.5)
	var label := "MAIN MENU"
	var label_size := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
	draw_string(font, menu_button.position + Vector2((menu_button.size.x - label_size) * 0.5, menu_button.size.y * 0.68), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color.WHITE)

func _main_menu_button_rect(viewport_size: Vector2) -> Rect2:
	return Rect2(Vector2(viewport_size.x * 0.32, viewport_size.y * 0.62), Vector2(viewport_size.x * 0.36, viewport_size.y * 0.065))
