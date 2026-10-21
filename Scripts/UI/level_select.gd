extends Control
## Keyboard/mouse/gamepad level picker, with persistent bests and per-map TOP 10.

signal back_requested
signal level_requested(id: int)

@export var embedded: bool = false

const GOLD := Color(0.94, 0.83, 0.5)
const SOFT_GREEN := Color(0.76, 0.83, 0.61)

@onready var cards: GridContainer = $Margin/Rows/Scroll/Cards
@onready var notice: Label = $Margin/Rows/Notice
@onready var records_overlay: Control = $RecordsOverlay
@onready var progress: ProgressStore = get_node("/root/Progress")
@onready var audio: GameAudioController = GameAudioController.get_or_create(get_tree())
@onready var settings_panel: AudioSettingsPanel = $SettingsPanel

var play_buttons: Array[Button] = []
var records_buttons: Array[Button] = []
var starting: bool = false
var previous_focus: Control


func _ready() -> void:
	audio.set_gameplay_active(false)
	$SettingsButton.pressed.connect(open_audio_settings)
	$BackButton.visible = embedded
	$BackButton.pressed.connect(func() -> void: back_requested.emit())
	if embedded:
		$Margin/Rows/Help.text = "Browsing keeps your attempt paused. PLAY starts a fresh attempt."
	settings_panel.closed.connect(_on_settings_closed)
	refresh_levels()
	$RecordsOverlay/Center/Panel/Margin/Rows/Close.pressed.connect(close_records)
	if not embedded:
		focus_default()


func refresh_levels() -> void:
	# Embedded pickers outlive a clear: rebuild so new unlocks/bests are not stale.
	for card in cards.get_children():
		card.free()
	play_buttons.clear()
	records_buttons.clear()
	for id in range(1, LevelCatalog.COUNT + 1):
		cards.add_child(_make_card(id))
	notice.text = progress.last_notice
	notice.visible = not notice.text.is_empty()


func focus_default() -> void:
	var controls: Array[Control] = []
	for index in play_buttons.size():
		if not play_buttons[index].disabled:
			controls.append(play_buttons[index])
		if not records_buttons[index].disabled:
			controls.append(records_buttons[index])
	controls.append($SettingsButton)
	if embedded:
		controls.append($BackButton)
	for index in controls.size():
		var before := controls[(index - 1 + controls.size()) % controls.size()]
		var after := controls[(index + 1) % controls.size()]
		for property in ["focus_neighbor_left", "focus_neighbor_top", "focus_previous"]:
			controls[index].set(property, before.get_path())
		for property in ["focus_neighbor_right", "focus_neighbor_bottom", "focus_next"]:
			controls[index].set(property, after.get_path())
	play_buttons[progress.unlocked_level - 1].grab_focus()


func _unhandled_input(event: InputEvent) -> void:
	if not is_visible_in_tree() or event.is_echo():
		return
	if event.is_action_pressed("audio_settings") and not records_overlay.visible:
		open_audio_settings()
		get_viewport().set_input_as_handled()
	elif records_overlay.visible and (event.is_action_pressed("ui_cancel") or event.is_action_pressed("level_select")):
		close_records()
		get_viewport().set_input_as_handled()
	elif embedded and (event.is_action_pressed("ui_cancel") or event.is_action_pressed("level_select")):
		back_requested.emit()
		get_viewport().set_input_as_handled()


func _make_card(id: int) -> PanelContainer:
	var info := LevelCatalog.get_level(id)
	var record := progress.get_record(id)
	var unlocked := progress.is_unlocked(id)
	var panel := PanelContainer.new()
	panel.name = "Level%d" % id
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 10)
	panel.add_child(margin)
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 6)
	margin.add_child(rows)
	rows.add_child(_label("%02d / %s" % [id, info["difficulty"]], GOLD))
	rows.add_child(_label(info["title"]))
	var description := _label(info["description"], SOFT_GREEN)
	description.custom_minimum_size = Vector2(240, 28)
	description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rows.add_child(description)
	var best_text := "Best time  --:--\nMost eggs  -- / %d\nClears  0" % int(info["eggs"])
	if not record.is_empty():
		best_text = "Best time  %s\nMost eggs  %d / %d\nClears  %d" % [ExplorationHUD.format_time(record["best_time"]), record["best_eggs"], info["eggs"], record["clears"]]
	var best := _label(best_text)
	best.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rows.add_child(best)
	rows.add_child(_label("CLEARED" if progress.is_completed(id) else ("READY TO EXPLORE" if unlocked else "CLEAR LEVEL %d FIRST" % (id - 1)), SOFT_GREEN))
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 6)
	rows.add_child(actions)
	var play := Button.new()
	play.name = "Play"
	play.text = "PLAY" if unlocked else "LOCKED"
	play.disabled = not unlocked
	play.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	play.pressed.connect(start_level.bind(id))
	play.focus_entered.connect(_reveal_card.bind(play))
	actions.add_child(play)
	play_buttons.append(play)
	var records_button := Button.new()
	records_button.name = "Records"
	records_button.text = "TOP 10"
	records_button.disabled = record.is_empty()
	records_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	records_button.pressed.connect(show_records.bind(id))
	records_button.focus_entered.connect(_reveal_card.bind(records_button))
	actions.add_child(records_button)
	records_buttons.append(records_button)
	return panel


func _reveal_card(control: Control) -> void:
	# Freshly rebuilt grids need two layout frames before scroll bounds are valid.
	await get_tree().process_frame
	await get_tree().process_frame
	if is_instance_valid(control) and control.has_focus() and is_visible_in_tree():
		var card := control
		while card.get_parent() != cards:
			card = card.get_parent() as Control
		$Margin/Rows/Scroll.ensure_control_visible(card)


func start_level(id: int) -> void:
	if starting or records_overlay.visible or settings_panel.visible or not progress.is_unlocked(id):
		return
	if embedded:
		level_requested.emit(id)
		return
	if not progress.begin_level(id, 3):
		return
	starting = true
	call_deferred("_enter_game")


func _enter_game() -> void:
	var result := get_tree().change_scene_to_file(LevelCatalog.GAME_SCENE)
	if result != OK:
		starting = false
		notice.text = "Could not load the map. Please try again."
		notice.show()


func show_records(id: int) -> void:
	var record := progress.get_record(id)
	if record.is_empty():
		return
	previous_focus = get_viewport().gui_get_focus_owner()
	var rows := $RecordsOverlay/Center/Panel/Margin/Rows
	rows.get_node("Title").text = "%s / TOP 10" % LevelCatalog.get_level(id)["title"]
	var lines: Array[String] = ["      TIME         EGGS    CHICKENS"]
	var runs: Array = record["runs"]
	for index in runs.size():
		var run: Dictionary = runs[index]
		var precise_time := ExplorationHUD.format_time(run["time"]) + ".%02d" % (int(float(run["time"]) * 100.0) % 100)
		lines.append("%02d.   %-10s   %02d/%02d     %02d/%02d" % [index + 1, precise_time, run["eggs"], run["total_eggs"], run["chickens"], run["total_chickens"]])
	rows.get_node("Records").text = "\n".join(lines)
	records_overlay.show()
	var close := rows.get_node("Close") as Button
	# Keep keyboard/gamepad navigation inside the modal, not behind its dim layer.
	for property in ["focus_neighbor_left", "focus_neighbor_right", "focus_neighbor_top", "focus_neighbor_bottom", "focus_next", "focus_previous"]:
		close.set(property, NodePath("."))
	close.grab_focus()


func close_records() -> void:
	records_overlay.hide()
	if is_instance_valid(previous_focus):
		previous_focus.grab_focus()
	else:
		play_buttons[0].grab_focus()


func open_audio_settings() -> void:
	if not starting and not records_overlay.visible:
		settings_panel.open()


func _on_settings_closed(_saved: bool) -> void:
	notice.text = progress.last_notice
	notice.visible = not notice.text.is_empty()


func _label(text: String, color: Color = Color(0.95, 0.94, 0.78)) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", 12)
	label.add_theme_color_override("font_color", color)
	return label
