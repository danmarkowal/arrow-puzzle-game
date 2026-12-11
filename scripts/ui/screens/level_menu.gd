extends Control


signal level_chosen(scene_index: int)
signal closed


const PADLOCK_ICON: Texture2D = preload("res://textures/padlock.png")
const LEVEL_LIST: LevelList = preload("res://resources/main_level_list.tres")
const LEVEL_SELECT_BUTTON: PackedScene = preload("res://scenes/ui/components/level_select_button.tscn")


@export var min_button_size := Vector2(120, 100)
@export var levels_per_page := 15


@onready var grid = $Panel/VBoxContainer2/MarginContainer/GridContainer
@onready var prev_button = $Panel/PrevButton
@onready var next_button = $Panel/NextButton

var visible_level_indexes: Array[int]

var current_page := 0

func filter_dev_levels() -> void:
	for i in range(len(LEVEL_LIST.levels)):
		if Constants.DEVELOPER_MODE or not LEVEL_LIST.is_dev_level(i):
			visible_level_indexes.append(i)
	

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	filter_dev_levels()
	process_mode = Node.PROCESS_MODE_ALWAYS
	if SaveData.save_data == null:
		SaveData.load_save_data()

	for i in range(len(visible_level_indexes)):
		grid.add_child(make_button(i, visible_level_indexes[i]))
	
	grid.custom_minimum_size = Vector2(620, 310)
	grid.add_theme_constant_override("h_separation", 5)
	grid.add_theme_constant_override("v_separation", 5)
	
	prev_button.pressed.connect(func(): change_page(-1))
	next_button.pressed.connect(func(): change_page(+1))
	
	change_page(0)


# Displays 15 levels per page
func change_page(delta: int) -> void:
	var last_page = max(0, ceili(float(grid.get_child_count()) / levels_per_page) - 1)
	current_page = clampi(current_page + delta, 0, last_page)
	var first = current_page * levels_per_page
	var buttons: Array = grid.get_children()
	for i in buttons.size():
		buttons[i].visible = i >= first and i < first + levels_per_page
	prev_button.visible = current_page > 0
	next_button.visible = buttons.size() > first + levels_per_page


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
func make_button(visible_index:int, index: int) -> Button:
	var level_button: LevelSelectButton = LEVEL_SELECT_BUTTON.instantiate()
	level_button.custom_minimum_size = min_button_size
	level_button.level_index = visible_index

	var is_unlocked: bool = SaveData.is_level_unlocked(index)
	var is_completed: bool = str(index) in SaveData.save_data.keys()

	if is_completed or is_unlocked:
		if is_completed:
			var level_data = SaveData.save_data[str(index)]
			level_button.tooltip_text = \
			"Least steps needed: " + str(int(level_data[SaveData.MIN_STEPS])) \
			+"\nLeast blocks used: " + str(int(level_data[SaveData.MIN_BLOCKS]))
		else:
			level_button.tooltip_text = "No completions"
		level_button.pressed.connect(func(): level_chosen.emit(index))
	else:
		level_button.tooltip_text = "Level locked"
		level_button.disabled = true

	return level_button


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("PauseMenuToggle"):
		closed.emit()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("NextLevel") or event.is_action_pressed("CameraZoomOutScroll"):
		change_page(+1)
	elif event.is_action_pressed("PrevLevel") or event.is_action_pressed("CameraZoomInScroll"):
		change_page(-1)


func _on_back_pressed() -> void:
	closed.emit()
