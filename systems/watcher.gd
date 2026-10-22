# 말없이 쳐다보는 마을 사람. Person 아래 자식 Node로 붙인다.
# 원안 「분위기가 조금 음산하고 이상하다」 + 사용자 지시(2026-10-22) 「일상인데 뭔가 소름 돋는」. 🟡 제안
# - 플레이어가 가까이(range) 있으면 고개를 천천히 돌려 따라 본다.
# - 플레이어가 똑바로 쳐다보면 잠깐 버티다가 고개를 돌린다. 시선을 떼면 다시 본다.
# - 아무 말도, 소리도 내지 않는다. 다가가도 반응하지 않는다.
extends Node

@export var range := 28.0
@export var stare_back_seconds := 1.2    # 플레이어가 이만큼 쳐다보면 고개를 돌린다
@export var look_away_seconds := 3.5     # 고개를 돌린 채 버티는 시간
@export var head_limit_degrees := 110.0

var person: Node3D
var _stared := 0.0
var _away := 0.0


func _ready() -> void:
	person = get_parent() as Node3D


func _process(delta: float) -> void:
	if person == null or not person.visible:
		return
	var player := get_tree().get_first_node_in_group("player") as Node3D
	if player == null:
		return
	var cam: Camera3D = player.get("camera")
	if cam == null:
		return
	var head: Node3D = person.get_node("Head")
	var eye := cam.global_position
	if head.global_position.distance_to(eye) > range:
		_turn_head(0.0, delta, 1.5)
		return
	# 플레이어가 이쪽을 보고 있나
	var to_me := (head.global_position - eye).normalized()
	var looked_at := (-cam.global_basis.z).dot(to_me) > 0.985
	if _away > 0.0:
		_away -= delta
		_turn_head(_away_angle(), delta, 2.5)
		return
	if looked_at:
		_stared += delta
		if _stared >= stare_back_seconds:
			_stared = 0.0
			_away = look_away_seconds
	else:
		_stared = maxf(_stared - delta, 0.0)
	_turn_head(_angle_to(eye), delta, 1.2)


func is_watching() -> bool:
	return _away <= 0.0


func _angle_to(target: Vector3) -> float:
	var local := person.global_transform.affine_inverse() * target
	return clampf(atan2(-local.x, -local.z), -deg_to_rad(head_limit_degrees), deg_to_rad(head_limit_degrees))


func _away_angle() -> float:
	return deg_to_rad(70.0) * signf(person.get_instance_id() % 2 - 0.5)


# 천천히, 일정한 속도로 돌린다 (사람이 아니라 기계처럼 보이게)
func _turn_head(angle: float, delta: float, speed: float) -> void:
	var head: Node3D = person.get_node("Head")
	head.rotation.y = move_toward(head.rotation.y, angle, speed * delta)
