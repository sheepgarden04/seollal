extends Node

# Night9ContentHelper.gd
# v9 추가 콘텐츠 로드 헬퍼 (기존 파일 덮어쓰기 없음)
# ExtraContentHelper / SupplementContentHelper와 병행 가능

var dialogues_night9: Array = []
var anomalies_night9: Array = []
var rules_night9: Array = []
var flags_night9: Array = []
var logs_night9: Array = []

func _ready() -> void:
	load_night9_content()

func load_night9_content() -> void:
	dialogues_night9 = _load_json("res://data/dialogues_night9.json").get("dialogues", [])
	anomalies_night9 = _load_json("res://data/anomalies_night9.json").get("anomalies", [])
	rules_night9 = _load_json("res://data/rules_night9.json").get("hidden", [])
	flags_night9 = _load_json("res://data/story_flags_night9.json").get("flags", [])
	logs_night9 = _load_json("res://data/logs_night9.json").get("log_entries", [])
	print("Night9 content loaded: dialogues=", dialogues_night9.size(), " anomalies=", anomalies_night9.size())

func get_dialogues_for_day(day: int) -> Array:
	var result: Array = []
	for d in dialogues_night9:
		if d.get("day", 0) == day:
			result.append(d)
	return result

func get_anomalies_for_day_or_later(day: int) -> Array:
	var result: Array = []
	for a in anomalies_night9:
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
