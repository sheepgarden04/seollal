# 공통 인물. 로우폴리 단계라 몸통·머리는 기본 도형이고 옷·피부·머리 색과 머리 모양만 바꾼다.
# 앞쪽은 -Z 방향이다. 자식: Body(MeshInstance3D, 그 아래 ArmL·ArmR 어깨 관절), Legs(LegL·LegR 엉덩이 관절), Head(Node3D, 그 아래 HeadMesh·Face), Hitbox(StaticBody3D)
# 모델 부품이 있으면 각 관절 아래에 Model이 붙고 기본 도형은 없다. 앉으면 SeatedLegs가 보인다.
# 뼈대 모델(Rig, 할아버지)이면 서기·걷기·앉기는 애니메이션으로, 고개·가리키기는 BoneLook으로 한다.
# (노션 「프로젝트 구조 v2」 family_member.tscn, 「개발 로드맵 v2」 인물 단순화)
class_name Person
extends Node3D

@export var speaker_id := ""
@export var outfit_color := Color(0.45, 0.45, 0.5)
@export var skin_color := Color(0.8, 0.66, 0.55)
@export var hair_color := Color(0.08, 0.07, 0.07)
@export_enum("short", "long", "bun", "cap", "none") var hair_style := "short"
@export var seated := false: set = set_seated
@export var lying := false: set = set_lying
# Meshy 뼈대 모델 (비어 있으면 기본 도형 사람). 모델은 키 1.7m로 나오므로 model_height로 맞춘다.
@export_file("*.glb") var model_path := ""
@export var model_height := 1.7
@export var model_tint := Color(1, 1, 1)   # 공포 톤: 1보다 작으면 어둡고 탁하게

const STANDING_BODY_Y := 1.05
const SEATED_BODY_Y := 0.45
const STANDING_HEAD_Y := 1.62
const SEATED_HEAD_Y := 1.05

@onready var body: MeshInstance3D = $Body
@onready var head: Node3D = $Head
@onready var hitbox: StaticBody3D = $Hitbox
@onready var legs: Node3D = get_node_or_null("Legs")

var _walk: Tween   # 지금 걷고 있는 트윈 (place가 끼어들면 끝낸다)
var _anim: AnimationPlayer   # 뼈대 모델일 때만
var _look: BoneLook

const ANIM_IDLE := "Idle_4"   # 정면으로 반듯이 선다 (Meshy 기본 Idle은 몸이 45도 틀어져 있다)
const ANIM_WALK := "Thoughtful_Walk"
const ANIM_SIT := "Sit_Cross_Legged_on_Floor"
# 모델마다 동작 이름이 달라서 있는 것을 고른다 (앞쪽이 우선)
const IDLE_NAMES := ["Idle_4", "Idle"]
const WALK_NAMES := ["Thoughtful_Walk", "Casual_Walk", "Walking"]
const SIT_NAMES := ["Sit_Cross_Legged_on_Floor"]
const MESHY_HEIGHT := 1.7
const SIT_DROP := 0.62   # 앉는 동작이 없는 모델은 서 있는 채로 이만큼(키 1.7 기준) 내려 상 뒤에 앉은 것처럼 보이게 한다

var _anim_idle := ANIM_IDLE
var _anim_walk := ANIM_WALK
var _anim_sit := ""


func _ready() -> void:
	if speaker_id != "":
		hitbox.set_meta("speaker_id", speaker_id)
	var material := StandardMaterial3D.new()
	material.albedo_color = outfit_color
	material.roughness = 0.95
	body.material_override = material
	var skin := StandardMaterial3D.new()
	skin.albedo_color = skin_color
	skin.roughness = 0.7
	for arm_name in ["ArmL", "ArmR"]:
		var arm_mesh := body.get_node_or_null(arm_name + "/Mesh") as MeshInstance3D
		if arm_mesh:
			arm_mesh.material_override = material
			(arm_mesh.get_node("Hand") as MeshInstance3D).material_override = skin
	var head_mesh := head.get_node_or_null("HeadMesh") as MeshInstance3D
	if head_mesh:
		head_mesh.material_override = skin
	var neck := head.get_node_or_null("Neck") as MeshInstance3D
	if neck:
		neck.material_override = skin
	var face := head.get_node_or_null("Face")
	if face:
		for part in face.get_children():
			if part.has_meta("skin"):
				(part as MeshInstance3D).material_override = skin
	if legs:
		var trousers := StandardMaterial3D.new()
		trousers.albedo_color = outfit_color.darkened(0.45)
		trousers.roughness = 0.95
		var shoe_mat := StandardMaterial3D.new()
		shoe_mat.albedo_color = Color(0.08, 0.07, 0.07)
		for leg in legs.get_children():
			var leg_mesh := leg.get_node_or_null("Mesh") as MeshInstance3D
			if leg_mesh:
				leg_mesh.material_override = trousers
				(leg_mesh.get_node("Shoe") as MeshInstance3D).material_override = shoe_mat
	_attach_model()
	_build_hair()
	_setup_rig()
	_apply_pose()
	set_process(false)


func _build_hair() -> void:
	if hair_style == "none" or head.has_node("Hair") or head.has_node("Model") or has_meta("rigged"):
		return
	var hair_mat := StandardMaterial3D.new()
	hair_mat.albedo_color = hair_color
	hair_mat.roughness = 0.85
	var hair := Node3D.new()
	hair.name = "Hair"
	head.add_child(hair)
	var top := MeshInstance3D.new()
	var cap := SphereMesh.new()
	cap.radius = 0.145
	cap.height = 0.24
	cap.is_hemisphere = true
	top.mesh = cap
	top.position = Vector3(0, 0.072, 0.02)   # 아래 테두리가 눈썹 위 이마에 오게
	top.material_override = hair_mat
	hair.add_child(top)
	var back := MeshInstance3D.new()
	var back_mesh := BoxMesh.new()
	back.mesh = back_mesh
	back.material_override = hair_mat
	match hair_style:
		"short":
			# 뒤통수를 감싸는 둥근 머리 (상자는 옆에서 보면 눈가리개처럼 보였다)
			var nape := SphereMesh.new()
			nape.radius = 0.141
			nape.height = 0.24
			back.mesh = nape
			back.position = Vector3(0, 0.025, 0.04)
		"long":
			back_mesh.size = Vector3(0.27, 0.34, 0.07)
			back.position = Vector3(0, -0.1, 0.11)
		"bun":
			back_mesh.size = Vector3(0.24, 0.1, 0.06)
			back.position = Vector3(0, 0.0, 0.11)
			var bun := MeshInstance3D.new()
			var bun_mesh := SphereMesh.new()
			bun_mesh.radius = 0.065
			bun_mesh.height = 0.12
			bun.mesh = bun_mesh
			bun.position = Vector3(0, 0.03, 0.16)
			bun.material_override = hair_mat
			hair.add_child(bun)
		"cap":
			# 털모자 (시골 어르신)
			back_mesh.size = Vector3(0.27, 0.1, 0.27)
			back.position = Vector3(0, 0.05, 0.0)
	hair.add_child(back)


# model_path가 있으면 기본 도형을 치우고 뼈대 모델을 붙인다 (할아버지는 씬 생성 때 이미 붙어 있다)
func _attach_model() -> void:
	if model_path == "" or has_node("Rig") or not ResourceLoader.exists(model_path):
		return
	body.mesh = null
	for joint in [body.get_node_or_null("ArmL"), body.get_node_or_null("ArmR"), get_node_or_null("Legs/LegL"), get_node_or_null("Legs/LegR")]:
		if joint and joint.get_node_or_null("Mesh"):
			joint.get_node("Mesh").free()
	for n in ["HeadMesh", "Face", "Neck", "Hair"]:
		if head.get_node_or_null(n):
			head.get_node(n).free()
	var rig: Node3D = (load(model_path) as PackedScene).instantiate()
	rig.name = "Rig"
	rig.rotation_degrees.y = 180.0   # Meshy 모델은 +Z를 본다. 사람의 앞은 -Z
	rig.scale = Vector3.ONE * (model_height / MESHY_HEIGHT)
	add_child(rig)
	if model_tint != Color(1, 1, 1):
		for mi in rig.find_children("*", "MeshInstance3D", true, false):
			var m := mi as MeshInstance3D
			for i in m.mesh.get_surface_count():
				var src := m.get_active_material(i) as BaseMaterial3D
				if src:
					var dup := src.duplicate() as BaseMaterial3D
					dup.albedo_color = src.albedo_color * model_tint
					m.set_surface_override_material(i, dup)
	set_meta("has_model", true)
	set_meta("rigged", true)


func _pick_anim(names: Array) -> String:
	for n in names:
		if _anim.has_animation(n):
			return n
	return ""


func _setup_rig() -> void:
	var rig := get_node_or_null("Rig")
	if rig == null:
		return
	var players := rig.find_children("*", "AnimationPlayer", true, false)
	var skeletons := rig.find_children("*", "Skeleton3D", true, false)
	if players.is_empty() or skeletons.is_empty():
		return
	_anim = players[0]
	_anim_idle = _pick_anim(IDLE_NAMES)
	_anim_walk = _pick_anim(WALK_NAMES)
	_anim_sit = _pick_anim(SIT_NAMES)
	for a in [_anim_idle, _anim_walk, _anim_sit]:
		if _anim.has_animation(a):
			_anim.get_animation(a).loop_mode = Animation.LOOP_LINEAR
	_look = BoneLook.new()
	_look.name = "BoneLook"
	_look.head_node = head
	(skeletons[0] as Node).add_child(_look)


func _play(anim_name: String, blend := 0.3) -> void:
	if _anim and _anim.has_animation(anim_name) and _anim.current_animation != anim_name:
		_anim.play(anim_name, blend)


func set_seated(value: bool) -> void:
	seated = value
	if is_inside_tree():
		_apply_pose()


func set_lying(value: bool) -> void:
	lying = value
	if is_inside_tree():
		_apply_pose()


func _apply_pose() -> void:
	if _anim:
		var sit_ok := seated and _anim_sit != ""
		_play(_anim_sit if sit_ok else _anim_idle, 0.0 if not is_node_ready() else 0.3)
		var rig := get_node_or_null("Rig") as Node3D
		if rig and _anim_sit == "":
			rig.position.y = -SIT_DROP * (model_height / MESHY_HEIGHT) if seated else 0.0
		hitbox.position.y = 0.0
		return
	if lying:
		# 이불 속에 누워 있다: 몸을 눕히고 머리는 -Z 쪽 바닥에
		body.position = Vector3(0, 0.22, 0.1)
		body.rotation_degrees = Vector3(90, 0, 0)
		body.scale.y = 1.0
		head.position = Vector3(0, 0.2, -0.6)
		if legs:
			legs.visible = false
		if has_node("SeatedLegs"):
			get_node("SeatedLegs").visible = false
		return
	body.rotation_degrees = Vector3.ZERO
	if has_meta("stand_body"):   # 모델 사람(할아버지): 관절 높이를 모델에서 받는다. 앉으면 양반다리 모델.
		body.position = get_meta("sit_body") if seated else get_meta("stand_body")
		body.scale.y = 1.0
	else:
		body.position = Vector3(0, SEATED_BODY_Y if seated else STANDING_BODY_Y, 0)
		body.scale.y = 0.9 if seated else 1.0   # 앉으면 몸통이 바닥까지 (다리는 접혀서 안 보인다)
	if legs:
		legs.visible = not seated
	var seated_legs := get_node_or_null("SeatedLegs") as Node3D
	if seated_legs:
		seated_legs.visible = seated
	if has_meta("stand_head"):
		head.position = get_meta("sit_head") if seated else get_meta("stand_head")
	else:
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
	_finish_walk()   # 걷던 중이면 끝까지 보내고 (기다리던 쪽이 멈추지 않게) 새 자리에 둔다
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
	# 오른팔(어깨 관절)을 target 쪽으로 든다. 팔은 어깨에서 -Y 방향으로 뻗어 있다.
	if _look:
		_look.point_target = target
		return
	var arm := body.get_node_or_null("ArmR") as Node3D
	if arm == null:
		return
	var dir := (target - arm.global_position).normalized()
	if dir.length() < 0.01:
		return
	var parent_basis := (arm.get_parent() as Node3D).global_basis.orthonormalized()
	var local_dir := parent_basis.inverse() * dir
	arm.basis = Basis(Quaternion(Vector3.DOWN, local_dir.normalized()))


func stop_pointing() -> void:
	if _look:
		_look.point_target = null
		return
	var arm := body.get_node_or_null("ArmR") as Node3D
	if arm:
		arm.basis = Basis.from_euler(Vector3(0, 0, deg_to_rad(0.0 if has_meta("has_model") else 6.0)))


# 직선으로 걸어간다
func walk_to(pos: Vector3, seconds: float) -> void:
	_finish_walk()
	var flat := Vector3(pos.x, global_position.y, pos.z)
	if flat.distance_to(global_position) > 0.01:
		look_at(flat, Vector3.UP)
	var t := create_tween()
	_walk = t
	set_process(true)
	_play(_anim_walk)
	t.tween_property(self, "global_position", flat, seconds)
	await t.finished


# 걷는 동안 다리와 팔을 앞뒤로 흔든다 (걷지 않으면 처리를 멈춘다)
var _stride := 0.0

func _process(delta: float) -> void:
	var walking := _walk != null and _walk.is_valid() and _walk.is_running()
	if _anim:
		if not walking:
			_play(_anim_sit if seated and _anim_sit != "" else _anim_idle)
			set_process(false)
		return
	if walking:
		_stride += delta * 7.5
	var swing := sin(_stride) * 24.0 if walking else 0.0
	if legs:
		var l := legs.get_node_or_null("LegL") as Node3D
		var r := legs.get_node_or_null("LegR") as Node3D
		if l and r:
			l.rotation_degrees.x = lerpf(l.rotation_degrees.x, swing, minf(1.0, delta * 12.0))
			r.rotation_degrees.x = lerpf(r.rotation_degrees.x, -swing, minf(1.0, delta * 12.0))
	for arm_name in ["ArmL", "ArmR"]:
		var arm := body.get_node_or_null(arm_name) as Node3D
		if arm:
			var target := (-swing if arm_name == "ArmL" else swing) * 0.6
			arm.rotation_degrees.x = lerpf(arm.rotation_degrees.x, target, minf(1.0, delta * 12.0))
	if not walking and absf(_stride) > 0.0 and legs and absf((legs.get_node("LegL") as Node3D).rotation_degrees.x) < 0.2:
		_stride = 0.0
		set_process(false)


func _finish_walk() -> void:
	if _walk and _walk.is_valid() and _walk.is_running():
		_walk.custom_step(1e6)
	_walk = null
