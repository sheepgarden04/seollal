# 이벤트 기반 이상현상 관리자.
# 장면이 activate(id)를 부르면 data/anomalies.json에 정의된 이상현상을 적용하고,
# 적용 전 기준 상태를 저장했다가 restore(id)로 되돌린다. 무작위 발생은 하지 않는다.
#
# 초안: Grok (2026-12-09, 노션 2026-12-05 리뷰의 "이벤트 기반으로" 권고를 따름)
# 검토·수정: Claude (타입 안전한 속성 접근, 대상 탐색 순서, 테스트)
extends Node

signal anomaly_activated(anomaly_id: String)
signal anomaly_restored(anomaly_id: String)

const DATA_PATH := "res://data/anomalies.json"

var _definitions: Dictionary = {}
var _active: Dictionary = {}      # id -> true
var _baselines: Dictionary = {}   # id -> 적용 전 상태


func _ready() -> void:
	_load_definitions()


func _load_definitions() -> void:
	_definitions.clear()
	if not FileAccess.file_exists(DATA_PATH):
		push_warning("AnomalyManager: %s 없음" % DATA_PATH)
		return
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH))
	if typeof(data) != TYPE_DICTIONARY or not data.has("anomalies"):
		push_warning("AnomalyManager: anomalies.json 형식 오류")
		return
	for a in data["anomalies"]:
		if typeof(a) == TYPE_DICTIONARY and a.has("id"):
			_definitions[str(a["id"])] = a


func has_anomaly(id: String) -> bool:
	return _definitions.has(id)


func is_active(id: String) -> bool:
	return _active.has(id)


func definition(id: String) -> Dictionary:
	return _definitions.get(id, {})


# 장면이 호출한다. 성공하면 true.
func activate(id: String) -> bool:
	if not has_anomaly(id):
		push_warning("AnomalyManager: 없는 이상현상 '%s'" % id)
		return false
	if is_active(id):
		return true
	var def: Dictionary = _definitions[id]
	var target := _find_target(str(def.get("target_path", "")))
	if target == null:
		push_warning("AnomalyManager: '%s'의 대상 노드를 찾을 수 없음" % id)
		return false
	_baselines[id] = _capture_baseline(target, def)
	_apply(target, def)
	_active[id] = true
	anomaly_activated.emit(id)
	return true


func restore(id: String) -> bool:
	if not is_active(id):
		return false
	var target := _find_target(str(definition(id).get("target_path", "")))
	if target == null or not _baselines.has(id):
		return false
	_restore(target, _baselines[id], definition(id))
	_active.erase(id)
	_baselines.erase(id)
	anomaly_restored.emit(id)
	return true


func restore_all() -> void:
	for id in _active.keys().duplicate():
		restore(id)


# 저장/불러오기용
func get_state() -> Dictionary:
	return {"active": _active.keys(), "baselines": _baselines.duplicate(true)}


func load_state(state: Dictionary) -> void:
	_active.clear()
	_baselines.clear()
	for id in state.get("active", []):
		if has_anomaly(str(id)):
			_active[str(id)] = true
	var b: Variant = state.get("baselines", {})
	if typeof(b) == TYPE_DICTIONARY:
		for id in b:
			if _active.has(str(id)):
				_baselines[str(id)] = b[id]


# 지금 장면에서 먼저 찾고, 없으면 루트에서 찾는다 (테스트는 루트에 붙인다)
func _find_target(path: String) -> Node:
	if path == "" or not is_inside_tree():
		return null
	var tree := get_tree()
	for base in [tree.current_scene, tree.root]:
		if base != null:
			var n: Node = base.get_node_or_null(path)
			if n != null:
				return n
	return null


# 효과를 받을 노드: hide_child면 지정한 자식, 아니면 대상 자체
func _effect_node(target: Node, def: Dictionary) -> Node:
	if str(def.get("effect", "hide")) == "hide_child":
		return target.get_node_or_null(str(def.get("child", "")))
	return target


func _capture_baseline(target: Node, def: Dictionary) -> Dictionary:
	var node := _effect_node(target, def)
	if node is Node3D:
		return {"visible": (node as Node3D).visible}
	if node is CanvasItem:
		return {"visible": (node as CanvasItem).visible}
	return {}


func _apply(target: Node, def: Dictionary) -> void:
	var node := _effect_node(target, def)
	if node is Node3D:
		(node as Node3D).visible = false
	elif node is CanvasItem:
		(node as CanvasItem).visible = false


func _restore(target: Node, baseline: Dictionary, def: Dictionary) -> void:
	if not baseline.has("visible"):
		return
	var node := _effect_node(target, def)
	if node is Node3D:
		(node as Node3D).visible = bool(baseline["visible"])
	elif node is CanvasItem:
		(node as CanvasItem).visible = bool(baseline["visible"])
