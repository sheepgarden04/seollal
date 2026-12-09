extends Node
class_name LateContentHelper

## Helper for loading and filtering late-game content (day 4-5).
## Connect to GameProgress or AnomalyManager as needed.

func load_late_dialogues() -> Array:
	return _load_array("res://data/dialogues_late.json", "dialogues")

func load_late_anomalies() -> Array:
	return _load_array("res://data/anomalies_late.json", "anomalies")

func load_late_flags() -> Array:
	return _load_array("res://data/story_flags_late.json", "flags")

func load_late_logs() -> Array:
	return _load_array("res://data/logs_late.json", "log_entries")

func get_dialogues_for_day(day: int) -> Array:
	var all = load_late_dialogues()
	var result: Array = []
	for d in all:
		if d.get("day", 0) == day:
			result.append(d)
	return result

func get_anomalies_for_day(day: int) -> Array:
	var all = load_late_anomalies()
	var result: Array = []
	for a in all:
		if a.get("day_min", 0) <= day:
			result.append(a)
	return result

func _load_array(path: String, key: String) -> Array:
	if not FileAccess.file_exists(path):
		return []
	var file := FileAccess.open(path, FileAccess.READ)
	var json := JSON.new()
	var err := json.parse(file.get_as_text())
	if err != OK:
		return []
	return json.data.get(key, [])
