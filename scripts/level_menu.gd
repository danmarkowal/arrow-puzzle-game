extends Control

signal level_chosen(scene_index: int)
signal closed


const MIN_CELL_SIZE = Vector2(100, 80)
const PADLOCK_ICON: Texture2D = preload("res://resources/padlock.png")
const LEVEL_LIST = preload("res://resources/main_level_list.tres")
const JUICY_BUTTON := preload("res://scenes/juicy_button.tscn")


@onready var grid = $VBoxContainer/MarginContainer/GridContainer

# set style for level buttons
func _make_style(bg: Color, border: int = 2, radius: int = 16) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = bg
	style.set_border_width_all(border)
	style.border_color = Color.WHITE
	style.set_corner_radius_all(radius)
	return style

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	if SaveData.save_data == null:
		SaveData.load_save_data()
		
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in range(LEVEL_LIST.levels.size()):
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
		elif SaveData.save_data.has(str(i)): # Completed level
			var level_data = SaveData.save_data[str(i)]
			button.tooltip_text = "Least steps needed: " + str(int(level_data[SaveData.MIN_STEPS])) \
			+ "\nLeast blocks used: " + str(int(level_data[SaveData.MIN_BLOCKS]))
		else: # Fromtier level
			button.tooltip_text = "No completions"
		button.text = "Level " + str(i + 1)
		button.custom_minimum_size = MIN_CELL_SIZE
		button.pressed.connect(_on_button_pressed.bind(i))
		button.add_theme_font_size_override("font_size", 30)
		button.add_theme_color_override("font_color", Color.WHITE)
		button.hover_target = 1.025
		button.pressed_target = 1.075
		button.icon = null
		
		button.add_theme_stylebox_override("normal", _make_style(Color.from_rgba8(89,89,89,255)))
		button.add_theme_stylebox_override("pressed", _make_style(Color.from_rgba8(41,41,41,255)))
		button.add_theme_stylebox_override("hover", _make_style(Color.from_rgba8(54,54,54,255)))
		
		grid.add_child(button)
	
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

func _on_back_pressed() -> void:
	closed.emit()
