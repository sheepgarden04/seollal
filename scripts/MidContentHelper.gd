extends Node

# MidContentHelper.gd
# 중반~후반 추가 콘텐츠 로드 헬퍼 (기존 파일 덮어쓰지 않음)
# LateContentHelper / FinalContentHelper와 병행 사용 가능

var dialogues_mid: Array = []
var anomalies_mid: Array = []
var rules_mid: Dictionary = {}
var flags_mid: Array = []
var logs_mid: Array = []

func _ready() -> void:
	load_mid_content()

func load_mid_content() -> void:
	dialogues_mid = _load_json("res://data/dialogues_mid.json").get("dialogues", [])
	anomalies_mid = _load_json("res://data/anomalies_mid.json").get("anomalies", [])
	rules_mid = _load_json("res://data/rules_mid.json").get("hidden", {})
	flags_mid = _load_json("res://data/story_flags_mid.json").get("flags", [])
	logs_mid = _load_json("res://data/logs_mid.json").get("log_entries", [])
	print("Mid content loaded: dialogues=", dialogues_mid.size(), " anomalies=", anomalies_mid.size())

func get_dialogues_for_day(day: int) -> Array:
	var result: Array = []
	for d in dialogues_mid:
		if d.get("day", 0) == day:
			result.append(d)
	return result

func get_anomalies_above_intensity(threshold: float) -> Array:
	var result: Array = []
	for a in anomalies_mid:
		if a.get("intensity", 0.0) >= threshold:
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
