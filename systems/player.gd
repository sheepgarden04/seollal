# 1인칭 플레이어. CharacterBody3D에 붙이고, 자식으로 Camera3D(그 아래 RayCast3D 두 개)를 둔다.
# 키보드·마우스: WASD/방향키 이동, 마우스로 시점, Esc로 마우스 풀기, 클릭으로 다시 잡기
# 터치(iPad): 화면 왼쪽 절반을 끌면 이동(떠다니는 조이스틱), 오른쪽 절반을 끌면 시점
# - move_locked: 이동만 막는다 (밥상에 앉아 시점만 돌리는 식사 장면)
# - 잠금 두 가지. 둘 중 하나라도 켜져 있으면 input_locked (이동·시점·조사 모두 막고 마우스를 풀어 준다)
#   ui_locked: 수첩·선택지·휴대폰 화면 (HUD가 켜고 끈다)
#   story_locked: 장면 진행이 막는다 (암전, 끝 화면). 수첩을 닫아도 풀리지 않는다.
class_name Player
extends CharacterBody3D

signal footstep

const TAP_MS := 250
const TAP_TRAVEL := 14.0

@export var speed := 2.2                 # 시골집 안팎을 천천히 걷는 속도
@export var acceleration := 12.0
@export var deceleration := 16.0
@export var mouse_sensitivity := 0.002
@export var touch_camera_sensitivity := 0.0038
@export var touch_look_smoothing := 18.0  # 클수록 손가락을 바로 따라온다
@export var touch_move_radius := 90.0     # 이 거리만큼 끌면 최고 속도
@export var touch_dead_zone := 0.15
@export var seated_eye_height := 0.9
@export var standing_eye_height := 1.55
@export var lying_eye_height := 0.35
@export var head_bob := 0.03

@onready var camera: Camera3D = $Camera3D

var move_locked := false
var input_locked := false: set = set_input_locked
var ui_locked := false: set = set_ui_locked
var story_locked := false: set = set_story_locked

var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var _move_touch := -1
var _move_origin := Vector2.ZERO
var _move_pos := Vector2.ZERO
var _move_vector := Vector2.ZERO
var _look_touch := -1
var _look_tap_ms := 0       # 오른쪽을 짧게 톡 치면 조사 (iPad)
var _look_travel := 0.0
var _look_yaw := 0.0       # 터치 시점 목표 (부드럽게 따라간다)
var _look_pitch := 0.0
var _smooth_look := false
var _eye_height := 1.55
var _eye_tween: Tween
var _bob_t := 0.0
var _last_step_side := 0
var _pose_yaw := 0.0       # 앉거나 누운 자리의 정면 (고개를 돌릴 수 있는 범위의 기준)
var _steps: AudioStreamPlayer


func _ready() -> void:
	add_to_group("player")
	for child in camera.get_children():
		if child is RayCast3D:
			child.add_exception(self)
			child.collision_mask = 1 | 2   # 2번 층: 사람 (지나갈 수 있지만 바라보고 말을 걸 수 있다)
	collision_mask = 1
	floor_snap_length = 0.3
	floor_max_angle = deg_to_rad(50.0)
	_eye_height = camera.position.y
	_sync_look_target()
	_setup_footsteps()
	Settings.changed.connect(_apply_settings)
	_apply_settings()
	if not _is_touch_device() and not _is_headless():
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


var _look_scale := 1.0
var _invert := 1.0


func _apply_settings() -> void:
	_look_scale = float(Settings.get_value("camera_sensitivity"))
	_invert = -1.0 if Settings.get_value("invert_y") else 1.0
	head_bob = 0.03 if Settings.get_value("head_bob") else 0.0


func sit(seated: bool) -> void:
	move_locked = seated
	_pose_yaw = rotation.y
	_set_eye(seated_eye_height if seated else standing_eye_height)


# 이불 속에 누워 있다 (1일차 밤). 이동은 막고 시점만 조금 돌릴 수 있다.
func lie(lying: bool) -> void:
	move_locked = lying
	_pose_yaw = rotation.y
	_set_eye(lying_eye_height if lying else standing_eye_height)


func _set_eye(height: float) -> void:
	_eye_height = height
	if _eye_tween:
		_eye_tween.kill()
	if not is_inside_tree():
		camera.position.y = height
		return
	_eye_tween = create_tween()
	_eye_tween.tween_property(camera, "position:y", height, 0.35).set_trans(Tween.TRANS_SINE)


func set_ui_locked(value: bool) -> void:
	ui_locked = value
	input_locked = ui_locked or story_locked


func set_story_locked(value: bool) -> void:
	story_locked = value
	input_locked = ui_locked or story_locked


func set_input_locked(value: bool) -> void:
	input_locked = value
	_release_touches()
	if _is_touch_device() or _is_headless():
		return
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if value else Input.MOUSE_MODE_CAPTURED


func _release_touches() -> void:
	_move_touch = -1
	_look_touch = -1
	_move_vector = Vector2.ZERO


# 알림 센터·앱 전환으로 손가락을 뗀 신호가 오지 않을 때 계속 걸어가지 않게
func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT or what == NOTIFICATION_APPLICATION_PAUSED:
		_release_touches()


func _unhandled_input(event: InputEvent) -> void:
	if input_locked:
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_smooth_look = false
		look(Vector2(event.relative.x, event.relative.y * _invert) * mouse_sensitivity * _look_scale)
	elif event is InputEventMouseButton and event.pressed and not _is_touch_device():
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif event.is_action_pressed("ui_cancel"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif event is InputEventScreenTouch:
		_on_touch(event)
	elif event is InputEventScreenDrag:
		_on_drag(event)


func _on_touch(event: InputEventScreenTouch) -> void:
	if event.pressed:
		_claim_touch(event.index, event.position)
	else:
		if event.index == _move_touch:
			_move_touch = -1
			_move_vector = Vector2.ZERO
		elif event.index == _look_touch:
			_look_touch = -1
			# 끌지 않고 짧게 톡: 가운데 점이 가리키는 것을 조사한다 (조사 버튼까지 손을 옮기지 않아도 된다)
			if Time.get_ticks_msec() - _look_tap_ms < TAP_MS and _look_travel < TAP_TRAVEL:
				var interact := camera.get_node_or_null("Interact")
				if interact and interact.has_method("try_interact"):
					interact.try_interact()


# 새 손가락을 이동 또는 시점에 배정한다. 버튼·선택지 위에서 시작한 손가락은 무시한다.
func _claim_touch(index: int, pos: Vector2) -> bool:
	var hud := get_tree().get_first_node_in_group("hud")
	if hud and hud.has_method("blocks_touch") and hud.blocks_touch(pos):
		return false
	var left_half := pos.x < get_viewport().get_visible_rect().size.x * 0.5
	if left_half and _move_touch == -1:
		_move_touch = index
		_move_origin = pos
		_move_pos = pos
		return true
	if not left_half and _look_touch == -1:
		_look_touch = index
		_look_tap_ms = Time.get_ticks_msec()
		_look_travel = 0.0
		_sync_look_target()
		return true
	return false


func _on_drag(event: InputEventScreenDrag) -> void:
	# 잠금이 풀릴 때 화면에 대고 있던 손가락도 이어서 쓴다
	if event.index != _move_touch and event.index != _look_touch:
		if not _claim_touch(event.index, event.position):
			return
	if event.index == _move_touch:
		_move_pos = event.position
		var offset := event.position - _move_origin
		# 떠다니는 조이스틱: 반경 밖으로 끌면 중심이 손가락을 따라온다
		if offset.length() > touch_move_radius:
			_move_origin = event.position - offset.normalized() * touch_move_radius
			offset = event.position - _move_origin
		var v := offset / touch_move_radius
		var amount := inverse_lerp(touch_dead_zone, 1.0, v.length())
		_move_vector = Vector2.ZERO if amount <= 0.0 else v.normalized() * pow(clampf(amount, 0.0, 1.0), 1.3)
	elif event.index == _look_touch:
		_look_travel += event.relative.length()
		_smooth_look = true
		_look_yaw -= event.relative.x * touch_camera_sensitivity * _look_scale
		_look_pitch = _clamp_pitch(_look_pitch - event.relative.y * touch_camera_sensitivity * _look_scale * _invert)
		_look_yaw = _clamp_yaw(_look_yaw)


func look(delta: Vector2) -> void:
	rotation.y = _clamp_yaw(rotation.y - delta.x)
	camera.rotation.x = _clamp_pitch(camera.rotation.x - delta.y)
	_sync_look_target()


func _clamp_pitch(p: float) -> float:
	if move_locked:
		return clampf(p, deg_to_rad(-60.0), deg_to_rad(70.0))
	return clampf(p, deg_to_rad(-80.0), deg_to_rad(80.0))


# 앉거나 누워 있을 때는 몸을 한 바퀴 돌리지 못한다 (차 뒷좌석, 이불 속)
func _clamp_yaw(y: float) -> float:
	if not move_locked:
		return y
	var d := wrapf(y - _pose_yaw, -PI, PI)
	return _pose_yaw + clampf(d, deg_to_rad(-110.0), deg_to_rad(110.0))


func _sync_look_target() -> void:
	_look_yaw = rotation.y
	_look_pitch = camera.rotation.x


# 장면 진행 스크립트가 플레이어를 옮길 때 (예: 밥상 자리)
func place(at: Vector3, yaw_degrees: float) -> void:
	global_position = at
	rotation = Vector3(0.0, deg_to_rad(yaw_degrees), 0.0)
	camera.rotation.x = 0.0
	velocity = Vector3.ZERO
	_pose_yaw = rotation.y
	_sync_look_target()


# 터치 조이스틱 표시용 (HUD가 읽는다)
func move_stick() -> Dictionary:
	return {"active": _move_touch != -1, "origin": _move_origin, "pos": _move_pos, "radius": touch_move_radius}


func _process(delta: float) -> void:
	if _smooth_look and not input_locked:
		var k := 1.0 - exp(-touch_look_smoothing * delta)
		rotation.y = lerp_angle(rotation.y, _look_yaw, k)
		camera.rotation.x = lerpf(camera.rotation.x, _look_pitch, k)


func _physics_process(delta: float) -> void:
	if move_locked:
		velocity = Vector3.ZERO
		_settle_bob(delta)
		return
	if not is_on_floor():
		velocity.y -= _gravity * delta
	var input := Vector2.ZERO
	if not input_locked:
		input = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
		if _move_touch != -1:
			input = _move_vector
	var target := transform.basis * Vector3(input.x, 0.0, input.y) * speed
	var rate := acceleration if input.length() > 0.01 else deceleration
	velocity.x = move_toward(velocity.x, target.x, rate * delta)
	velocity.z = move_toward(velocity.z, target.z, rate * delta)
	move_and_slide()
	_update_bob(delta)


# 걸을 때 시점이 아주 조금 흔들리고, 한 걸음마다 발소리
func _update_bob(delta: float) -> void:
	var flat := Vector2(velocity.x, velocity.z).length()
	if flat < 0.3 or not is_on_floor():
		_settle_bob(delta)
		return
	_bob_t += delta * flat * 2.6
	camera.position.y = _eye_height + sin(_bob_t * 2.0) * head_bob
	camera.position.x = cos(_bob_t) * head_bob * 0.6
	var side := 1 if sin(_bob_t * 2.0) > 0.0 else -1
	if side != _last_step_side:
		_last_step_side = side
		if side < 0:
			footstep.emit()
			if _steps:
				var kind := step_surface()
				if _step_sets.has(kind):
					_steps.stream = _step_sets[kind]
				_steps.play()


func _settle_bob(delta: float) -> void:
	if _eye_tween and _eye_tween.is_running():
		return
	camera.position.y = move_toward(camera.position.y, _eye_height, delta * 0.5)
	camera.position.x = move_toward(camera.position.x, 0.0, delta * 0.5)


var _step_sets := {}   # 바닥 종류 → AudioStreamRandomizer


func _setup_footsteps() -> void:
	for kind in ["snow", "wood"]:
		var random := AudioStreamRandomizer.new()
		random.random_pitch = 1.12
		random.random_volume_offset_db = 2.0
		for i in 3:
			var path := "res://audio/placeholder/step_%s_%d.wav" % [kind, i]
			if ResourceLoader.exists(path):
				random.add_stream(-1, load(path))
		if random.streams_count > 0:
			_step_sets[kind] = random
	if _step_sets.is_empty():
		return
	_steps = AudioStreamPlayer.new()
	_steps.name = "Footsteps"
	_steps.stream = _step_sets.values()[0]
	_steps.volume_db = -8.0
	_steps.bus = "SFX"
	add_child(_steps)


# 마루 위에서는 마루 소리, 바깥은 눈 밟는 소리
func step_surface() -> String:
	var house := get_tree().get_first_node_in_group("house")
	if house and house.has_method("floor_kind"):
		return house.floor_kind(global_position)
	return "snow"


func _is_touch_device() -> bool:
	return DisplayServer.is_touchscreen_available()


func _is_headless() -> bool:
	return DisplayServer.get_name() == "headless"
