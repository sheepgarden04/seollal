extends Node

# Night10ContentHelper.gd
# v10 추가 콘텐츠 로드 헬퍼 (기존 파일 덮어쓰기 없음)
# Night9ContentHelper / ExtraContentHelper 등과 병행 가능

var dialogues_night10: Array = []
var anomalies_night10: Array = []
var rules_night10: Array = []
var flags_night10: Array = []
var logs_night10: Array = []

func _ready() -> void:
	load_night10_content()

func load_night10_content() -> void:
	dialogues_night10 = _load_json("res://data/dialogues_night10.json").get("dialogues", [])
	anomalies_night10 = _load_json("res://data/anomalies_night10.json").get("anomalies", [])
	rules_night10 = _load_json("res://data/rules_night10.json").get("hidden", [])
	flags_night10 = _load_json("res://data/story_flags_night10.json").get("flags", [])
	logs_night10 = _load_json("res://data/logs_night10.json").get("log_entries", [])
	print("Night10 content loaded: dialogues=", dialogues_night10.size(), " anomalies=", anomalies_night10.size())

func get_dialogues_for_day(day: int) -> Array:
	var result: Array = []
	for d in dialogues_night10:
		if d.get("day", 0) == day:
			result.append(d)
	return result

func get_anomalies_for_day_or_later(day: int) -> Array:
	var result: Array = []
	for a in anomalies_night10:
		if a.get("day_min", 0) <= day:
			result.append(a)
	return result

func _load_json(path: String) -> Dictionary:
	var file = FileAccess.open(path, FileAccess.READ)
	if file == null:
		push_error("Failed to load: " + path)
		return {}
	var json = JSON.parse_string(file.get_as_text())
	file.close()
	if json == null:
		push_error("JSON parse failed: " + path)
		return {}
	return json
