extends Control


signal level_chosen(scene_index: int)
signal closed


const MIN_CELL_SIZE = Vector2(120, 100)
const PADLOCK_ICON: Texture2D = preload("res://textures/padlock.png")
const LEVEL_LIST = preload("res://resources/main_level_list.tres")
const LEVEL_SELECT_BUTTON = preload("res://scenes/level_select_button.tscn")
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
	
	prev_button.pressed.connect(func(): change_page(-1))
	next_button.pressed.connect(func(): change_page(+1))
	
	change_page(0)
	
	
# Displays 15 levels per page
func change_page(delta: int) -> void:
	var last_page = max(0, ceili(float(grid.get_child_count()) / LEVELS_PER_PAGE) - 1)
	current_page = clampi(current_page + delta, 0, last_page)
	var first = current_page * LEVELS_PER_PAGE
	var buttons: Array = grid.get_children()
	for i in buttons.size():
		buttons[i].visible = i >= first and i < first + LEVELS_PER_PAGE
	prev_button.visible = current_page > 0
	next_button.visible = buttons.size() > first + LEVELS_PER_PAGE


# Set style for level buttons
func make_style(bg: Color, border: int = 2, radius: int = 16) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = bg
	style.set_border_width_all(border)
	style.border_color = Color.WHITE
	style.set_corner_radius_all(radius)
	return style

# Unlocked if first level, level completed or level before this level was completed
# Locked otherwise
func make_button(index: int) -> Button:
	var level_button: LevelSelectButton = LEVEL_SELECT_BUTTON.instantiate()
	level_button.custom_minimum_size = MIN_CELL_SIZE
	level_button.level_index = index
	level_button.pressed.connect(_on_button_pressed.bind(index))

	var is_first: bool = index == 0
	var current_completed: bool = SaveData.save_data.has(str(index))
	var prev_completed: bool = SaveData.save_data.has(str(index - 1))
	if is_first or current_completed or prev_completed:
		if current_completed:
			var level_data = SaveData.save_data[str(index)]
			level_button.tooltip_text = \
			"Least steps needed: " + str(int(level_data[SaveData.MIN_STEPS])) \
			+"\nLeast blocks used: " + str(int(level_data[SaveData.MIN_BLOCKS]))
		else:
			level_button.tooltip_text = "No completions"
	else:
		level_button.tooltip_text = "Level locked"
		level_button.disabled = true
	
	return level_button


func _on_button_pressed(index: int) -> void:
	if index == 0 or SaveData.save_data.has(str(index - 1)):
		level_chosen.emit(index)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("PauseMenuToggle") \
		or event.is_action_pressed("LevelSelectMenuToggle"):
		closed.emit()
		get_viewport().set_input_as_handled() # Why???
	elif event.is_action_pressed("NextLevel"):
		change_page(+1)
	elif event.is_action_pressed("PrevLevel"):
		change_page(-1)


func _on_back_pressed() -> void:
	closed.emit()
