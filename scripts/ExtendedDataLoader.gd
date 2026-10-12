extends Node
class_name ExtendedDataLoader

## Optional loader that merges base + additional JSON files.
## Use this instead of (or in addition to) DataLoader if you want the extended content.

var base_loader: DataLoader

func _ready() -> void:
	if base_loader == null:
		base_loader = DataLoader.new()
		add_child(base_loader)

func load_merged_anomalies() -> Array:
	var base = base_loader.get_anomalies()
	var extra1 = _load_array("res://data/anomalies_extended.json", "anomalies")
	var extra2 = _load_array("res://data/anomalies_additional.json", "anomalies")
	return base + extra1 + extra2

func load_merged_dialogues() -> Array:
	var base = base_loader.dialogues_data.get("dialogues", [])
	var extra1 = _load_array("res://data/dialogues_additional.json", "dialogues")
	var extra2 = _load_array("res://data/dialogues_day4_5.json", "dialogues")
	return base + extra1 + extra2

func load_merged_flags() -> Array:
	var base = base_loader.story_flags_data.get("flags", [])
	var extra1 = _load_array("res://data/story_flags_extended.json", "flags")
	var extra2 = _load_array("res://data/story_flags_additional.json", "flags")
	return base + extra1 + extra2

func _load_array(path: String, key: String) -> Array:
	if not FileAccess.file_exists(path):
		return []
	var file := FileAccess.open(path, FileAccess.READ)
	var json := JSON.new()
	var err := json.parse(file.get_as_text())
	if err != OK:
		return []
	return json.data.get(key, [])
