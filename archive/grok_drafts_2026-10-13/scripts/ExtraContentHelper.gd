extends Node

# ExtraContentHelper.gd
# 추가 콘텐츠 로드 헬퍼 (v8, 기존 파일 덮어쓰기 없음)
# SupplementContentHelper와 병행 사용 가능

var dialogues_extra: Array = []
var anomalies_extra: Array = []
var rules_extra: Array = []
var flags_extra: Array = []
var logs_extra: Array = []

func _ready() -> void:
	load_extra_content()

func load_extra_content() -> void:
	dialogues_extra = _load_json("res://data/dialogues_extra.json").get("dialogues", [])
	anomalies_extra = _load_json("res://data/anomalies_extra.json").get("anomalies", [])
	rules_extra = _load_json("res://data/rules_extra.json").get("hidden", [])
	flags_extra = _load_json("res://data/story_flags_extra.json").get("flags", [])
	logs_extra = _load_json("res://data/logs_extra.json").get("log_entries", [])
	print("Extra content loaded: dialogues=", dialogues_extra.size(), " anomalies=", anomalies_extra.size())

func get_dialogues_for_day(day: int) -> Array:
	var result: Array = []
	for d in dialogues_extra:
		if d.get("day", 0) == day:
			result.append(d)
	return result

func get_anomalies_for_day_or_later(day: int) -> Array:
	var result: Array = []
	for a in anomalies_extra:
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
