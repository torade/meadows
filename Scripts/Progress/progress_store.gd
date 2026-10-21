class_name ProgressStore
extends Node
## Versioned local records. Temp-file replacement and a backup protect prior saves.
## Session selection/hearts are intentionally not a mid-level save system.

signal progress_changed
signal settings_changed

const SAVE_VERSION := 1
const DEFAULT_PATH := "user://meadows_save.json"
const DEFAULT_SETTINGS := {
	"master_volume": 0.8, "music_volume": 0.7, "sfx_volume": 1.0,
	"chicken_volume": 0.8, "chicken_death_volume": 0.8,
}

var save_path: String = DEFAULT_PATH
var writes_enabled: bool = true
var unlocked_level: int = 1
var records: Dictionary = {}
var settings: Dictionary = DEFAULT_SETTINGS.duplicate()
var selected_level: int = 1
var entry_hearts: int = 3
var last_notice: String = ""
var primary_valid: bool = false


func _ready() -> void:
	load_progress()


static func install_test_store(tree: SceneTree) -> ProgressStore:
	# Standalone --script runners do not initialize autoload identifiers like F5 does.
	var store := tree.root.get_node_or_null("Progress") as ProgressStore
	if store == null:
		store = ProgressStore.new()
		store.name = "Progress"
		store.writes_enabled = false
		tree.root.add_child(store)
	store.use_memory_storage()
	return store


func use_memory_storage() -> void:
	# Integration tests must call this before completing any real level.
	writes_enabled = false
	_reset_data()
	settings_changed.emit()


func _reset_data() -> void:
	unlocked_level = 1
	records = {}
	settings = DEFAULT_SETTINGS.duplicate()
	selected_level = 1
	entry_hearts = 3
	last_notice = ""
	primary_valid = false


func is_unlocked(id: int) -> bool:
	return id >= 1 and id <= unlocked_level and id <= LevelCatalog.COUNT


func is_completed(id: int) -> bool:
	return int(get_record(id).get("clears", 0)) > 0


func begin_level(id: int, hearts: int = 3) -> bool:
	if not is_unlocked(id):
		return false
	selected_level = id
	entry_hearts = clampi(hearts, 1, 3)
	return true


func get_record(id: int) -> Dictionary:
	return (records.get(str(id), {}) as Dictionary).duplicate(true)


func set_volume(key: String, value: float) -> bool:
	if not DEFAULT_SETTINGS.has(key) or not is_finite(value):
		return false
	settings[key] = clampf(value, 0.0, 1.0)
	settings_changed.emit()
	return true


func record_completion(id: int, summary: Dictionary) -> bool:
	if not is_unlocked(id):
		return false
	var run := _validated_run(summary, id)
	if run.is_empty():
		return false
	var record := get_record(id)
	var runs: Array = record.get("runs", [])
	runs.append(run)
	runs.sort_custom(_faster_run)
	if runs.size() > 10:
		runs.resize(10)
	records[str(id)] = {
		"clears": int(record.get("clears", 0)) + 1,
		"best_time": float(runs[0]["time"]),
		"best_eggs": maxi(int(record.get("best_eggs", 0)), int(run["eggs"])),
		"runs": runs,
	}
	unlocked_level = maxi(unlocked_level, mini(id + 1, LevelCatalog.COUNT))
	var saved := save_progress()
	progress_changed.emit()
	return saved


func save_progress() -> bool:
	if not writes_enabled:
		return true
	var absolute_path := ProjectSettings.globalize_path(save_path)
	var directory := absolute_path.get_base_dir()
	if DirAccess.make_dir_recursive_absolute(directory) != OK:
		return _save_failed()
	var temporary_path := absolute_path + ".tmp"
	var file := FileAccess.open(temporary_path, FileAccess.WRITE)
	if file == null:
		return _save_failed()
	file.store_string(JSON.stringify({
		"version": SAVE_VERSION, "unlocked_level": unlocked_level,
		"records": records, "settings": settings,
	}, "\t"))
	file.flush()
	var write_error := file.get_error()
	file.close()
	if write_error != OK:
		return _save_failed()
	# Never replace a good backup with a primary file already known to be corrupt.
	if primary_valid and FileAccess.file_exists(absolute_path):
		if DirAccess.copy_absolute(absolute_path, absolute_path + ".bak") != OK:
			return _save_failed()
	if DirAccess.rename_absolute(temporary_path, absolute_path) != OK:
		return _save_failed()
	primary_valid = true
	last_notice = ""
	return true


func load_progress() -> bool:
	_reset_data()
	if not FileAccess.file_exists(save_path) and not FileAccess.file_exists(save_path + ".bak"):
		settings_changed.emit()
		return true
	var data := _read_save(save_path)
	primary_valid = not data.is_empty()
	if data.is_empty():
		data = _read_save(save_path + ".bak")
		if not data.is_empty():
			last_notice = "Records recovered from the backup save."
	if data.is_empty():
		last_notice = "Save unreadable. Starting fresh; original files were left untouched."
		settings_changed.emit()
		return false
	unlocked_level = _safe_integer(data["unlocked_level"], 1, LevelCatalog.COUNT)
	var stored_records: Dictionary = data.get("records", {})
	for id in range(1, LevelCatalog.COUNT + 1):
		var raw: Variant = stored_records.get(str(id), {})
		if not raw is Dictionary:
			continue
		var raw_runs: Variant = raw.get("runs", [])
		if not raw_runs is Array:
			continue
		var runs: Array = []
		for candidate in raw_runs:
			if candidate is Dictionary:
				var run := _validated_run(candidate, id)
				if not run.is_empty():
					runs.append(run)
		if runs.is_empty():
			continue
		runs.sort_custom(_faster_run)
		if runs.size() > 10:
			runs.resize(10)
		var clears := _safe_integer(raw.get("clears", runs.size()), runs.size(), 1000000)
		var best_eggs := _safe_integer(raw.get("best_eggs", 0), 0, int(LevelCatalog.get_level(id)["eggs"]))
		for run in runs:
			best_eggs = maxi(best_eggs, int(run["eggs"]))
		records[str(id)] = {"clears": clears, "best_time": float(runs[0]["time"]), "best_eggs": best_eggs, "runs": runs}
		# Existing three-map campaign saves unlock the new night map after a clear.
		unlocked_level = maxi(unlocked_level, mini(id + 1, LevelCatalog.COUNT))
	var stored_settings: Variant = data.get("settings", {})
	if stored_settings is Dictionary:
		for key in settings:
			var value: Variant = stored_settings.get(key, DEFAULT_SETTINGS[key])
			if _is_number(value):
				settings[key] = clampf(float(value), 0.0, 1.0)
	settings_changed.emit()
	return true


func _read_save(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	# A local records file should never need to be megabytes in size.
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null or file.get_length() > 1048576:
		return {}
	var parser := JSON.new()
	if parser.parse(file.get_as_text()) != OK:
		return {}
	var value: Variant = parser.data
	if not value is Dictionary:
		return {}
	if value.get("version") != SAVE_VERSION or not _is_number(value.get("unlocked_level")):
		return {}
	if not value.get("records", {}) is Dictionary:
		return {}
	return value


func _validated_run(value: Dictionary, id: int) -> Dictionary:
	if not _is_number(value.get("time")) or float(value["time"]) <= 0.0:
		return {}
	var info := LevelCatalog.get_level(id)
	var total_eggs: int = info["eggs"]
	var total_chickens: int = info["chickens"]
	return {
		"time": clampf(float(value["time"]), 0.001, 604800.0),
		"eggs": _safe_integer(value.get("eggs", 0), 0, total_eggs),
		"total_eggs": total_eggs,
		"chickens": _safe_integer(value.get("chickens", 0), 0, total_chickens),
		"total_chickens": total_chickens,
		"hearts": _safe_integer(value.get("hearts", 3), 1, 3),
	}


func _is_number(value: Variant) -> bool:
	return (value is int or value is float) and is_finite(float(value))


func _safe_integer(value: Variant, minimum: int, maximum: int) -> int:
	return int(clampf(float(value), float(minimum), float(maximum))) if _is_number(value) else minimum


func _faster_run(a: Dictionary, b: Dictionary) -> bool:
	if float(a["time"]) != float(b["time"]):
		return float(a["time"]) < float(b["time"])
	if int(a["eggs"]) != int(b["eggs"]):
		return int(a["eggs"]) > int(b["eggs"])
	return int(a["chickens"]) > int(b["chickens"])


func _save_failed() -> bool:
	last_notice = "Could not save progress/settings. Changes remain available until you close the game."
	return false
