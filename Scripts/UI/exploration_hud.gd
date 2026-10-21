class_name ExplorationHUD
extends CanvasLayer

signal retry_requested
signal next_requested
signal menu_requested
signal instructions_acknowledged
signal settings_requested
signal pause_requested
signal resume_requested
signal levels_requested

@onready var level_name: Label = $Screen/TopPanel/Margin/VBox/LevelName
@onready var hearts: HBoxContainer = $Screen/StatsPanel/Margin/Rows/HealthRow/Hearts
@onready var timer_label: Label = $Screen/StatsPanel/Margin/Rows/HealthRow/Timer
@onready var egg_label: Label = $Screen/StatsPanel/Margin/Rows/ItemRow/Eggs
@onready var key_label: Label = $Screen/StatsPanel/Margin/Rows/ItemRow/KeyStatus
@onready var key_icon: TextureRect = $Screen/StatsPanel/Margin/Rows/ItemRow/KeyIcon
@onready var banner: PanelContainer = $Screen/Banner
@onready var banner_label: Label = $Screen/Banner/Margin/Message
@onready var result_overlay: Control = $Screen/ResultOverlay
@onready var retry_button: Button = $Screen/ResultOverlay/Center/Panel/Margin/Rows/Actions/RetryButton
@onready var next_button: Button = $Screen/ResultOverlay/Center/Panel/Margin/Rows/Actions/NextButton
@onready var menu_button: Button = $Screen/ResultOverlay/Center/Panel/Margin/Rows/Actions/MenuButton
@onready var instruction_overlay: Control = $Screen/InstructionsOverlay
@onready var instruction_heading: Label = $Screen/InstructionsOverlay/Center/Panel/Margin/Rows/Heading
@onready var instruction_objective: Label = $Screen/InstructionsOverlay/Center/Panel/Margin/Rows/Objective
@onready var instruction_message: Label = $Screen/InstructionsOverlay/Center/Panel/Margin/Rows/Message
@onready var ok_button: Button = $Screen/InstructionsOverlay/Center/Panel/Margin/Rows/OKButton
@onready var controls_label: Label = $Screen/InstructionsOverlay/Center/Panel/Margin/Rows/Controls
@onready var status_label: Label = $Screen/InstructionsOverlay/Center/Panel/Margin/Rows/ActionsHint
@onready var settings_button: Button = $Screen/SettingsButton
@onready var settings_panel: AudioSettingsPanel = $Screen/SettingsPanel
@onready var pause_button: Button = $Screen/MenuButton
@onready var pause_overlay: Control = $Screen/PauseOverlay
@onready var pause_settings_button: Button = $Screen/PauseOverlay/Center/Panel/Margin/Rows/Settings
@onready var pause_levels_button: Button = $Screen/PauseOverlay/Center/Panel/Margin/Rows/Levels
@onready var resume_button: Button = $Screen/PauseOverlay/Center/Panel/Margin/Rows/Resume
@onready var pause_levels: Control = $Screen/PauseLevels

var message: String = ""
var message_left: float = 0.0
var exit_hint: String = ""
var timer_second: int = -1
var chapter_number: int = 1
var level_title: String = "Meadow Crossing"
var current_objective: String = ""
var instruction_tween: Tween
var dismissing_instructions: bool = false
var focus_before_pause: Control


func _ready() -> void:
	retry_button.pressed.connect(func() -> void: retry_requested.emit())
	next_button.pressed.connect(func() -> void: next_requested.emit())
	menu_button.pressed.connect(func() -> void: menu_requested.emit())
	ok_button.pressed.connect(acknowledge_instructions)
	settings_button.pressed.connect(func() -> void: settings_requested.emit())
	pause_button.pressed.connect(func() -> void: pause_requested.emit())
	pause_settings_button.pressed.connect(func() -> void: settings_requested.emit())
	pause_levels_button.pressed.connect(func() -> void: levels_requested.emit())
	resume_button.pressed.connect(func() -> void: resume_requested.emit())
	var pause_controls: Array[Button] = [pause_settings_button, pause_levels_button, resume_button]
	for index in pause_controls.size():
		var button := pause_controls[index]
		var before := pause_controls[(index + 2) % 3].get_path()
		var after := pause_controls[(index + 1) % 3].get_path()
		for property in ["focus_neighbor_top", "focus_previous"]:
			button.set(property, before)
		for property in ["focus_neighbor_bottom", "focus_next"]:
			button.set(property, after)
		button.focus_neighbor_left = NodePath(".")
		button.focus_neighbor_right = NodePath(".")
	for property in ["focus_neighbor_left", "focus_neighbor_right", "focus_neighbor_top", "focus_neighbor_bottom", "focus_next", "focus_previous"]:
		ok_button.set(property, NodePath("."))


func _process(delta: float) -> void:
	if pause_overlay.visible or pause_levels.visible or settings_panel.visible:
		banner.hide()
		return
	message_left = maxf(0.0, message_left - delta)
	banner.visible = not result_overlay.visible and not instruction_overlay.visible and (not exit_hint.is_empty() or message_left > 0.0)
	banner_label.text = exit_hint if not exit_hint.is_empty() else message


func _input(event: InputEvent) -> void:
	if event is InputEventJoypadButton or (event is InputEventJoypadMotion and absf(event.axis_value) > 0.3):
		controls_label.text = "MOVE: left stick   AIM: right stick\nFIRE: RT   EXIT: A"
		status_label.text = "Back: retry   Start: menu   Y: audio"
	elif event is InputEventKey or event is InputEventMouseButton or event is InputEventMouseMotion:
		controls_label.text = "MOVE: WASD / arrows   AIM: mouse\nFIRE: click / Space   EXIT: E"
		status_label.text = "R: retry   Esc: menu   F1: audio"


func show_pause_menu() -> void:
	focus_before_pause = get_viewport().gui_get_focus_owner()
	$Screen/PauseOverlay/Center/Panel/Margin/Rows/Level.text = "%02d / %s" % [chapter_number, level_title]
	pause_overlay.show()
	resume_button.grab_focus()
	banner.hide()


func hide_pause_menu() -> void:
	pause_overlay.hide()
	if is_instance_valid(focus_before_pause) and focus_before_pause.is_visible_in_tree() and not (focus_before_pause is BaseButton and focus_before_pause.disabled):
		focus_before_pause.grab_focus()
	elif instruction_overlay.visible and not dismissing_instructions:
		ok_button.grab_focus()
	elif result_overlay.visible:
		(next_button if next_button.visible else retry_button).grab_focus()


func set_level_title(title: String) -> void:
	level_title = title
	level_name.text = "%02d / %s" % [chapter_number, title]


func set_chapter(number: int, _title: String) -> void:
	chapter_number = number
	set_level_title(level_title)


func set_objective(text: String) -> void:
	current_objective = text


func show_instructions(text: String, show_controls: bool = true) -> void:
	if is_instance_valid(instruction_tween):
		instruction_tween.kill()
	message_left = 0.0
	dismissing_instructions = false
	instruction_heading.text = "%02d / %s" % [chapter_number, level_title]
	instruction_objective.text = current_objective
	instruction_message.text = text
	controls_label.visible = show_controls
	status_label.visible = show_controls
	instruction_overlay.modulate.a = 1.0
	ok_button.disabled = false
	instruction_overlay.show()
	banner.hide()
	ok_button.grab_focus()


func acknowledge_instructions() -> void:
	if not instruction_overlay.visible or dismissing_instructions:
		return
	dismissing_instructions = true
	ok_button.disabled = true
	ok_button.release_focus()
	instruction_tween = create_tween()
	instruction_tween.tween_property(instruction_overlay, "modulate:a", 0.0, 0.25)
	instruction_tween.tween_callback(_finish_instruction_fade)


func _finish_instruction_fade() -> void:
	instruction_overlay.hide()
	instruction_overlay.modulate.a = 1.0
	dismissing_instructions = false
	instructions_acknowledged.emit()


func set_health(current: int, _maximum: int) -> void:
	for index in hearts.get_child_count():
		(hearts.get_child(index) as TextureRect).modulate = Color.WHITE if index < current else Color(0.24, 0.3, 0.25, 0.7)


func set_collectibles(collected: int, total: int, owns_key: bool) -> void:
	egg_label.text = "%02d / %02d" % [collected, total]
	key_label.text = "Key ready" if owns_key else "No key"
	key_icon.modulate = Color.WHITE if owns_key else Color(0.4, 0.45, 0.38, 0.7)


func set_timer(seconds: float) -> void:
	if int(seconds) != timer_second:
		timer_second = int(seconds)
		timer_label.text = format_time(seconds)


func show_message(text: String, duration: float = 3.0) -> void:
	message = text
	message_left = duration


func set_exit_hint(text: String) -> void:
	exit_hint = text


func show_result(completed: bool, summary: Dictionary, number: int = 1) -> void:
	var rows := $Screen/ResultOverlay/Center/Panel/Margin/Rows
	var finale := completed and number == LevelCatalog.COUNT
	rows.get_node("Heading").text = "ALL MEADOWS CLEARED" if finale else ("MEADOW CLEARED" if completed else "OUT OF HEARTS")
	rows.get_node("Description").text = "All %d keys found. You made it home!" % LevelCatalog.COUNT if finale else ("You found the key and reached the old coop." if completed else "The chickens caught you. Give it another try!")
	rows.get_node("Results").text = "Time  %s\nEggs  %d / %d\nChickens defeated  %d / %d\nHearts remaining  %d / 3" % [
		format_time(summary["time"]), summary["eggs"], summary["total_eggs"],
		summary["chickens"], summary["total_chickens"], summary["hearts"],
	]
	var footnote := "Retry resets this map, its eggs, and your three hearts."
	if completed:
		footnote = "Campaign complete. Replay any map from level select." if finale else "Level %d unlocked. Continue with %d / 3 hearts." % [number + 1, summary["hearts"]]
		footnote = ("New best time! " if summary.get("new_best_time", false) else "Records saved. ") + footnote
		if not summary.get("save_ok", true):
			footnote = "Could not save to disk. Progress is available for this session."
	rows.get_node("Footnote").text = footnote
	retry_button.text = "REPLAY" if completed else "RETRY"
	next_button.visible = completed and not finale
	result_overlay.show()
	banner.hide()
	if next_button.visible:
		next_button.grab_focus()
	else:
		retry_button.grab_focus()


static func format_time(seconds: float) -> String:
	var whole := maxi(0, int(seconds))
	return "%02d:%02d" % [whole / 60, whole % 60]
