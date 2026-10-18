# 부모 노드(인물)가 대상(플레이어)의 뒤를 일정 거리를 두고 따라오게 한다. 골목에서 친구가 같이 걷는 데 쓴다.
# 길찾기 없이 직선으로 따라오므로 좁은 골목처럼 막힘이 없는 곳에서만 쓴다.
extends Node

@export var target: Node3D
@export var keep_distance := 1.4
@export var speed := 2.4
@export var active := false


func _physics_process(delta: float) -> void:
	var body := get_parent() as Node3D
	if not active or body == null or target == null or not is_instance_valid(target):
		return
	var to_target := target.global_position - body.global_position
	to_target.y = 0.0
	var distance := to_target.length()
	if distance < 0.01:
		return
	body.look_at(Vector3(target.global_position.x, body.global_position.y, target.global_position.z), Vector3.UP)
	if distance > keep_distance:
		var step := minf(speed * delta, distance - keep_distance)
		body.global_position += to_target / distance * step
