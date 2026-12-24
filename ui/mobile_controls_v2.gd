extends Control

# Keep the proven Build #30 touch foundation intact.
const JOYSTICK_RADIUS := 78.0
const DEAD_ZONE := 0.12
const SETTINGS_BUTTON := Vector2(0.90, 0.12)
const MAIN_MENU_SCENE := "res://ui/MainMenu.tscn"
const NOCLIP_BUTTON := Vector2(0.75, 0.50)
const BOT_BUTTON := Vector2(0.75, 0.65)
const CAM_BUTTON := Vector2(0.75, 0.35)
const DEBUG_BUTTON := Vector2(0.80, 0.12)
const SETTINGS_SLIDER_Y := 0.52
const BUTTON_RADIUS := 43.0
const WEAPON_RADIUS := 22.0
const WEAPON_START_X := 0.47
const WEAPON_GAP := 0.075
const WEAPON_Y := 0.91

var touch_sensitivity := 2.5
var settings_open := false
var debug_menu_open := false
var diagnostic_open := false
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
	if diagnostic_open:
		if _diagnostics_close_rect(viewport_size).has_point(pos):
			diagnostic_open = false
			_log_debug("DIAGNOSTIC_SCREEN_CLOSED")
		get_viewport().set_input_as_handled()
		return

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

	if debug_menu_open:
		_debug_menu_hit(pos, viewport_size)
		debug_menu_open = false
		get_viewport().set_input_as_handled()
		return

	if pos.distance_to(_point(SETTINGS_BUTTON, viewport_size)) < 46.0:
		settings_open = true
		get_viewport().set_input_as_handled()
		return

	if pos.distance_to(_point(DEBUG_BUTTON, viewport_size)) < 42.0:
		debug_menu_open = true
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

func _debug_panel_rect(viewport_size: Vector2) -> Rect2:
	return Rect2(Vector2(viewport_size.x * 0.17, viewport_size.y * 0.25), Vector2(viewport_size.x * 0.66, viewport_size.y * 0.50))

func _debug_button_rects(viewport_size: Vector2) -> Dictionary:
	var x := viewport_size.x * 0.19
	var y := viewport_size.y * 0.38
	var w := viewport_size.x * 0.095
	var h := viewport_size.y * 0.10
	var gap := viewport_size.x * 0.012
	return {
		"map1": Rect2(Vector2(x, y), Vector2(w, h)),
		"map2": Rect2(Vector2(x + w + gap, y), Vector2(w, h)),
		"map3": Rect2(Vector2(x + (w + gap) * 2.0, y), Vector2(w, h)),
		"camera": Rect2(Vector2(x + (w + gap) * 3.0, y), Vector2(w * 1.8, h)),
		"noclip": Rect2(Vector2(x + (w + gap) * 3.0 + w * 1.8 + gap, y), Vector2(w * 0.85, h)),
		"bot": Rect2(Vector2(x, y + h + gap), Vector2(w * 1.7, h)),
		"bunny": Rect2(Vector2(x + w * 1.8, y + h + gap), Vector2(w * 2.2, h)),
		"restart": Rect2(Vector2(x + w * 4.1, y + h + gap), Vector2(w, h)),
		"logs": Rect2(Vector2(x, y + (h + gap) * 2.0), Vector2(w * 2.2, h))
	}

func _debug_menu_hit(pos: Vector2, viewport_size: Vector2) -> void:
	var buttons := _debug_button_rects(viewport_size)
	for key in buttons:
		if buttons[key].has_point(pos):
			_debug_menu_action(key)
			return

func _debug_menu_action(action: String) -> void:
	var game := get_tree().current_scene
	var player := Player.local
	match action:
		"map1", "map2", "map3":
			if game == null or not multiplayer.is_server():
				_log_debug("MAP_CHANGE_BLOCKED | not server")
				return
			var paths := {"map1": "res://maps/ItemTest.tscn", "map2": "res://maps/KOTHHarvestFinal.tscn", "map3": "res://maps/PLMinepit.tscn"}
			var map_path: String = paths[action]
			if ResourceLoader.exists(map_path):
				game.set("map_scene", load(map_path))
				_log_debug("MAP_CHANGED | %s" % map_path)
			else:
				_log_debug("MAP_CHANGE_FAILED | missing %s" % map_path)
		"camera":
			_cycle_camera_mode()
		"noclip":
			_toggle_noclip()
		"bot":
			_spawn_fake_player()
		"bunny":
			if player != null:
				player.debug_allow_bunny_hopping = not player.debug_allow_bunny_hopping
				_log_debug("BUNNY_HOPPING | enabled=%s" % player.debug_allow_bunny_hopping)
		"logs":
			diagnostic_open = true
			_log_debug("DIAGNOSTIC_SCREEN_OPENED")
		"restart":
			_log_debug("RESTART_REQUESTED")
			get_tree().reload_current_scene()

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
	_draw_button(_point(NOCLIP_BUTTON, viewport_size), "N", "noclip")
	_draw_button(_point(BOT_BUTTON, viewport_size), "BOT", "bot")
	for slot in range(4):
		_draw_button(_point(Vector2(WEAPON_START_X + slot * WEAPON_GAP, WEAPON_Y), viewport_size), str(slot + 1), "weapon%d" % (slot + 1))
	_draw_button(_point(SETTINGS_BUTTON, viewport_size), "MENU", "menu")
	_draw_button(_point(DEBUG_BUTTON, viewport_size), "DEBUG", "debug")
	if debug_menu_open:
		_draw_debug_menu(viewport_size)
	if settings_open:
		_draw_settings(viewport_size)
	if diagnostic_open:
		_draw_diagnostics(viewport_size)

func _draw_button(center: Vector2, label: String, key: String) -> void:
	var active := held_buttons.has(key)
	if key == "noclip":
		var player := Player.local
		active = player != null and player.noclip_enabled
	var radius := WEAPON_RADIUS if key.begins_with("weapon") else (34.0 if key in ["noclip", "bot", "cam", "debug"] else (44.0 if key == "crouch" else BUTTON_RADIUS))
	if key == "menu":
		radius = 40.0
	var fill := Color(0.18, 0.48, 0.72, 0.82) if active else Color(0.08, 0.10, 0.13, 0.55)
	draw_circle(center, radius, fill)
	draw_arc(center, radius, 0.0, TAU, 32, Color(1, 1, 1, 0.78), 2.0)
	var font := ThemeDB.fallback_font
	var font_size := 14 if not key.begins_with("weapon") else 17
	var text_width := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	draw_string(font, center + Vector2(-text_width * 0.5, font_size * 0.35), label, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color.WHITE)

func _draw_debug_menu(viewport_size: Vector2) -> void:
	var panel := _debug_panel_rect(viewport_size)
	draw_rect(panel, Color(0.30, 0.30, 0.30, 1.0), true)
	draw_rect(panel, Color.BLACK, false, 3.0)
	var font := ThemeDB.fallback_font
	draw_string(font, panel.position + Vector2(18.0, 32.0), "DEBUG MENU", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color.WHITE)
	var player := Player.local
	var noclip_state := "OFF"
	var bunny_state := "OFF"
	if player != null:
		noclip_state = "ON" if player.noclip_enabled else "OFF"
		bunny_state = "ON" if player.debug_allow_bunny_hopping else "OFF"
	var camera_state := "UNAVAILABLE"
	var game := get_tree().current_scene
	if game != null:
		var debugger := game.get_node_or_null("PlayerDebugger")
		if debugger != null:
			var camera_names := ["FIRST PERSON", "THIRD PERSON", "FRONT", "TOP DOWN"]
			var camera_index := clampi(int(debugger.view_mode), 0, camera_names.size() - 1)
			camera_state = camera_names[camera_index]
	var status_text := "NOCLIP: %s     BUNNY HOP: %s     CAMERA: %s" % [noclip_state, bunny_state, camera_state]
	draw_string(font, panel.position + Vector2(18.0, 61.0), status_text, HORIZONTAL_ALIGNMENT_LEFT, panel.size.x - 36.0, 14, Color(0.88, 0.91, 0.95, 1.0))
	var labels := {"map1":"MAP 1", "map2":"MAP 2", "map3":"MAP 3", "camera":"CHANGE CAMERA MODE", "noclip":"NOCLIP", "bot":"SPAWN DUMMY", "bunny":"TOGGLE BUNNY HOPPING", "restart":"RESTART", "logs":"SHOW LOG"}
	var buttons := _debug_button_rects(viewport_size)
	for key in buttons:
		var rect: Rect2 = buttons[key]
		draw_rect(rect, Color(0.12, 0.12, 0.12, 1.0), true)
		draw_rect(rect, Color.BLACK, false, 2.0)
		var label: String = labels[key]
		var font_size := 13
		var text_width := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
		draw_string(font, rect.position + Vector2(maxf(5.0, (rect.size.x - text_width) * 0.5), rect.size.y * 0.62), label, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color.WHITE)


func _diagnostics_panel_rect(viewport_size: Vector2) -> Rect2:
	return Rect2(viewport_size * Vector2(0.05, 0.08), viewport_size * Vector2(0.90, 0.84))

func _diagnostics_close_rect(viewport_size: Vector2) -> Rect2:
	var panel := _diagnostics_panel_rect(viewport_size)
	return Rect2(Vector2(panel.end.x - 58.0, panel.position.y + 12.0), Vector2(42.0, 42.0))

func _draw_diagnostics(viewport_size: Vector2) -> void:
	var panel := _diagnostics_panel_rect(viewport_size)
	draw_rect(panel, Color(0.025, 0.035, 0.05, 0.98), true)
	draw_rect(panel, Color(0.75, 0.85, 0.95, 0.95), false, 2.0)
	var font := ThemeDB.fallback_font
	draw_string(font, panel.position + Vector2(18.0, 34.0), "ANDROID DIAGNOSTICS", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color.WHITE)
	var close_rect := _diagnostics_close_rect(viewport_size)
	draw_rect(close_rect, Color(0.58, 0.16, 0.16, 0.98), true)
	draw_rect(close_rect, Color(1.0, 0.88, 0.88, 0.95), false, 1.5)
	draw_line(close_rect.position + Vector2(11.0, 9.0), close_rect.position + close_rect.size - Vector2(11.0, 9.0), Color.WHITE, 3.0)
	draw_line(Vector2(close_rect.end.x - 11.0, close_rect.position.y + 9.0), Vector2(close_rect.position.x + 11.0, close_rect.end.y - 9.0), Color.WHITE, 3.0)
	var log_text := "No diagnostic log found yet."
	var file := FileAccess.open("user://mobile_debug.log", FileAccess.READ)
	if file != null:
		var full_log := file.get_as_text()
		file.close()
		var marker := full_log.rfind("ANDROID_HEAD_TEXTURE")
		if marker >= 0:
			var message_end := full_log.find("[", marker)
			if message_end < 0:
				message_end = full_log.length()
			log_text = "SOLDIER HEAD RESULT:\\n" + full_log.substr(marker, message_end - marker).strip_edges()
		else:
			log_text = "No ANDROID_HEAD_TEXTURE result found.\\n\\nLATEST LOG:\\n" + full_log.right(700)
	var text_rect := Rect2(panel.position + Vector2(18.0, 58.0), Vector2(panel.size.x - 36.0, panel.size.y - 78.0))
	draw_multiline_string(font, text_rect.position, log_text, HORIZONTAL_ALIGNMENT_LEFT, text_rect.size.x, 18, 4, Color(0.78, 0.96, 0.82, 1.0))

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
