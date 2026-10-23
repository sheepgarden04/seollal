# 2일차 밤: 옆자리가 빈 사랑채 → (선택) 안방 문 앞에서 부모님과 할머니의 말을 엿듣는다 → 할아버지 「…자라.」
# 기준: 노션 「2·3일차와 마지막 밤 장면 상세 (제안)」 장면 2-5(부모님 대화), 2-1(방문 앞 할아버지 그림자) 🟡
# - 누구를 위한 대화인지는 나오지 않는다. 엿듣는 것은 선택이다.
extends SceneDirector

enum Step { WAKE, FREE, SLEEP, END }

const NEXT := {
	Step.WAKE: Step.FREE,
	Step.FREE: Step.SLEEP,
	Step.SLEEP: Step.END,
}
const DAY := 2

@export var house: House
@export var grandpa: Grandpa

var step: Step = Step.WAKE
var listened := false
var left_sarang := false


func _init() -> void:
	next_scene = "res://scenes/day3.tscn"


func _ready() -> void:
	wire(house)
	house.apply_preset("night")
	house.set_tv(false)
	house.close_gate()
	house.activate_day("2n")
	house.set_light("SarangLamp", false)
	house.set_light("AnbangLamp", true)   # 안방에만 아직 불이 켜져 있다
	player.place(house.marker("Sarang_PlayerBed").global_position, house.marker("Sarang_PlayerBed").global_rotation_degrees.y)
	player.lie(true)
	grandpa.visible = false
	grandpa.set_gaze_enabled(false)
	hud.set_eyelids(0.0, 0.0)
	_enter(step)


func on_interact(id: String) -> void:
	if id == "listen_door" and step == Step.FREE and not listened:
		_listen(_token)


func on_zone_entered(zone_id: String) -> void:
	# 사랑채를 나갔다가 다시 들어오면 잠자리로 (엿듣든 말든)
	if zone_id == "sarang" and step == Step.FREE and left_sarang:
		_advance(Step.SLEEP)


func on_zone_exited(zone_id: String) -> void:
	if zone_id == "sarang" and step == Step.FREE:
		left_sarang = true


func _advance(next_step: Step) -> void:
	if NEXT.get(step, -1) != next_step:
		return
	step = next_step
	_token += 1
	step_changed.emit(step)
	_enter(step)


func _enter(s: Step) -> void:
	match s:
		Step.WAKE:
			_run_wake(_token)
		Step.FREE:
			player.lie(false)
			hud.say("d2n_voices")
		Step.SLEEP:
			_run_sleep(_token)
		Step.END:
			_end_sequence()


func _run_wake(token: int) -> void:
	await _wait(1.0)
	if not _alive(token): return
	await hud.set_eyelids(1.0, 2.0).finished
	if not _alive(token): return
	hud.say("d2n_wake")
	await hud.subtitles.finished
	if not _alive(token): return
	await _wait(1.5)
	if not _alive(token): return
	_advance(Step.FREE)


func _listen(token: int) -> void:
	listened = true
	house.deactivate_prop("ListenDoor")
	for id in ["d2n_parents_1", "d2n_parents_2", "d2n_parents_3"]:
		hud.say(id)
	await hud.subtitles.finished
	if not _alive(token): return
	Notebook.add("heard_parents")
	GameProgress.set_flag("heard_parents", true)
	await _wait(1.2)
	if not _alive(token): return
	# 들킨 것 같다. 안방 불이 꺼진다.
	hud.say("d2n_parents_4")
	house.set_light("AnbangLamp", false)
	hud.set_objective(Lines.ui("objective_sleep"))


func _run_sleep(token: int) -> void:
	hud.set_objective("")
	player.story_locked = true
	# 방문 밖에 할아버지가 서 있다 (그림자처럼)
	var door := house.marker("Sarang_Door_Out")
	grandpa.place(door.global_position, door.global_rotation_degrees.y + 180.0)
	grandpa.visible = true
	grandpa.turn_head_to(player.camera.global_position, 0.0)
	await _wait(0.8)
	if not _alive(token): return
	hud.say("d2n_grandpa_door")
	await hud.subtitles.finished
	if not _alive(token): return
	await hud.set_eyelids(0.0, 1.8).finished
	if not _alive(token): return
	_advance(Step.END)


func _end_sequence() -> void:
	await hud.fade_to_black(1.0).finished
	if not is_inside_tree():
		return
	GameProgress.end_day(DAY)   # 엿들은 것(플래그)을 저장한다. 다음은 3일차.
	go_next("end_prototype")


func debug_skip() -> void:
	if not debug_enabled:
		return
	match step:
		Step.WAKE:
			hud.set_eyelids(1.0, 0.0)
			hud.subtitles.clear_queue()
			_advance(Step.FREE)
		Step.FREE:
			_advance(Step.SLEEP)
		Step.SLEEP:
			_advance(Step.END)
		Step.END:
			pass
