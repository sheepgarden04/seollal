# 할아버지. 항상 별도 노드로 둔다. (노션 「구현 초안 — 1일차 저녁」, 「프로젝트 구조 v2」)
# 원칙: 발소리 없음, 물건을 만지지 않음, 문은 항상 이미 열려 있음.
# 에필로그의 「할아버지를 뺀 다시보기」는 같은 장면에서 이 노드만 끄면 된다.
class_name Grandpa
extends Person

const SNAP_SECONDS := 0.12   # 「고개 훽」

# 🟡 불쾌한 골짜기: 살아 있는 가족과 미세하게 다르게 (뼈대 모델일 때만)
# - 숨을 거의 쉬지 않는다 (서 있기 동작을 아주 느리게)
# - 걸을 때 가끔 한 박자 멈췄다 간다
# - 목이 조금 길고 고개가 살짝 기울어 있다, 피부가 핏기 없이 창백하다
# - 플레이어가 안 볼 때 천천히 고개를 돌려 보고 있다가, 눈이 마주치려는 순간 홱 돌린다
@export var uncanny := true
const IDLE_SPEED := 0.12
const WATCH_AFTER := 3.0      # 안 보고 있은 지 이만큼 지나면 천천히 돌아본다
const WATCH_TURN_SPEED := 0.5 # rad/s
const WATCH_MAX := deg_to_rad(65.0)
const SEEN_COS := 0.82        # 화면 가운데 약 35도 안이면 「보고 있다」

var _unseen := 0.0
var _manual_until := 0.0      # 장면이 고개를 직접 돌린 동안은 건드리지 않는다
var _stutter_left := 0.0
var _next_stutter := 2.0
var _looking_back := false


func _ready() -> void:
	super._ready()
	if not uncanny or _anim == null:
		return
	_look.head_tilt_degrees = 6.0
	_look.neck_stretch = 0.018
	_apply_doll_look()


# 🟡 그림체 (A+C): 몸은 PS1처럼 뭉개고 떨리게, 얼굴만 사진처럼 선명하게 (shaders/doll_person.gdshader)
var _doll_meshes: Array[MeshInstance3D] = []
var _skeleton: Skeleton3D

func _apply_doll_look() -> void:
	var shader := load("res://shaders/doll_person.gdshader") as Shader
	_skeleton = get_node("Rig").find_children("*", "Skeleton3D", true, false)[0]
	for mesh in get_node("Rig").find_children("*", "MeshInstance3D", true, false):
		var mi := mesh as MeshInstance3D
		for i in mi.mesh.get_surface_count():
			var src := mi.get_active_material(i) as BaseMaterial3D
			if src == null:
				continue
			var m := ShaderMaterial.new()
			m.shader = shader
			m.set_shader_parameter("tex_sharp", src.albedo_texture)
			m.set_shader_parameter("tex_block", src.albedo_texture)
			m.set_shader_parameter("tint", Color(0.8, 0.83, 0.86))       # 몸: 핏기 없이
			m.set_shader_parameter("face_tint", Color(0.92, 0.92, 0.9))  # 얼굴: 빛바랜 사진
			mi.set_surface_override_material(i, m)
		_doll_meshes.append(mi)


func _update_face_center() -> void:
	if _skeleton == null:
		return
	var hi := _skeleton.find_bone("Head")
	if hi < 0:
		return
	var head_pose := _skeleton.global_transform * _skeleton.get_bone_global_pose(hi)
	var c := head_pose.origin + head_pose.basis.y.normalized() * 0.15 - global_basis.z.normalized() * 0.03
	for mi in _doll_meshes:
		mi.set_instance_shader_parameter("face_center", c)


func _now() -> float:
	return Time.get_ticks_msec() / 1000.0


func turn_head_to(target: Vector3, seconds: float) -> Tween:
	_manual_until = _now() + seconds + 4.0
	_looking_back = false
	return super.turn_head_to(target, seconds)


func reset_head(seconds: float) -> Tween:
	_manual_until = _now() + seconds + 4.0
	_looking_back = false
	return super.reset_head(seconds)


func _physics_process(delta: float) -> void:
	if not uncanny or _anim == null or not visible:
		return
	_update_face_center()
	_stutter(delta)
	_watch(delta)


func _stutter(delta: float) -> void:
	var walking := _anim.current_animation == ANIM_WALK
	if _stutter_left > 0.0:
		_stutter_left -= delta
		if _stutter_left <= 0.0:
			_anim.speed_scale = 1.0 if walking else IDLE_SPEED
		return
	_anim.speed_scale = 1.0 if walking else IDLE_SPEED
	if not walking:
		return
	_next_stutter -= delta
	if _next_stutter <= 0.0:
		_anim.speed_scale = 0.0   # 한 박자 멈춘다 (몸은 그대로 미끄러져 간다)
		_stutter_left = randf_range(0.12, 0.3)
		_next_stutter = randf_range(1.5, 4.0)


func _watch(delta: float) -> void:
	if _now() < _manual_until or seated:
		_unseen = 0.0
		return
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var eye := head.global_position
	var to_me := eye - cam.global_position
	var seen := to_me.length() < 25.0 and (-cam.global_basis.z).dot(to_me.normalized()) > SEEN_COS
	if seen:
		_unseen = 0.0
		if _looking_back:   # 눈이 마주치기 직전에 홱 돌린다
			_looking_back = false
			super.reset_head(SNAP_SECONDS)
		return
	_unseen += delta
	if _unseen < WATCH_AFTER:
		return
	var local_target := global_transform.affine_inverse() * cam.global_position
	var want := clampf(atan2(-local_target.x, -local_target.z), -WATCH_MAX, WATCH_MAX)
	head.rotation.y = move_toward(head.rotation.y, want, WATCH_TURN_SPEED * delta)
	_looking_back = absf(head.rotation.y) > deg_to_rad(10.0)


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
