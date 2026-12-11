extends Control


const CURSOR_TIP := Vector2(9, 6)
const DRAG_START := Vector2(8, 8)
const DRAG_END := Vector2(92, 62)
const SELECTION_PADDING := 4.0
const MOVE_CELLS := 2
const PRESSED_TINT := Color(0.65, 0.65, 0.65)
const GHOST_ALPHA := 0.5


@export var panel: PanelContainer
@export var action: String
@export var block_size: float = 32.0


@onready var blocks: Array[TextureRect] = [%BlockA, %BlockB]
@onready var select_rect: Panel = %SelectRect
@onready var cursor: TextureRect = %Cursor
@onready var key_icon: Control = %KeyIcon


var loop_tween: Tween
var block_starts: Array[Vector2] = []


func _ready() -> void:
	key_icon.pivot_offset_ratio = Vector2(0.5, 0.5)
	for block in blocks:
		block.pivot_offset = block.size / 2.0
		block_starts.append(block.position)

	start_loop()

	var ui := get_parent() as UIHints
	if ui:
		ui.stopped.connect(_on_hints_stopped)


func _on_hints_stopped() -> void:
	var ui := get_parent() as UIHints
	if self in ui.dismissed_hints:
		stop_loop()


func get_selection_rect() -> Rect2:
	var rect := Rect2(block_starts[0], Vector2.ONE * block_size)
	for start in block_starts:
		rect = rect.merge(Rect2(start, Vector2.ONE * block_size))
	return rect.grow(SELECTION_PADDING)


func reset_state(blocks_visible: bool) -> void:
	for i in blocks.size():
		blocks[i].position = block_starts[i]
		blocks[i].scale = Vector2.ONE
		blocks[i].modulate.a = 1.0 if blocks_visible else 0.0

	select_rect.position = DRAG_START
	select_rect.size = Vector2.ZERO
	select_rect.modulate.a = 0.0

	cursor.position = DRAG_START - CURSOR_TIP
	cursor.modulate.a = 0.0

	key_icon.scale = Vector2.ONE
	key_icon.modulate = Color.WHITE


func start_loop() -> void:
	reset_state(false)
	var selection := get_selection_rect()

	loop_tween = create_tween().set_loops()
	loop_tween.tween_callback(reset_state.bind(false))

	# Blocks and cursor fade in
	loop_tween.tween_property(cursor, "modulate:a", 1.0, 0.25)
	for block in blocks:
		loop_tween.parallel().tween_property(block, "modulate:a", 1.0, 0.25)
	loop_tween.tween_interval(0.25)

	# Hold the select input
	loop_tween.tween_property(key_icon, "scale", Vector2.ONE * 0.9, 0.08)
	loop_tween.parallel().tween_property(key_icon, "modulate", PRESSED_TINT, 0.08)
	loop_tween.parallel().tween_property(select_rect, "modulate:a", 1.0, 0.08)

	# Drag out the selection window
	loop_tween.tween_property(select_rect, "size", DRAG_END - DRAG_START, 0.6) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	loop_tween.parallel().tween_property(cursor, "position", DRAG_END - CURSOR_TIP, 0.6) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

	# Release: the window snaps tight around the selected blocks
	loop_tween.tween_property(key_icon, "scale", Vector2.ONE, 0.12) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	loop_tween.parallel().tween_property(key_icon, "modulate", Color.WHITE, 0.12)
	loop_tween.parallel().tween_property(select_rect, "position", selection.position, 0.2) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	loop_tween.parallel().tween_property(select_rect, "size", selection.size, 0.2) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	loop_tween.tween_interval(0.25)

	# Grab the selection
	loop_tween.tween_property(cursor, "position", selection.get_center() - CURSOR_TIP, 0.35) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	for block in blocks:
		loop_tween.parallel().tween_property(block, "modulate:a", GHOST_ALPHA, 0.15).set_delay(0.2)
	loop_tween.tween_interval(0.1)

	# Drag it along the grid one cell at a time
	for step in MOVE_CELLS:
		var offset := Vector2(block_size * (step + 1), 0)
		loop_tween.tween_property(cursor, "position", selection.get_center() - CURSOR_TIP + offset, 0.14) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		loop_tween.parallel().tween_property(select_rect, "position", selection.position + offset, 0.14) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		for i in blocks.size():
			loop_tween.parallel().tween_property(blocks[i], "position", block_starts[i] + offset, 0.14) \
				.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		loop_tween.tween_interval(0.18)

	# Drop: blocks become solid with a little pop
	loop_tween.tween_property(select_rect, "modulate:a", 0.0, 0.3)
	for block in blocks:
		loop_tween.parallel().tween_property(block, "modulate:a", 1.0, 0.1)
		loop_tween.parallel().tween_property(block, "scale", Vector2.ONE * 1.15, 0.08)
		loop_tween.parallel().tween_property(block, "scale", Vector2.ONE, 0.2).set_delay(0.08) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	loop_tween.tween_interval(0.7)

	# Fade everything out before looping
	loop_tween.tween_property(cursor, "modulate:a", 0.0, 0.25)
	for block in blocks:
		loop_tween.parallel().tween_property(block, "modulate:a", 0.0, 0.25)
	loop_tween.tween_interval(0.2)


func stop_loop() -> void:
	if loop_tween:
		loop_tween.kill()
	reset_state(true)
