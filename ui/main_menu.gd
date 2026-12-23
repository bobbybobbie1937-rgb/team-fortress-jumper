extends Control

const GAME_SCENE := "res://maps/MPGame.tscn"
const SETTINGS_PATH := "user://mobile_settings.cfg"

var page := "main"
var touch_sensitivity := 2.5
var slider_dragging := false
var last_touch_position := Vector2(-10000, -10000)
var last_touch_time_msec := -10000

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_load_settings()
	get_viewport().size_changed.connect(queue_redraw)
	queue_redraw()

func _load_settings() -> void:
	var config := ConfigFile.new()
	if config.load(SETTINGS_PATH) == OK:
		touch_sensitivity = clampf(float(config.get_value("touch", "sensitivity", 2.5)), 0.5, 5.0)

func _save_settings() -> void:
	var config := ConfigFile.new()
	config.set_value("touch", "sensitivity", touch_sensitivity)
	config.save(SETTINGS_PATH)

func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed:
			last_touch_position = event.position
			last_touch_time_msec = Time.get_ticks_msec()
			_handle_press(event.position)
			slider_dragging = page == "settings" and _slider_rect().has_point(event.position)
		else:
			slider_dragging = false
		# Consume touch events so they cannot trigger a second UI action.
		get_viewport().set_input_as_handled()
	elif event is InputEventScreenDrag and slider_dragging:
		_update_slider(event.position)
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		# Android may synthesize a mouse click for the same touchscreen tap.
		# Ignore that duplicate, especially after BACK has returned to the main page.
		var same_touch: bool = event.position.distance_to(last_touch_position) < 32.0
		var recent_touch: bool = Time.get_ticks_msec() - last_touch_time_msec < 1000
		# On Android, ignore mouse emulation briefly after ANY touchscreen tap.
		# Screen and mouse coordinates can differ after a page transition.
		if not recent_touch:
			_handle_press(event.position)
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion and slider_dragging:
		_update_slider(event.position)
		get_viewport().set_input_as_handled()
	elif event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		if page != "main":
			page = "main"
			queue_redraw()
			get_viewport().set_input_as_handled()

func _handle_press(pos: Vector2) -> void:
	if page == "main":
		for i in range(5):
			if _main_button_rect(i).has_point(pos):
				match i:
					0:
						get_tree().change_scene_to_file(GAME_SCENE)
					1:
						page = "settings"
					2:
						page = "controls"
					3:
						page = "credits"
					4:
						get_tree().quit()
				queue_redraw()
				return
	else:
		if _back_button_rect().has_point(pos):
			page = "main"
			queue_redraw()
			return
		if page == "settings" and _slider_rect().has_point(pos):
			_update_slider(pos)

func _update_slider(pos: Vector2) -> void:
	var rect := _slider_rect()
	touch_sensitivity = lerpf(0.5, 5.0, clampf((pos.x - rect.position.x) / rect.size.x, 0.0, 1.0))
	_save_settings()
	queue_redraw()

func _main_button_rect(index: int) -> Rect2:
	var s := get_viewport_rect().size
	var h := maxf(36.0, s.y * 0.085)
	var step := maxf(44.0, s.y * 0.115)
	return Rect2(Vector2(s.x * 0.075, s.y * 0.355 + index * step), Vector2(s.x * 0.34, h))

func _back_button_rect() -> Rect2:
	var s := get_viewport_rect().size
	return Rect2(Vector2(s.x * 0.075, s.y * 0.88), Vector2(s.x * 0.22, maxf(38.0, s.y * 0.09)))

func _slider_rect() -> Rect2:
	var s := get_viewport_rect().size
	return Rect2(Vector2(s.x * 0.57, s.y * 0.53), Vector2(s.x * 0.29, maxf(24.0, s.y * 0.07)))

func _draw() -> void:
	var s := get_viewport_rect().size
	_draw_background(s)
	_draw_title(s)
	if page == "main":
		_draw_main_menu(s)
	else:
		_draw_subpage(s)

func _draw_background(s: Vector2) -> void:
	var sky_colors := [Color("#182735"), Color("#263744"), Color("#45505a"), Color("#77766c")]
	for i in range(4):
		draw_rect(Rect2(0, s.y * i / 4.0, s.x, s.y / 4.0 + 1.0), sky_colors[i], true)
	# Distant industrial skyline.
	var ground_y := s.y * 0.76
	draw_colored_polygon(PackedVector2Array([
		Vector2(0, ground_y), Vector2(s.x * 0.42, ground_y),
		Vector2(s.x * 0.48, s.y * 0.48), Vector2(s.x * 0.55, s.y * 0.48),
		Vector2(s.x * 0.59, s.y * 0.57), Vector2(s.x * 0.66, s.y * 0.57),
		Vector2(s.x * 0.71, s.y * 0.42), Vector2(s.x * 0.78, s.y * 0.42),
		Vector2(s.x * 0.82, ground_y), Vector2(s.x, ground_y)
	]), Color("#303b40"))
	draw_rect(Rect2(Vector2(s.x * 0.53, s.y * 0.30), Vector2(s.x * 0.035, s.y * 0.19)), Color("#202c34"), true)
	draw_rect(Rect2(Vector2(s.x * 0.73, s.y * 0.24), Vector2(s.x * 0.025, s.y * 0.18)), Color("#202c34"), true)
	# Chimneys and smoke.
	draw_rect(Rect2(Vector2(s.x * 0.61, s.y * 0.37), Vector2(s.x * 0.025, s.y * 0.20)), Color("#202c34"), true)
	draw_circle(Vector2(s.x * 0.63, s.y * 0.30), s.y * 0.025, Color("#9a9a8d", 0.16))
	draw_circle(Vector2(s.x * 0.65, s.y * 0.27), s.y * 0.035, Color("#9a9a8d", 0.12))
	# Foreground yard.
	draw_rect(Rect2(Vector2(0, ground_y), Vector2(s.x, s.y - ground_y)), Color("#252d30"), true)
	draw_line(Vector2(0, ground_y), Vector2(s.x, ground_y), Color("#b3a17a", 0.7), 2.0)
	for i in range(9):
		var x := s.x * (0.48 + i * 0.065)
		draw_line(Vector2(x, ground_y + 5.0), Vector2(x - s.x * 0.06, s.y), Color("#647078", 0.24), 1.0)
	# Caution stripe panel.
	draw_rect(Rect2(Vector2(s.x * 0.48, s.y * 0.91), Vector2(s.x * 0.52, s.y * 0.025)), Color("#b18a45", 0.8), true)
	for i in range(18):
		var x := s.x * 0.49 + i * s.x * 0.03
		draw_line(Vector2(x, s.y * 0.91), Vector2(x + s.y * 0.025, s.y * 0.935), Color("#242a2c"), 3.0)
	# Dark vignette panels keep the menu readable.
	draw_rect(Rect2(Vector2.ZERO, Vector2(s.x * 0.48, s.y)), Color("#101820", 0.42), true)
	draw_rect(Rect2(Vector2(s.x * 0.45, 0), Vector2(s.x * 0.55, s.y)), Color("#101820", 0.12), true)
	_draw_soldier_silhouette(s)

func _draw_soldier_silhouette(s: Vector2) -> void:
	var center := Vector2(s.x * 0.77, s.y * 0.64)
	var dark := Color("#171d20")
	# A simple original, graphic soldier silhouette rather than borrowed character art.
	draw_circle(center + Vector2(0, -s.y * 0.25), s.y * 0.075, dark)
	draw_rect(Rect2(center + Vector2(-s.x * 0.055, -s.y * 0.19), Vector2(s.x * 0.11, s.y * 0.28)), dark, true)
	draw_colored_polygon(PackedVector2Array([
		center + Vector2(-s.x * 0.045, s.y * 0.07),
		center + Vector2(s.x * 0.045, s.y * 0.07),
		center + Vector2(s.x * 0.075, s.y * 0.29),
		center + Vector2(s.x * 0.015, s.y * 0.29),
		center + Vector2(0, s.y * 0.15),
		center + Vector2(-s.x * 0.02, s.y * 0.29),
		center + Vector2(-s.x * 0.08, s.y * 0.29)
	]), dark)
	# Rocket launcher silhouette.
	draw_line(center + Vector2(s.x * 0.015, -s.y * 0.10), center + Vector2(s.x * 0.19, -s.y * 0.19), Color("#171d20"), s.y * 0.045)
	draw_circle(center + Vector2(s.x * 0.19, -s.y * 0.19), s.y * 0.025, Color("#171d20"))
	# Small rim highlight.
	draw_line(center + Vector2(-s.x * 0.05, -s.y * 0.15), center + Vector2(-s.x * 0.04, s.y * 0.02), Color("#9b7950", 0.65), 2.0)

func _draw_title(s: Vector2) -> void:
	var font := ThemeDB.fallback_font
	var scale := clampf(s.y / 480.0, 0.72, 1.25)
	draw_string(font, Vector2(s.x * 0.075, s.y * 0.14), "TEAM FORTRESS", HORIZONTAL_ALIGNMENT_LEFT, -1, int(34 * scale), Color("#e7dfc9"))
	draw_string(font, Vector2(s.x * 0.075, s.y * 0.235), "JUMPER", HORIZONTAL_ALIGNMENT_LEFT, -1, int(52 * scale), Color("#c65b4b"))
	draw_line(Vector2(s.x * 0.075, s.y * 0.27), Vector2(s.x * 0.39, s.y * 0.27), Color("#c6b18b", 0.8), 2.0)
	draw_string(font, Vector2(s.x * 0.078, s.y * 0.315), "MOBILITY TEST RANGE  //  FIELD OPERATIONS", HORIZONTAL_ALIGNMENT_LEFT, -1, int(10 * scale), Color("#c2c0b3"))

func _draw_main_menu(s: Vector2) -> void:
	var labels := ["PLAY", "SETTINGS", "CONTROLS", "CREDITS", "QUIT"]
	for i in range(labels.size()):
		var rect := _main_button_rect(i)
		var fill := Color("#a7473d", 0.96) if i == 0 else Color("#202b32", 0.91)
		draw_rect(rect, fill, true)
		draw_rect(rect, Color("#c9b996", 0.85), false, 1.5)
		draw_rect(Rect2(rect.position, Vector2(5.0, rect.size.y)), Color("#c9b996"), true)
		draw_string(ThemeDB.fallback_font, rect.position + Vector2(18.0, rect.size.y * 0.68), labels[i], HORIZONTAL_ALIGNMENT_LEFT, -1, int(clampf(s.y / 22.0, 15.0, 21.0)), Color("#f0ead9"))
	# Right-side field identification panel.
	var panel := Rect2(Vector2(s.x * 0.68, s.y * 0.12), Vector2(s.x * 0.25, s.y * 0.12))
	draw_rect(panel, Color("#18232a", 0.78), true)
	draw_rect(panel, Color("#bca982", 0.65), false, 1.0)
	draw_string(ThemeDB.fallback_font, panel.position + Vector2(14, panel.size.y * 0.42), "TRAINING GROUNDS", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color("#e5dcc5"))
	draw_string(ThemeDB.fallback_font, panel.position + Vector2(14, panel.size.y * 0.75), "SECTOR 07  //  EST. 1968", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color("#b7b2a4"))
	draw_string(ThemeDB.fallback_font, Vector2(s.x * 0.69, s.y * 0.87), "READY FOR DEPLOYMENT?", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color("#d3c6a7"))

func _draw_subpage(s: Vector2) -> void:
	var panel := Rect2(Vector2(s.x * 0.47, s.y * 0.18), Vector2(s.x * 0.47, s.y * 0.66))
	draw_rect(panel, Color("#17232b", 0.94), true)
	draw_rect(panel, Color("#c4b18b", 0.85), false, 2.0)
	var font := ThemeDB.fallback_font
	var heading := page.to_upper()
	draw_string(font, panel.position + Vector2(24, 42), heading, HORIZONTAL_ALIGNMENT_LEFT, -1, 27, Color("#e7dfc9"))
	draw_line(panel.position + Vector2(24, 56), panel.position + Vector2(panel.size.x - 24, 56), Color("#b94f43"), 3.0)
	match page:
		"settings":
			draw_string(font, panel.position + Vector2(24, 112), "TOUCH CAMERA SENSITIVITY", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color("#e7dfc9"))
			draw_string(font, panel.position + Vector2(24, 145), "%.1fx" % touch_sensitivity, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color("#d17a5e"))
			var slider := _slider_rect()
			draw_line(Vector2(slider.position.x, slider.position.y + slider.size.y * 0.5), Vector2(slider.end.x, slider.position.y + slider.size.y * 0.5), Color("#8e999b"), 7.0)
			var knob_x := lerpf(slider.position.x, slider.end.x, (touch_sensitivity - 0.5) / 4.5)
			draw_circle(Vector2(knob_x, slider.position.y + slider.size.y * 0.5), 13.0, Color("#c65b4b"))
			draw_string(font, panel.position + Vector2(24, 220), "Drag the slider to adjust camera movement.", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color("#c3c5bf"))
			draw_string(font, panel.position + Vector2(24, 250), "Graphics quality options will arrive later.", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color("#c3c5bf"))
		"controls":
			var lines := ["LEFT SIDE  -  MOVE", "RIGHT SIDE -  LOOK AROUND", "FIRE / JUMP / CROUCH", "WEAPON 1 - 4", "N - NOCLIP     BOT - SPAWN DUMMY", "MENU - TOUCH SETTINGS"]
			for i in range(lines.size()):
				draw_string(font, panel.position + Vector2(24, 104 + i * 34), lines[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color("#d8d4c7"))
		"credits":
			draw_string(font, panel.position + Vector2(24, 112), "TEAM FORTRESS JUMPER", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color("#d8d4c7"))
			draw_string(font, panel.position + Vector2(24, 150), "An independent fan-made project.", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color("#c3c5bf"))
			draw_string(font, panel.position + Vector2(24, 184), "Built with Godot Engine.", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color("#c3c5bf"))
			
	var back := _back_button_rect()
	draw_rect(back, Color("#202b32", 0.94), true)
	draw_rect(back, Color("#c9b996", 0.85), false, 1.5)
	draw_string(font, back.position + Vector2(16, back.size.y * 0.68), "BACK", HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Color("#f0ead9"))
