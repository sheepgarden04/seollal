# 자동 로드 이름: Lines
# 모든 대사와 화면 문구를 res://data/lines_ko.json 한 곳에서 읽는다.
# 사용자가 코드를 몰라도 이 파일만 고치면 대사가 바뀐다. (노션 「프로젝트 구조 v2」)
extends Node

const PATH := "res://data/lines_ko.json"

var _lines: Dictionary = {}
var _ui: Dictionary = {}


func _ready() -> void:
	reload()


func reload() -> bool:
	var file := FileAccess.open(PATH, FileAccess.READ)
	if file == null:
		push_error("Lines: %s 을(를) 열 수 없습니다." % PATH)
		return false
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("Lines: %s 의 JSON 형식이 잘못됐습니다." % PATH)
		return false
	_lines = parsed.get("lines", {})
	_ui = parsed.get("ui", {})
	return true


func has_line(id: String) -> bool:
	return _lines.has(id)


func speaker(id: String) -> String:
	return str(_lines.get(id, {}).get("speaker", ""))


func text(id: String) -> String:
	if not _lines.has(id):
		push_warning("Lines: 없는 대사 id '%s'" % id)
		return "[%s]" % id
	return str(_lines[id].get("text", ""))


func ui(id: String) -> String:
	if not _ui.has(id):
		push_warning("Lines: 없는 화면 문구 id '%s'" % id)
		return "[%s]" % id
	return str(_ui[id])


func line_ids() -> Array:
	return _lines.keys()


func ui_ids() -> Array:
	return _ui.keys()
