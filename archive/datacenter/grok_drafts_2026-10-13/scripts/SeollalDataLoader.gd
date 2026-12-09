extends Node
class_name SeollalDataLoader

## Loads Seollal-themed JSON data (arrays) for day1 prototype.
## Separate from DataLoader because seollal/*.json are top-level Arrays.
## Uses clean versions to avoid typos from earlier protos.

var anomalies: Array = []
var dialogues: Array = []
var logs: Array = []
var rules: Array = []

var oneshots: Dictionary = {}  # session-only for now

func _ready() -> void:
	load_all()
	print("SeollalDataLoader: loaded anomalies=", anomalies.size(), " dialogues=", dialogues.size(), " logs=", logs.size(), " rules=", rules.size())

func load_all() -> void:
	anomalies = _load_array("res://data/seollal/anomalies_proto_clean.json")
	dialogues = _load_array("res://data/seollal/dialogues_proto.json")
	logs = _load_array("res://data/seollal/logs_proto.json")
	rules = _load_array("res://data/seollal/rules_proto_clean.json")

func _load_array(path: String) -> Array:
	if not FileAccess.file_exists(path):
		push_error("Seollal file not found: " + path)
		return []
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		push_error("Failed to open: " + path)
		return []
	var text := file.get_as_text()
	file.close()
	var data = JSON.parse_string(text)
	if data == null or not data is Array:
		push_error("JSON parse failed or not Array: " + path)
		return []
	return data

func get_day1_anomalies() -> Array:
	return anomalies.filter(func(a): return a.get("day", 0) == 1)

func get_dialogue(id: String) -> Dictionary:
	for d in dialogues:
		if d.get("id") == id:
			return d
	return {}

func get_log(id: String) -> Dictionary:
	for l in logs:
		if l.get("id") == id:
			return l
	return {}

func get_anomalies_by_trigger(trigger: String) -> Array:
	return anomalies.filter(func(a): return a.get("trigger") == trigger)

func mark_oneshot(id: String) -> void:
	oneshots[id] = true

func is_oneshot_done(id: String) -> bool:
	return oneshots.get(id, false)
