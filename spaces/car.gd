# 차 안 (오프닝). 차는 제자리에 있고 바깥 풍경(Scenery)이 뒤로 흘러간다. (노션 「프로젝트 구조 v2」 car.tscn)
# 앞쪽은 -Z. 자식: WorldEnvironment, Sun, Interior, Scenery(흘러가는 조각들), Gate(마을 입구 장승), Markers, Audio
class_name Car
extends Node3D

const LOOP_LENGTH := 120.0   # 풍경 조각이 이 길이마다 되풀이된다

@export var speed := 11.0    # m/s, 시골길 약 40km/h

var _target_speed := 11.0


func _ready() -> void:
	_target_speed = speed
	set_gate_visible(false)


func _process(delta: float) -> void:
	speed = move_toward(speed, _target_speed, 4.0 * delta)
	if speed <= 0.0:
		return
	for piece in $Scenery.get_children():
		var p := piece as Node3D
		p.position.z += speed * delta
		if p.position.z > LOOP_LENGTH * 0.5:
			p.position.z -= LOOP_LENGTH


func set_target_speed(value: float) -> void:
	_target_speed = maxf(value, 0.0)


# 바로 멈춘다 (화면이 검을 때 장면을 바꾸는 데 쓴다)
func stop_now() -> void:
	speed = 0.0
	_target_speed = 0.0


# 마을 입구: 장승과 이장이 차 오른쪽 창 밖에 선다
func set_gate_visible(visible_now: bool) -> void:
	$Gate.visible = visible_now


func marker(marker_name: String) -> Marker3D:
	return $Markers.get_node(marker_name) as Marker3D
