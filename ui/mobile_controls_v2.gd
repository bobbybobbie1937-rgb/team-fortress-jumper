extends Control

const JOYSTICK_RADIUS := 78.0
const DEAD_ZONE := 0.12
const LOOK_SENSITIVITY := 2.5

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
				player.view_pivot.rotate_from_touch(event.relative * LOOK_SENSITIVITY)
			if not _logged_first_look:
				_log_debug("FIRST_LOOK_DRAG | relative=%s | player_ready=%s" % [event.relative, player != null])
				_logged_first_look = true
			get_viewport().set_input_as_handled()

func _begin_touch(index: int, pos: Vector2) -> void:
	var viewport_size := get_viewport_rect().size
	if pos.x < viewport_size.x * 0.45 and joystick_touch_id == -1:
		joystick_touch_id = index
		joystick_origin = pos
		_update_joystick(pos)
		_log_debug("JOYSTICK_TOUCH_START | id=%d | pos=%s" % [index, pos])
		get_viewport().set_input_as_handled()
	elif pos.x >= viewport_size.x * 0.45 and look_touch_id == -1:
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

func _draw() -> void:
	var viewport_size := get_viewport_rect().size
	var base := joystick_origin if joystick_touch_id != -1 else Vector2(viewport_size.x * 0.16, viewport_size.y * 0.78)
	draw_circle(base, JOYSTICK_RADIUS, Color(0.035, 0.055, 0.085, 0.42))
	draw_arc(base, JOYSTICK_RADIUS, 0.0, TAU, 56, Color(0.75, 0.86, 1.0, 0.78), 2.5)
	draw_circle(base + joystick_vector * JOYSTICK_RADIUS, 30.0, Color(0.22, 0.62, 0.95, 0.78))
	draw_arc(base + joystick_vector * JOYSTICK_RADIUS, 30.0, 0.0, TAU, 40, Color(1, 1, 1, 0.85), 2.0)
	var look_label := "DRAG TO LOOK"
	var font := ThemeDB.fallback_font
	draw_string(font, Vector2(viewport_size.x * 0.69, viewport_size.y * 0.94), look_label, HORIZONTAL_ALIGNMENT_CENTER, -1, 15, Color(1, 1, 1, 0.58))
