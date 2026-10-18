# 할아버지. 항상 별도 노드로 둔다. (노션 「구현 초안 — 1일차 저녁」, 「프로젝트 구조 v2」)
# 원칙: 발소리 없음, 물건을 만지지 않음, 문은 항상 이미 열려 있음.
# 에필로그의 「할아버지를 뺀 다시보기」는 같은 장면에서 이 노드만 끄면 된다.
class_name Grandpa
extends Person

const SNAP_SECONDS := 0.12   # 「고개 훽」


# 다시보기(할아버지를 뺀 장면)용
func set_hidden_for_replay(hidden: bool) -> void:
	visible = not hidden
	hitbox.process_mode = Node.PROCESS_MODE_DISABLED if hidden else Node.PROCESS_MODE_INHERIT
	for child in hitbox.get_children():
		if child is CollisionShape3D:
			child.disabled = hidden


# 몸은 그대로, 고개만 재빠르게 돌려 플레이어를 본다
func snap_look_at(target: Vector3) -> Tween:
	return turn_head_to(target, SNAP_SECONDS)


# 걸어 나간 뒤 사라진다 (발소리는 내지 않는다 — AudioStreamPlayer를 두지 않는다)
func walk_out(pos: Vector3, seconds: float) -> void:
	await walk_to(pos, seconds)
	set_hidden_for_replay(true)
