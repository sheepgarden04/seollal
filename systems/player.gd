# 1인칭 플레이어. CharacterBody3D에 붙이고, 자식으로 Camera3D(그 아래 RayCast3D 두 개)를 둔다.
# 키보드·마우스: WASD/방향키 이동, 마우스로 시점, Esc로 마우스 풀기, 클릭으로 다시 잡기
# 터치(iPad): 화면 왼쪽 절반을 끌면 이동, 오른쪽 절반을 끌면 시점
# - move_locked: 이동만 막는다 (밥상에 앉아 시점만 돌리는 식사 장면)
# - input_locked: 이동과 시점 모두 막고 마우스를 풀어 준다 (수첩·선택지 화면)
class_name Player
extends CharacterBody3D

@export var speed := 2.5                 # 집 안을 천천히 걷는 속도
@export var mouse_sensitivity := 0.0025
@export var touch_look_sensitivity := 0.005
@export var touch_move_radius := 80.0    # 이 거리만큼 끌면 최고 속도
@export var seated_eye_height := 0.9
@export var standing_eye_height := 1.55
@export var lying_eye_height := 0.35

@onready var camera: Camera3D = $Camera3D

var move_locked := false
var input_locked := false: set = set_input_locked

var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var _move_touch := -1
var _move_origin := Vector2.ZERO
var _move_vector := Vector2.ZERO
var _look_touch := -1


func _ready() -> void:
	add_to_group("player")
	for child in camera.get_children():
		if child is RayCast3D:
			child.add_exception(self)
	if not _is_touch_device() and not _is_headless():
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func sit(seated: bool) -> void:
	move_locked = seated
	camera.position.y = seated_eye_height if seated else standing_eye_height


# 이불 속에 누워 있다 (1일차 밤). 이동은 막고 시점만 조금 돌릴 수 있다.
func lie(lying: bool) -> void:
	move_locked = lying
	camera.position.y = lying_eye_height if lying else standing_eye_height


func set_input_locked(value: bool) -> void:
	input_locked = value
	_move_touch = -1
	_look_touch = -1
	_move_vector = Vector2.ZERO
	if _is_touch_device() or _is_headless():
		return
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if value else Input.MOUSE_MODE_CAPTURED


func _unhandled_input(event: InputEvent) -> void:
	if input_locked:
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		look(event.relative * mouse_sensitivity)
	elif event is InputEventMouseButton and event.pressed and not _is_touch_device():
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif event.is_action_pressed("ui_cancel"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif event is InputEventScreenTouch:
		_on_touch(event)
	elif event is InputEventScreenDrag:
		_on_drag(event)


func _on_touch(event: InputEventScreenTouch) -> void:
	var left_half := event.position.x < get_viewport().get_visible_rect().size.x * 0.5
	if event.pressed:
		if left_half and _move_touch == -1:
			_move_touch = event.index
			_move_origin = event.position
		elif not left_half and _look_touch == -1:
			_look_touch = event.index
	else:
		if event.index == _move_touch:
			_move_touch = -1
			_move_vector = Vector2.ZERO
		elif event.index == _look_touch:
			_look_touch = -1


func _on_drag(event: InputEventScreenDrag) -> void:
	if event.index == _move_touch:
		_move_vector = ((event.position - _move_origin) / touch_move_radius).limit_length(1.0)
	elif event.index == _look_touch:
		look(event.relative * touch_look_sensitivity)


func look(delta: Vector2) -> void:
	rotate_y(-delta.x)
	camera.rotation.x = clampf(camera.rotation.x - delta.y, deg_to_rad(-80.0), deg_to_rad(80.0))


# 장면 진행 스크립트가 플레이어를 옮길 때 (예: 밥상 자리)
func place(at: Vector3, yaw_degrees: float) -> void:
	global_position = at
	rotation = Vector3(0.0, deg_to_rad(yaw_degrees), 0.0)
	camera.rotation.x = 0.0
	velocity = Vector3.ZERO


func _physics_process(delta: float) -> void:
	if move_locked:
		velocity = Vector3.ZERO
		return
	if not is_on_floor():
		velocity.y -= _gravity * delta
	var input := Vector2.ZERO
	if not input_locked:
		input = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
		if _move_touch != -1:
			input = _move_vector
	var direction := transform.basis * Vector3(input.x, 0.0, input.y)
	velocity.x = direction.x * speed
	velocity.z = direction.z * speed
	move_and_slide()


func _is_touch_device() -> bool:
	return DisplayServer.is_touchscreen_available()


func _is_headless() -> bool:
	return DisplayServer.get_name() == "headless"
