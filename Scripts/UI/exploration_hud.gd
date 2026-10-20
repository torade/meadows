class_name ExplorationHUD
extends CanvasLayer

signal retry_requested
signal next_requested
signal menu_requested

@onready var level_name: Label = $Screen/TopPanel/Margin/VBox/LevelName
@onready var objective: Label = $Screen/TopPanel/Margin/VBox/Objective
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
@onready var controls_label: Label = $Screen/BottomPanel/Margin/Row/Controls
@onready var status_label: Label = $Screen/BottomPanel/Margin/Row/Status

var message: String = ""
var message_left: float = 0.0
var exit_hint: String = ""
var timer_second: int = -1


func _ready() -> void:
	retry_button.pressed.connect(func() -> void: retry_requested.emit())
	next_button.pressed.connect(func() -> void: next_requested.emit())
	menu_button.pressed.connect(func() -> void: menu_requested.emit())


func _process(delta: float) -> void:
	message_left = maxf(0.0, message_left - delta)
	banner.visible = not result_overlay.visible and (not exit_hint.is_empty() or message_left > 0.0)
	banner_label.text = exit_hint if not exit_hint.is_empty() else message


func _input(event: InputEvent) -> void:
	if event is InputEventJoypadButton or (event is InputEventJoypadMotion and absf(event.axis_value) > 0.3):
		controls_label.text = "Left stick: move  Right stick: aim  RT: fire"
		status_label.text = "A: door  Back: retry  Start: levels"
	elif event is InputEventKey or event is InputEventMouseButton or event is InputEventMouseMotion:
		controls_label.text = "WASD: move  Mouse: aim  Click/Space: fire"
		status_label.text = "E: door  R: retry  Esc: levels"


func set_level_title(title: String) -> void:
	level_name.text = title


func set_chapter(number: int, title: String) -> void:
	$Screen/TopPanel/Margin/VBox/Chapter.text = "%02d / %s" % [number, title]


func set_objective(text: String) -> void:
	objective.text = text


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
	rows.get_node("Description").text = "All three keys found. You made it home!" if finale else ("You found the key and reached the old coop." if completed else "The chickens caught you. Give it another try!")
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
