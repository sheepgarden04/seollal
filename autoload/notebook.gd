# 자동 로드 이름: Notebook
# 들은 것은 자동으로 적힌다. 플레이어는 쓰지 않고 읽기만 한다. (노션 「수첩 시스템 설계」)
# - 항목은 「규칙」 / 「들은 말」 / 「본 것」 세 종류이고, 모두 출처와 시점이 붙는다
# - 서로 부딪히는 항목이 둘 다 적히면 conflict_found 를 보낸다. 어느 쪽이 맞는지는 알려주지 않는다
# - 플레이어가 할 수 있는 유일한 조작은 「의심」 표시 (결말 판정에는 쓰지 않는다)
extends Node

signal entry_added(entry: Dictionary)
signal conflict_found(a_id: String, b_id: String)
signal changed

const CATALOG_PATH := "res://data/notebook_entries.json"
const KINDS := ["규칙", "들은 말", "본 것"]

var entries: Array[Dictionary] = []
var _catalog: Dictionary = {}


func _ready() -> void:
	load_catalog()


func load_catalog() -> bool:
	_catalog.clear()
	var file := FileAccess.open(CATALOG_PATH, FileAccess.READ)
	if file == null:
		push_error("Notebook: %s 을(를) 열 수 없습니다." % CATALOG_PATH)
		return false
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if typeof(parsed) != TYPE_DICTIONARY or typeof(parsed.get("entries")) != TYPE_ARRAY:
		push_error("Notebook: %s 형식이 잘못됐습니다." % CATALOG_PATH)
		return false
	for e in parsed["entries"]:
		_catalog[e["id"]] = e
	return true


func catalog_ids() -> Array:
	return _catalog.keys()


# 카탈로그에 정의된 항목을 id로 적는다
func add(id: String) -> bool:
	if not _catalog.has(id):
		push_warning("Notebook: 카탈로그에 없는 항목 '%s'" % id)
		return false
	return add_entry(_catalog[id])


func add_entry(entry: Dictionary) -> bool:
	var id := str(entry.get("id", ""))
	if id == "" or has_entry(id):
		return false
	var copy := entry.duplicate(true)
	copy["doubted"] = bool(copy.get("doubted", false))
	entries.append(copy)
	entry_added.emit(copy)
	for other_id in copy.get("conflicts_with", []):
		if has_entry(other_id):
			conflict_found.emit(id, other_id)
	changed.emit()
	return true


func has_entry(id: String) -> bool:
	return _index_of(id) != -1


func get_entry(id: String) -> Dictionary:
	var i := _index_of(id)
	return entries[i] if i != -1 else {}


# 지금 수첩에 함께 적혀 있는, 이 항목과 부딪히는 항목 id들
func conflicts_of(id: String) -> Array:
	var result: Array = []
	var entry := get_entry(id)
	for other_id in entry.get("conflicts_with", []):
		if has_entry(other_id):
			result.append(other_id)
	# 반대쪽에만 적혀 있어도 부딪힘으로 본다
	for e in entries:
		if e["id"] != id and id in e.get("conflicts_with", []) and not result.has(e["id"]):
			result.append(e["id"])
	return result


func set_doubted(id: String, doubted: bool) -> void:
	var i := _index_of(id)
	if i == -1:
		return
	entries[i]["doubted"] = doubted
	changed.emit()


func clear() -> void:
	entries.clear()
	changed.emit()


# 저장 파일에서 불러온 (이미 검증된) 항목으로 바꾼다
func restore(saved: Array) -> void:
	entries.clear()
	for e in saved:
		entries.append((e as Dictionary).duplicate(true))
	changed.emit()


# 에필로그 반전 연출용: 「할아버지 (혼잣말)」 출처를 모두 「(아무도 없음)」으로 바꾼다
func reveal_grandpa() -> void:
	for e in entries:
		if str(e.get("source", "")).begins_with("할아버지"):
			e["source"] = "(아무도 없음)"
	changed.emit()


func _index_of(id: String) -> int:
	for i in entries.size():
		if entries[i].get("id", "") == id:
			return i
	return -1
