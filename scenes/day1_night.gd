# 1일차 밤 ~ 2일차 아침 (데모 엔딩). 씬의 Director(Node)에 붙인다.
# 기준 (확정, CANON): 노션 「스토리 원안」 맨 아래 「원안 추가 — 데모 엔딩」, 「원안 추가 — 사진 속 손가락」, 결정 로그 2026-10-17
#   친구가 새벽에 배탈이 나서 화장실을 두 번 다녀오는 걸 반쯤 잠든 채 본다 → 다음 날 아침 친구가 없다 →
#   그 시간대에 온 문자들 → 대문 너머 「있으면 안 되는 남자」 사진(손가락은 친구의 어깨 너머를 가리킨다) →
#   "저게 뭐지?" → 이후 문자 없음 → 암전
# 🟡 제안 (「데모 긴장 설계」 반영할 세부 사항): 나와 친구가 같은 방(사랑채), 바깥 화장실, 반쯤 뜬 눈 연출,
#   두 번째 때 문풍지 너머 손전등, 문자는 아침에 마당에서 신호가 잡힐 때 한꺼번에 도착, 어둡고 거친 2004년 폰카 사진
extends Node

enum Step { SLEEP, MORNING, TEXTS, END }

signal step_changed(step: int)
signal finished

const DAY := 1
const HALF_OPEN := 0.32
const PHOTO_SIZE := Vector2i(176, 144)   # 2004년 카메라폰 해상도 (QCIF)
const AFTER_LAST_TEXT := 3.0             # 이후 문자 없음

const NEXT := {
	Step.SLEEP: Step.MORNING,
	Step.MORNING: Step.TEXTS,
	Step.TEXTS: Step.END,
}

@export var house: House
@export var player: Player
@export var hud: HUD
@export var friend: Person
@export var man: Person    # 대문 너머 「있으면 안 되는 남자」 (1일차 골목 산 아래의 그 사람)
@export var debug_enabled := OS.is_debug_build()

var step: Step = Step.SLEEP
var friend_trips := 0
var photo: Texture2D

var _token := 0
var _photo_taken := false


func _ready() -> void:
	var interact: PlayerInteract = player.get_node("Camera3D/Interact")
	interact.controller = self
	interact.focus_changed.connect(hud.set_prompt)
	hud.interact_pressed.connect(interact.try_interact)
	hud.ui_lock_changed.connect(func(locked: bool) -> void: player.input_locked = locked)
	hud.debug_pressed.connect(debug_skip)
	hud.restart_pressed.connect(_on_restart)
	for zone in house.zones():
		zone.controller = self
	house.apply_preset("night")
	house.set_light("SarangLamp", false)
	house.close_gate()
	man.visible = false
	man.set_gaze_enabled(false)
	friend.set_gaze_enabled(false)
	friend.lying = true
	_place(friend, "Sarang_FriendBed")
	player.place(house.marker("Sarang_PlayerBed").global_position, house.marker("Sarang_PlayerBed").global_rotation_degrees.y)
	player.lie(true)
	hud.set_eyelids(0.0, 0.0)
	_enter(step)


func on_interact(_id: String) -> void:
	pass


func on_zone_entered(zone_id: String) -> void:
	# 마당에 나오면 신호가 잡히고, 밤사이 못 받은 문자가 한꺼번에 도착한다
	if zone_id == "yard" and step == Step.MORNING:
		_advance(Step.TEXTS)


# ---------- 단계 ----------

func _advance(next_step: Step) -> void:
	if NEXT.get(step, -1) != next_step:
		return
	step = next_step
	_token += 1
	step_changed.emit(step)
	_enter(step)


func _enter(s: Step) -> void:
	match s:
		Step.SLEEP:
			_run_night(_token)
		Step.MORNING:
			_run_morning(_token)
		Step.TEXTS:
			_run_texts(_token)
		Step.END:
			_end_sequence()


func _alive(token: int) -> bool:
	return is_inside_tree() and token == _token


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


# ---------- 1일차 밤: 반쯤 잠든 채 본다 ----------

func _run_night(token: int) -> void:
	await _wait(1.0)
	if not _alive(token): return
	await hud.set_eyelids(HALF_OPEN, 1.5).finished
	if not _alive(token): return

	# 첫 번째: 배탈이 나서 화장실에 간다
	friend.lying = false
	friend.seated = true
	hud.say("night_friend_stomach")
	await _wait(2.8)
	if not _alive(token): return
	await _friend_leaves(token)
	if not _alive(token): return
	await hud.set_eyelids(0.0, 1.2).finished
	await _wait(2.5)
	if not _alive(token): return

	# 돌아와서 다시 눕는다
	await hud.set_eyelids(HALF_OPEN * 0.8, 1.0).finished
	if not _alive(token): return
	friend.visible = true
	_place(friend, "Sarang_Door_Out")
	await friend.walk_to(house.marker("Sarang_FriendBed").global_position, 2.0)
	if not _alive(token): return
	_place(friend, "Sarang_FriendBed")
	friend.lying = true
	await hud.set_eyelids(0.0, 1.5).finished
	await _wait(2.0)
	if not _alive(token): return

	# 두 번째: 또 나간다. 이번엔 문풍지 너머로 손전등 빛만 지나간다
	await hud.set_eyelids(HALF_OPEN, 1.0).finished
	if not _alive(token): return
	friend.lying = false
	friend.seated = true
	await _wait(1.2)
	if not _alive(token): return
	await _friend_leaves(token)
	if not _alive(token): return
	await hud.set_eyelids(0.12, 2.0).finished
	if not _alive(token): return
	await hud.set_eyelids(HALF_OPEN * 0.7, 0.6).finished
	await house.sweep_flashlight(2.5)
	if not _alive(token): return
	await hud.set_eyelids(0.0, 1.0).finished

	# 눈을 감은 사이: 친구가 대문 앞에서 찍은 사진
	await _take_photo()
	await _wait(2.0)
	if not _alive(token): return
	_advance(Step.MORNING)


func _friend_leaves(token: int) -> void:
	friend.seated = false
	await friend.walk_to(house.marker("Sarang_Door_Out").global_position, 2.0)
	if not _alive(token): return
	friend.visible = false
	friend_trips += 1


# ---------- 2일차 아침 ----------

func _run_morning(token: int) -> void:
	hud.set_eyelids(0.0, 0.0)
	hud.show_title(Lines.text("title_day2_morning"))
	friend.visible = false
	man.visible = false
	if not _photo_taken:
		await _take_photo()
	await _wait(2.5)
	if not _alive(token): return
	_wake_up()
	await hud.set_eyelids(1.0, 1.5).finished
	if not _alive(token): return
	hud.say("morning_where")


# 아침 준비: 낮 조명, 대문 닫힘, 일어난다. 옆자리가 비어 있다.
func _wake_up() -> void:
	hud.hide_title()
	house.apply_preset("day_snow")
	house.close_gate()
	player.lie(false)
	player.place(house.marker("Sarang_PlayerBed").global_position, house.marker("Sarang_PlayerBed").global_rotation_degrees.y)


func _run_texts(token: int) -> void:
	if photo == null:
		await _take_photo_now()
		if not _alive(token): return
	hud.show_toast(Lines.ui("toast_signal"), 1.5)
	hud.phone.show_messages(Lines.phone_messages(), photo)
	await hud.phone.finished
	if not _alive(token): return
	await _wait(AFTER_LAST_TEXT)
	if not _alive(token): return
	_advance(Step.END)


func _end_sequence() -> void:
	player.input_locked = true
	await hud.fade_to_black(2.0).finished
	if not is_inside_tree():
		return
	hud.phone.close_phone()
	GameProgress.set_flag("saw_demo_ending", true)
	GameProgress.end_day(DAY)   # 1일차가 끝나는 곳. 하루가 끝날 때만 저장한다.
	hud.show_end_panel(Lines.ui("end_demo"), Lines.ui("button_restart"))
	finished.emit()


# ---------- 사진 ----------

# 대문 앞에 선 친구의 시점에서, 대문 너머의 남자를 찍는다.
# 남자는 렌즈에서 아주 살짝 비껴 친구의 어깨 너머(뒤)를 가리킨다. 처음엔 화질 때문에 그 차이가 보이지 않는다.
func _take_photo() -> void:
	if _photo_taken:
		return
	_photo_taken = true
	await _take_photo_now()


# 디버그로 건너뛰어 사진이 아직 없을 때도 다시 찍을 수 있게 따로 둔다
func _take_photo_now() -> void:
	_photo_taken = true
	# 사진은 새벽에 찍힌 것이므로 항상 밤 조명으로 찍는다
	var previous_preset := house.current_preset
	house.apply_preset("night")
	var cam_marker := house.marker("Photo_Camera")
	var was_open := house.gate_is_open()
	house.open_gate()
	_place(man, "Photo_Man")
	man.visible = true
	var basis := cam_marker.global_transform.basis
	var behind_shoulder := cam_marker.global_position + basis.x * 0.35 + basis.z * 0.9 + Vector3(0, 0.05, 0)
	man.turn_head_to(cam_marker.global_position, 0.0)
	man.point_at(behind_shoulder)

	var viewport := SubViewport.new()
	viewport.size = PHOTO_SIZE
	viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(viewport)
	var cam := Camera3D.new()
	cam.fov = 55.0
	viewport.add_child(cam)
	cam.global_transform = cam_marker.global_transform
	cam.current = true
	# 휴대폰 화면 불빛 정도의 아주 약한 빛
	var glow := OmniLight3D.new()
	glow.light_color = Color(0.8, 0.85, 1.0)
	glow.light_energy = 0.35
	glow.omni_range = 7.0
	viewport.add_child(glow)
	glow.global_position = cam_marker.global_position
	for i in 3:
		await get_tree().process_frame
	var image: Image = viewport.get_texture().get_image() if viewport.get_texture() else null
	if image == null or image.is_empty():
		image = Image.create(PHOTO_SIZE.x, PHOTO_SIZE.y, false, Image.FORMAT_RGB8)
		image.fill(Color(0.02, 0.02, 0.03))
	photo = ImageTexture.create_from_image(degrade_photo(image))
	viewport.queue_free()

	man.stop_pointing()
	man.visible = false
	if not was_open:
		house.close_gate()
	if previous_preset != "":
		house.apply_preset(previous_preset)


# 어둡고 거친 2004년 카메라폰 사진처럼: 어두운 부분을 끌어올리고, 색을 빼고, 잡티를 뿌린다
static func degrade_photo(source: Image) -> Image:
	var img := source.duplicate() as Image
	img.convert(Image.FORMAT_RGB8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 2004
	for y in img.get_height():
		for x in img.get_width():
			var c := img.get_pixel(x, y)
			var v := pow(c.get_luminance(), 0.55) * 1.25
			var tinted := Color(c.r, c.g, c.b).lerp(Color(v, v, v), 0.6)
			var n := rng.randf_range(-0.07, 0.07)
			img.set_pixel(x, y, Color(
				clampf(tinted.r * 0.95 + n, 0.0, 1.0),
				clampf(tinted.g * 1.0 + n, 0.0, 1.0),
				clampf(tinted.b * 1.08 + n, 0.0, 1.0)))
	return img


func _place(person: Person, marker_name: String) -> void:
	var m := house.marker(marker_name)
	person.place(m.global_position, m.global_rotation_degrees.y)


func _on_restart() -> void:
	get_tree().change_scene_to_file("res://ui/title_menu.tscn")


# ---------- 디버그 (테스트 전용) ----------

func _unhandled_input(event: InputEvent) -> void:
	if debug_enabled and event.is_action_pressed("debug_next"):
		debug_skip()


func debug_skip() -> void:
	if not debug_enabled:
		return
	match step:
		Step.SLEEP:
			friend.lying = false
			friend.visible = false
			friend_trips = 2
			_advance(Step.MORNING)
		Step.MORNING:
			hud.set_eyelids(1.0, 0.0)
			_wake_up()
			_advance(Step.TEXTS)
		Step.TEXTS:
			_advance(Step.END)
		Step.END:
			pass
