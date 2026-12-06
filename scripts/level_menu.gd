extends Control

signal level_chosen(scene_index: int)
signal closed

const MIN_CELL_SIZE = Vector2(120, 100)
const PADLOCK_ICON: Texture2D = preload("res://resources/padlock.png")
const LEVEL_LIST = preload("res://resources/main_level_list.tres")
const JUICY_BUTTON = preload("res://scenes/juicy_button.tscn")
const LEVELS_PER_PAGE = 15

@onready var grid = $Panel/VBoxContainer2/MarginContainer/GridContainer
@onready var prev_button = $Panel/PrevButton
@onready var next_button = $Panel/NextButton

var current_page := 0

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if SaveData.save_data == null:
		SaveData.load_save_data()

	for i in range(LEVEL_LIST.levels.size()):
		grid.add_child(make_button(i))
	
	grid.custom_minimum_size = Vector2(620, 310)
	grid.add_theme_constant_override("h_separation", 5)
	grid.add_theme_constant_override("v_separation", 5)
	
	prev_button.pressed.connect(func(): show_page(current_page - 1))
	next_button.pressed.connect(func(): show_page(current_page + 1))
	
	show_page(0)
	
# displays 15 levels per page
func show_page(page: int) -> void:
	var last_page = max(0, ceili(float(grid.get_child_count()) / LEVELS_PER_PAGE) - 1)
	current_page = clampi(page, 0, last_page)
	var first = current_page * LEVELS_PER_PAGE
	var buttons: Array = grid.get_children()
	for i in buttons.size():
		buttons[i].visible = i >= first and i < first + LEVELS_PER_PAGE
	prev_button.visible = current_page > 0
	next_button.visible = buttons.size() > first + LEVELS_PER_PAGE


# set style for level buttons
func make_style(bg: Color, border: int = 2, radius: int = 16) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = bg
	style.set_border_width_all(border)
	style.border_color = Color.WHITE
	style.set_corner_radius_all(radius)
	return style

func make_button(i: int) -> Button:
	var button: Button = JUICY_BUTTON.instantiate()
	if i > 0 and not SaveData.save_data.has(str(i - 1)):
		button.disabled = true
		var tr := TextureRect.new()
		tr.name = "PadlockOverlay"
		tr.texture = PADLOCK_ICON
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		button.add_child(tr)
		tr.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	elif SaveData.save_data.has(str(i)):
		var level_data = SaveData.save_data[str(i)]
		button.tooltip_text = "Least steps needed: " + str(int(level_data[SaveData.MIN_STEPS])) \
		+"\nLeast blocks used: " + str(int(level_data[SaveData.MIN_BLOCKS]))
	else:
		button.tooltip_text = "No completions"

	button.text = "Level " + str(i + 1)
	button.custom_minimum_size = MIN_CELL_SIZE
	button.pressed.connect(_on_button_pressed.bind(i))
	button.add_theme_font_size_override("font_size", 30)
	button.add_theme_color_override("font_color", Color.WHITE)
	button.hover_target = 1.025
	button.pressed_target = 1.075
	button.icon = null
	button.add_theme_stylebox_override("normal", make_style(Color.from_rgba8(89, 89, 89, 255)))
	button.add_theme_stylebox_override("pressed", make_style(Color.from_rgba8(41, 41, 41, 255)))
	button.add_theme_stylebox_override("hover", make_style(Color.from_rgba8(54, 54, 54, 255)))
	return button

func _on_button_pressed(index: int) -> void:
	if index == 0 or SaveData.save_data.has(str(index - 1)):
		level_chosen.emit(index)
		toggle_visibility()


func toggle_visibility() -> void:
	visible = not visible


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("PauseMenuToggle") or event.is_action_pressed("LevelSelectMenuToggle"):
		closed.emit()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("NextLevel"):
		show_page(current_page + 1)
	elif event.is_action_pressed("PrevLevel"):
		show_page(current_page - 1)


func _on_back_pressed() -> void:
	closed.emit()
