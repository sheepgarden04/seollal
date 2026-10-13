# 「달라진 것 찾기」 이상 현상을 적용하고 복구한다. 사건 컨트롤러의 상태는 건드리지 않는다.
# 기준: 노션 「GameProgress · AnomalyManager 설계 초안 v0.1」, GPT 「AnomalyManager 첫 테스트 계약」
# - 지금은 chair_facing_door 하나만 고정 적용한다. 무작위 선택은 아직 켜지 않는다.
# - 기준 회전은 적용 전에 한 번만 캡처하고, 항상 기준값에서 목표값을 계산한다 (누적 금지)
# - 대상이 없으면 경고만 남기고 게임 진행은 막지 않는다
extends Node

signal anomaly_applied(anomaly_id: String)
signal anomaly_restored(anomaly_id: String)

const CHAIR_FACING_DOOR := "chair_facing_door"
const CHAIR_OFFSET_DEGREES := Vector3(0.0, 25.0, 0.0)

@export var enabled := false   # 3일차 핵심 루프 검증이 끝날 때까지 꺼 둔다
@export var chair: Node3D
@export var test_anomaly_ids: Array[String] = [CHAIR_FACING_DOOR]

var _chair_baseline_degrees := Vector3.ZERO
var _chair_baseline_captured := false
var _applied: Array[String] = []


func _ready() -> void:
	# 씬이 새로 로드될 때마다 이상 현상이 없는 원래 회전을 기준으로 잡는다
	capture_baselines()
	if enabled:
		apply_test_anomalies()


func capture_baselines() -> void:
	if chair != null and is_instance_valid(chair) and not _chair_baseline_captured:
		_chair_baseline_degrees = chair.rotation_degrees
		_chair_baseline_captured = true


func apply_test_anomalies() -> Array[String]:
	var applied_now: Array[String] = []
	for anomaly_id in test_anomaly_ids:
		if apply(anomaly_id):
			applied_now.append(anomaly_id)
	return applied_now


func apply(anomaly_id: String) -> bool:
	match anomaly_id:
		CHAIR_FACING_DOOR:
			if chair == null or not is_instance_valid(chair):
				push_warning("AnomalyManager: chair_facing_door 건너뜀 — 의자가 연결되지 않았습니다.")
				return false
			capture_baselines()
			chair.rotation_degrees = _chair_baseline_degrees + CHAIR_OFFSET_DEGREES
		_:
			push_warning("AnomalyManager: 아직 구현하지 않은 이상 현상 '%s'" % anomaly_id)
			return false
	if not _applied.has(anomaly_id):
		_applied.append(anomaly_id)
	anomaly_applied.emit(anomaly_id)
	return true


func restore(anomaly_id: String) -> bool:
	match anomaly_id:
		CHAIR_FACING_DOOR:
			if chair == null or not is_instance_valid(chair) or not _chair_baseline_captured:
				push_warning("AnomalyManager: chair_facing_door 복구 건너뜀 — 의자 또는 기준값이 없습니다.")
				return false
			chair.rotation_degrees = _chair_baseline_degrees
		_:
			return false
	_applied.erase(anomaly_id)
	anomaly_restored.emit(anomaly_id)
	return true


func restore_all() -> void:
	for anomaly_id in _applied.duplicate():
		restore(anomaly_id)


func applied_ids() -> Array[String]:
	return _applied.duplicate()
