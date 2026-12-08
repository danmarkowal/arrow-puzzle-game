extends Camera2D
class_name InputCam

@export var margin_factor := 0.8
@export var max_zoom := 1.0
@export var min_zoom := 0.4
@export var zoom_increment := 0.1
@export var in_main_menu: bool
@export var menu_screen_offset := Vector2.ZERO

var start_camera_pos: Vector2
var last_mouse_pos: Vector2
var zoom_start: Vector2
var min_margin: Vector2
var max_margin: Vector2
var scroll_length := 0.0
var level_zoom := 1.0

var _used_rect := Rect2()
var _has_rect := false

func _ready() -> void:
	reset_zoom()
	# Re-fit when this camera's own viewport changes size
	# (SubViewportContainer layout, window resize)
	get_viewport().size_changed.connect(_on_viewport_size_changed)

func _on_viewport_size_changed() -> void:
	# Only auto-refit previews, so the player's camera isn't reset on window resize
	if in_main_menu and _has_rect:
		set_camera(_used_rect)

func _process(delta: float) -> void:
	if not in_main_menu:
		if Input.is_action_just_pressed("CameraDragKeyboard") or \
			Input.is_action_just_pressed("CameraDragMouse"):
			last_mouse_pos = get_local_mouse_position()
		elif is_dragging():
			var new_pos = get_local_mouse_position()
			position -= (new_pos - last_mouse_pos)
			position = position.clamp(min_margin, max_margin)
			last_mouse_pos = new_pos
		elif Input.is_action_pressed("CameraReset"):
			global_position = start_camera_pos
			last_mouse_pos = get_local_mouse_position()
			reset_zoom()
		elif Input.is_action_just_pressed("CameraZoomInKeyboard"):
			change_zoom(zoom_increment)
		elif Input.is_action_just_pressed("CameraZoomOutKeyboard"):
			change_zoom(-zoom_increment)

func _input(event: InputEvent) -> void:
	if not in_main_menu:
		if event.is_action("CameraZoomInScroll"):
			change_zoom(zoom_increment)
		elif event.is_action("CameraZoomOutScroll"):
			change_zoom(-zoom_increment)

func set_camera(used_rect: Rect2) -> void:
	_used_rect = used_rect
	_has_rect = true
	last_mouse_pos = get_local_mouse_position()

	var centre = used_rect.get_center()
	start_camera_pos = centre
	global_position = centre

	# Size of the viewport THIS camera renders into (SubViewport or root)
	var viewport_size: Vector2 = get_viewport().get_visible_rect().size

	var viewport_rect := Rect2(Vector2.ZERO, viewport_size)
	viewport_rect.position = centre - viewport_rect.get_center()

	var bounding_rect = (viewport_rect if viewport_rect.encloses(used_rect) else \
		used_rect)
	var rect_centre = bounding_rect.get_center()
	var to_top_left = bounding_rect.position - rect_centre

	min_margin = rect_centre + to_top_left * margin_factor
	max_margin = rect_centre - to_top_left * margin_factor

	var level_size: Vector2 = used_rect.size if in_main_menu else bounding_rect.size
	level_zoom = min(viewport_size.x / level_size.x, viewport_size.y / level_size.y)
	# Round down to the nearest increment
	level_zoom -= fmod(level_zoom, zoom_increment)
	reset_zoom()

	if in_main_menu:
		global_position -= menu_screen_offset / zoom

func reset_zoom() -> void:
	zoom = clamp_zoom(Vector2(level_zoom, level_zoom))

func clamp_zoom(z: Vector2) -> Vector2:
	var max_zoom_vec = Vector2(max_zoom, max_zoom)
	var min_zoom_vec = Vector2(min_zoom, min_zoom)
	return z.clamp(min_zoom_vec, max_zoom_vec)

func change_zoom(delta: float) -> void:
	var mouse_pos = get_global_mouse_position()
	var old_zoom = zoom
	var new_zoom = clamp_zoom(zoom + Vector2(delta, delta))

	if is_equal_approx(old_zoom.x, new_zoom.x): return

	position = mouse_pos + (position - mouse_pos) * (old_zoom.x / new_zoom.x)
	zoom = new_zoom

func is_dragging() -> bool:
	return (Input.is_action_pressed("CameraDragKeyboard") \
		or Input.is_action_pressed("CameraDragMouse"))
