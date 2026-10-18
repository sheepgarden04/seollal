# 플레이어 Camera3D 아래 RayCast3D에 붙인다. 대상은 Metadata speaker_id를 가진 몸체.
# 누군가를 1.5초 바라보면 looked_long 을 한 번 보낸다. (노션 「프로토타입 대본 — 1일차 저녁」 바라보기 대사)
class_name GazeTalk
extends RayCast3D

signal looked_long(speaker_id: String)

const LOOK_SECONDS := 1.5

@export var reach := 6.0

var _current := ""
var _time := 0.0
var _done: Array[String] = []


func _ready() -> void:
	target_position = Vector3(0, 0, -reach)
	enabled = true


func _physics_process(delta: float) -> void:
	var id := current_target()
	if id != _current:
		_current = id
		_time = 0.0
		return
	if id == "" or _done.has(id):
		return
	_time += delta
	if _time >= LOOK_SECONDS:
		_done.append(id)
		looked_long.emit(id)


func current_target() -> String:
	if not is_colliding():
		return ""
	var hit := get_collider()
	if hit and hit.has_meta("speaker_id"):
		return str(hit.get_meta("speaker_id"))
	return ""


# 장면이 바뀌어 같은 사람을 다시 바라봐도 대사가 나오게 할 때
func reset_done() -> void:
	_done.clear()
	_current = ""
	_time = 0.0
