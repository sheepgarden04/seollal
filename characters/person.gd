# 공통 인물. 로우폴리 회색 상자 단계라 몸통·머리는 기본 도형이고 옷 색만 바꾼다.
# 앞쪽은 -Z 방향이다. 자식: Body(MeshInstance3D), Head(Node3D, 그 아래 HeadMesh), Hitbox(StaticBody3D)
# (노션 「프로젝트 구조 v2」 family_member.tscn, 「개발 로드맵 v2」 인물 단순화)
class_name Person
extends Node3D

@export var speaker_id := ""
@export var outfit_color := Color(0.45, 0.45, 0.5)
@export var seated := false: set = set_seated
@export var lying := false: set = set_lying

const STANDING_BODY_Y := 0.75
const SEATED_BODY_Y := 0.45
const STANDING_HEAD_Y := 1.62
const SEATED_HEAD_Y := 1.05

@onready var body: MeshInstance3D = $Body
@onready var head: Node3D = $Head
@onready var hitbox: StaticBody3D = $Hitbox


func _ready() -> void:
	if speaker_id != "":
		hitbox.set_meta("speaker_id", speaker_id)
	var material := StandardMaterial3D.new()
	material.albedo_color = outfit_color
	body.material_override = material
	_apply_pose()


func set_seated(value: bool) -> void:
	seated = value
	if is_inside_tree():
		_apply_pose()


func set_lying(value: bool) -> void:
	lying = value
	if is_inside_tree():
		_apply_pose()


func _apply_pose() -> void:
	if lying:
		# 이불 속에 누워 있다: 몸을 눕히고 머리는 -Z 쪽 바닥에
		body.position = Vector3(0, 0.22, 0.1)
		body.rotation_degrees = Vector3(90, 0, 0)
		body.scale.y = 1.0
		head.position = Vector3(0, 0.2, -0.75)
		return
	body.rotation_degrees = Vector3.ZERO
	body.position = Vector3(0, SEATED_BODY_Y if seated else STANDING_BODY_Y, 0)
	body.scale.y = 0.6 if seated else 1.0
	head.position = Vector3(0, SEATED_HEAD_Y if seated else STANDING_HEAD_Y, 0)
	hitbox.position.y = 0.0


# 상호작용 가능하게 만들거나 끈다 (interact_id가 빈 문자열이면 끈다)
func set_interaction(interact_id: String, label: String = "") -> void:
	if interact_id == "":
		hitbox.remove_meta("interact_id")
		hitbox.remove_meta("interact_label")
		return
	hitbox.set_meta("interact_id", interact_id)
	hitbox.set_meta("interact_label", label)


# 바라보기 대상에서 빼거나 다시 넣는다
func set_gaze_enabled(enabled: bool) -> void:
	if enabled and speaker_id != "":
		hitbox.set_meta("speaker_id", speaker_id)
	elif hitbox.has_meta("speaker_id"):
		hitbox.remove_meta("speaker_id")


func place(at: Vector3, yaw_degrees: float) -> void:
	global_position = at
	rotation = Vector3(0.0, deg_to_rad(yaw_degrees), 0.0)
	head.rotation = Vector3.ZERO


# 고개만 target 쪽으로 돌린다. seconds가 짧을수록 갑작스럽다.
func turn_head_to(target: Vector3, seconds: float) -> Tween:
	var local_target := global_transform.affine_inverse() * target
	var angle := atan2(-local_target.x, -local_target.z)
	var t := create_tween()
	t.tween_property(head, "rotation:y", angle, seconds)
	return t


func reset_head(seconds: float) -> Tween:
	var t := create_tween()
	t.tween_property(head, "rotation:y", 0.0, seconds)
	return t


# 팔 하나를 target 쪽으로 뻗는다 (예: 이장이 친구를 가리킨다). 처음 부를 때 팔을 만든다.
func point_at(target: Vector3) -> void:
	var arm := get_node_or_null("Arm") as MeshInstance3D
	if arm == null:
		arm = MeshInstance3D.new()
		arm.name = "Arm"
		var mesh := BoxMesh.new()
		mesh.size = Vector3(0.08, 0.08, 0.6)
		arm.mesh = mesh
		arm.material_override = body.material_override
		add_child(arm)
	var shoulder := global_position + Vector3(0, head.position.y - 0.3, 0)
	arm.global_position = shoulder.lerp(target, 0.3 / maxf(shoulder.distance_to(target), 0.31))
	arm.look_at(target, Vector3.UP)
	arm.visible = true


func stop_pointing() -> void:
	var arm := get_node_or_null("Arm")
	if arm:
		arm.visible = false


# 직선으로 걸어간다
func walk_to(pos: Vector3, seconds: float) -> void:
	var flat := Vector3(pos.x, global_position.y, pos.z)
	if flat.distance_to(global_position) > 0.01:
		look_at(flat, Vector3.UP)
	var t := create_tween()
	t.tween_property(self, "global_position", flat, seconds)
	await t.finished
