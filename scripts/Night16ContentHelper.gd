extends Node
class_name Night16ContentHelper

## Helper to load and filter Night 16 additional content.
## Use alongside existing DataLoader / Night15ContentHelper.

var dialogues: Array = []
var anomalies: Array = []
var rules: Dictionary = {}
var story_flags: Array = []
var logs: Array = []

func _ready() -> void:
	load_all()

func load_all() -> void:
	dialogues = _load_array("res://data/dialogues_night16.json", "dialogues")
	anomalies = _load_array("res://data/anomalies_night16.json", "anomalies")
	rules = _load_dict("res://data/rules_night16.json")
	story_flags = _load_array("res://data/story_flags_night16.json", "flags")
	logs = _load_array("res://data/logs_night16.json", "logs")

func _load_array(path: String, key: String) -> Array:
	var data := _load_json(path)
	return data.get(key, [])

func _load_dict(path: String) -> Dictionary:
	return _load_json(path)

func _load_json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		push_warning("Night16 file not found: " + path)
		return {}
	var file := FileAccess.open(path, FileAccess.READ)
	var json := JSON.new()
	var err := json.parse(file.get_as_text())
	if err != OK:
		push_error("JSON parse error in " + path)
		return {}
	return json.data

func get_dialogues_for_day(day: int) -> Array:
	var result: Array = []
	for d in dialogues:
		if d.get("day", 0) == day:
			result.append(d)
	return result

func get_anomalies_for_day(day: int) -> Array:
	var result: Array = []
	for a in anomalies:
		if a.get("day_min", 1) <= day:
			result.append(a)
	return result

func get_official_rules() -> Array:
	return rules.get("official", [])

func get_person_rules() -> Array:
	return rules.get("person_examples", [])

func get_discovered_rules() -> Array:
	return rules.get("discovered_examples", [])

func get_flags_for_day(day: int) -> Array:
	var result: Array = []
	for f in story_flags:
		if f.get("day", 0) <= day:
			result.append(f)
	return result
