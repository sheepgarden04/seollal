# 애니메이션이 있는 모델(뼈대)에서 고개 돌리기·팔 가리키기를 애니메이션 위에 얹는다.
# Person의 Head 노드 회전(turn_head_to가 돌린다)을 머리 뼈에 옮기고,
# point_target이 있으면 오른팔 뼈를 그쪽으로 든다.
class_name BoneLook
extends SkeletonModifier3D

@export var head_node: Node3D
@export var head_bone := "Head"
@export var neck_bone := "neck"
@export var arm_bone := "RightArm"
var point_target: Variant = null   # Vector3 (월드) 또는 null
var head_tilt_degrees := 0.0   # 고개를 옆으로 살짝 기울인다 (할아버지: 섬뜩하게)
var neck_stretch := 0.0        # 목을 이만큼(m) 늘인다


func _process_modification() -> void:
	var skel := get_skeleton()
	if skel == null:
		return
	# 고개: Head 노드의 회전(캐릭터 기준)을 목·머리에 나눠 준다
	if head_node:
		var q := head_node.quaternion
		var root_q := _person_to_skeleton(skel).get_rotation_quaternion()
		var turn := root_q * q * root_q.inverse()   # 캐릭터 기준 → 스켈레톤 기준
		_rotate_bone_global(skel, skel.find_bone(neck_bone), Quaternion.IDENTITY.slerp(turn, 0.35))
		_rotate_bone_global(skel, skel.find_bone(head_bone), Quaternion.IDENTITY.slerp(turn, 0.65))
	if neck_stretch > 0.0:
		var hi := skel.find_bone(head_bone)
		if hi >= 0:
			var gp := skel.get_bone_global_pose(hi)
			var up := (gp.origin - skel.get_bone_global_pose(skel.find_bone(neck_bone)).origin).normalized()
			gp.origin += up * neck_stretch / skel.global_basis.get_scale().y
			skel.set_bone_global_pose(hi, gp)
	if head_tilt_degrees != 0.0:
		var hi := skel.find_bone(head_bone)
		if hi >= 0:
			var fwd := _person_to_skeleton(skel) * Vector3.FORWARD
			_rotate_bone_global(skel, hi, Quaternion(fwd.normalized(), deg_to_rad(head_tilt_degrees)))
	if point_target != null:
		var idx := skel.find_bone(arm_bone)
		if idx >= 0:
			var gp := skel.get_bone_global_pose(idx)
			var child := -1
			for c in skel.get_bone_children(idx):
				child = c
				break
			if child >= 0:
				var dir_now := (skel.get_bone_global_pose(child).origin - gp.origin).normalized()
				var target_local: Vector3 = skel.global_transform.affine_inverse() * (point_target as Vector3)
				var dir_want := (target_local - gp.origin).normalized()
				_rotate_bone_global(skel, idx, Quaternion(dir_now, dir_want))


func _person_to_skeleton(skel: Skeleton3D) -> Basis:
	# 스켈레톤에서 Person(캐릭터 루트)까지의 회전 (모델을 180도 돌려 붙였으므로)
	if head_node and head_node.get_parent() is Node3D:
		var person := head_node.get_parent() as Node3D
		return (skel.global_basis.inverse() * person.global_basis).orthonormalized()
	return Basis.IDENTITY


func _rotate_bone_global(skel: Skeleton3D, idx: int, q: Quaternion) -> void:
	if idx < 0:
		return
	var gp := skel.get_bone_global_pose(idx)
	gp.basis = Basis(q) * gp.basis
	skel.set_bone_global_pose(idx, gp)
