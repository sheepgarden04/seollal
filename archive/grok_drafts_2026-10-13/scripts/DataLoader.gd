extends Node
class_name DataLoader

## Loads JSON data files for rules, anomalies, dialogues, etc.

var rules_data: Dictionary = {}
var anomalies_data: Dictionary = {}
var dialogues_data: Dictionary = {}
var story_flags_data: Dictionary = {}

func _ready() -> void:
	load_all()

func load_all() -> void:
	rules_data = _load_json("res://data/rules.json")
	anomalies_data = _load_json("res://data/anomalies.json")
	dialogues_data = _load_json("res://data/dialogues.json")
	story_flags_data = _load_json("res://data/story_flags.json")

func _load_json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		push_warning("File not found: " + path)
		return {}
	var file := FileAccess.open(path, FileAccess.READ)
	var json := JSON.new()
	var err := json.parse(file.get_as_text())
	if err != OK:
		push_error("JSON parse error in " + path)
		return {}
	return json.data

func get_official_rules() -> Array:
	return rules_data.get("official", [])

func get_anomalies() -> Array:
	return anomalies_data.get("anomalies", [])

func get_dialogue(id: String) -> Dictionary:
	var dialogues: Array = dialogues_data.get("dialogues", [])
	for d in dialogues:
		if d.get("id") == id:
			return d
	return {}
