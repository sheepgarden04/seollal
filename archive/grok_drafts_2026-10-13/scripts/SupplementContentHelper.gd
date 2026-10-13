extends Node

# SupplementContentHelper.gd
# 보충 콘텐츠 로드 헬퍼 (기존 파일 덮어쓰기 없음)
# MidContentHelper / LateContentHelper / FinalContentHelper와 병행 사용 가능

var dialogues_supplement: Array = []
var anomalies_supplement: Array = []
var rules_supplement: Array = []
var flags_supplement: Array = []
var logs_supplement: Array = []

func _ready() -> void:
	load_supplement_content()

func load_supplement_content() -> void:
	dialogues_supplement = _load_json("res://data/dialogues_supplement.json").get("dialogues", [])
	anomalies_supplement = _load_json("res://data/anomalies_supplement.json").get("anomalies", [])
	rules_supplement = _load_json("res://data/rules_supplement.json").get("hidden", [])
	flags_supplement = _load_json("res://data/story_flags_supplement.json").get("flags", [])
	logs_supplement = _load_json("res://data/logs_supplement.json").get("log_entries", [])
	print("Supplement content loaded: dialogues=", dialogues_supplement.size(), " anomalies=", anomalies_supplement.size())

func get_dialogues_for_day(day: int) -> Array:
	var result: Array = []
	for d in dialogues_supplement:
		if d.get("day", 0) == day:
			result.append(d)
	return result

func get_anomalies_for_day_or_later(day: int) -> Array:
	var result: Array = []
	for a in anomalies_supplement:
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
