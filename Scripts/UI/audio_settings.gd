class_name AudioSettingsPanel
extends Control
## Reusable modal: live mixer changes, saved once on close, keyboard/gamepad focus.

signal closed(saved: bool)

const VOLUMES: Array[Dictionary] = [
	{"key": "master_volume", "title": "Master volume"},
	{"key": "music_volume", "title": "Background music"},
	{"key": "sfx_volume", "title": "All sound effects"},
	{"key": "chicken_volume", "title": "Chicken calls"},
	{"key": "chicken_death_volume", "title": "Chicken deaths"},
]

@onready var progress: ProgressStore = get_node("/root/Progress")
@onready var volume_rows: VBoxContainer = $Center/Panel/Margin/Rows/Volumes
@onready var close_button: Button = $Center/Panel/Margin/Rows/Close

var sliders: Dictionary = {}
var value_labels: Dictionary = {}
var previous_focus: Control


func _ready() -> void:
	for entry in VOLUMES:
		var key: String = entry["key"]
		var row := HBoxContainer.new()
		row.name = key
		row.add_theme_constant_override("separation", 10)
		volume_rows.add_child(row)
		var label := Label.new()
		label.text = entry["title"]
		label.custom_minimum_size.x = 120
		label.add_theme_font_size_override("font_size", 12)
		row.add_child(label)
		var slider := HSlider.new()
		slider.name = "Volume"
		slider.min_value = 0.0
		slider.max_value = 100.0
		slider.step = 1.0
		slider.custom_minimum_size = Vector2(160, 24)
		slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		slider.tooltip_text = "0% mutes this category. Arrow keys or D-pad adjust the volume."
		row.add_child(slider)
		sliders[key] = slider
		var value_label := Label.new()
		value_label.custom_minimum_size.x = 36
		value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		value_label.add_theme_font_size_override("font_size", 12)
		row.add_child(value_label)
		value_labels[key] = value_label
		slider.value_changed.connect(_on_volume_changed.bind(key))
	close_button.pressed.connect(close)
	var controls: Array[Control] = []
	for entry in VOLUMES:
		controls.append(sliders[entry["key"]])
	controls.append(close_button)
	for index in controls.size():
		var before := controls[(index - 1 + controls.size()) % controls.size()]
		var after := controls[(index + 1) % controls.size()]
		controls[index].focus_neighbor_top = before.get_path()
		controls[index].focus_neighbor_bottom = after.get_path()
		controls[index].focus_previous = before.get_path()
		controls[index].focus_next = after.get_path()
		controls[index].focus_neighbor_left = NodePath(".")
		controls[index].focus_neighbor_right = NodePath(".")


func open() -> void:
	if visible:
		return
	previous_focus = get_viewport().gui_get_focus_owner()
	for entry in VOLUMES:
		var key: String = entry["key"]
		var percent := roundi(float(progress.settings[key]) * 100.0)
		(sliders[key] as HSlider).set_value_no_signal(percent)
		(value_labels[key] as Label).text = "%d%%" % percent
	show()
	(sliders["master_volume"] as HSlider).grab_focus()


func close() -> void:
	if not visible:
		return
	var saved := progress.save_progress()
	hide()
	if is_instance_valid(previous_focus) and previous_focus.is_visible_in_tree():
		previous_focus.grab_focus()
	closed.emit(saved)


func _on_volume_changed(percent: float, key: String) -> void:
	progress.set_volume(key, percent / 100.0)
	(value_labels[key] as Label).text = "%d%%" % roundi(percent)


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("level_select") or event.is_action_pressed("audio_settings"):
		close()
	# Do not let retries, shooting, or door interaction leak through this modal.
	get_viewport().set_input_as_handled()
