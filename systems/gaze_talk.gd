# 플레이어 Camera3D 아래 RayCast3D에 붙인다. 대상은 Metadata speaker_id를 가진 몸체.
# 누군가를 1.5초 바라보면 looked_long 을 한 번 보낸다. (노션 「프로토타입 대본 — 1일차 저녁」 바라보기 대사)
class_name GazeTalk
extends RayCast3D

signal looked_long(speaker_id: String)

const LOOK_SECONDS := 1.1
const ASSIST_ANGLE := 0.09   # 사람 머리를 정확히 겨누지 않아도 된다 (라디안)

@export var reach := 6.0

var _current := ""
var _time := 0.0
var _done: Array[String] = []


func _ready() -> void:
	target_position = Vector3(0, 0, -reach)
	enabled = true


func _physics_process(delta: float) -> void:
	var player := get_parent().get_parent() as Player
	if player and player.input_locked:
		_time = 0.0
		return
	var id := current_target()
	if id == "":
		# 한두 프레임 빗나가도 처음부터 다시 세지 않는다
		_time = maxf(_time - delta * 2.0, 0.0)
		return
	if id != _current:
		_current = id
		_time = 0.0
		return
	if _done.has(id):
		return
	_time += delta
	if _time >= LOOK_SECONDS:
		_done.append(id)
		looked_long.emit(id)


func current_target() -> String:
	if is_colliding():
		var hit := get_collider()
		if hit and hit.has_meta("speaker_id"):
			return str(hit.get_meta("speaker_id"))
	if not is_inside_tree():
		return ""
	var space := get_world_3d().direct_space_state
	for offset in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
		var dir := (global_basis * Basis.from_euler(Vector3(offset.y * ASSIST_ANGLE, offset.x * ASSIST_ANGLE, 0)) * Vector3(0, 0, -1)).normalized()
		var q := PhysicsRayQueryParameters3D.create(global_position, global_position + dir * reach, collision_mask)
		var player := get_parent().get_parent() as CollisionObject3D
		if player:
			q.exclude = [player.get_rid()]
		var r := space.intersect_ray(q)
		if not r.is_empty() and r["collider"].has_meta("speaker_id"):
			return str(r["collider"].get_meta("speaker_id"))
	return ""


# 장면이 바뀌어 같은 사람을 다시 바라봐도 대사가 나오게 할 때
func reset_done() -> void:
	_done.clear()
	_current = ""
	_time = 0.0
