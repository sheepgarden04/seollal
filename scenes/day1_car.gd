# 1일차 오후: 차 안 → 마을 입구에서 이장의 규칙. 씬의 Director(Node)에 붙인다.
# 기준: 노션 「스토리 원안」(설을 맞아 가족·친구와 할머니 댁에 간다, 마을에 들어갈 때 이장이 규칙을 몇 개 알려준다),
#   「데모 긴장 설계」 0~4분(밝고 평범한 분위기, 🟡 이장이 친구를 오래 보는 작은 어긋남)
# 차 안에서는 뒷좌석에 앉아 시점만 돌린다. 누군가를 1.5초 바라보면 그 사람의 대사.
extends SceneDirector

enum Step { RIDE, GATE, LEAVE }


const TALK_GAP := 2.5       # 차 안 대화 사이 쉬는 시간 (임시값)
const LOOK_LINES := {
	"friend": "look_car_friend",
	"mom": "look_car_mom",
	"dad": "look_car_dad",
}
const NEXT := {
	Step.RIDE: Step.GATE,
	Step.GATE: Step.LEAVE,
}

@export var car: Car
@export var mom: Person
@export var dad: Person
@export var friend: Person
@export var chief: Person   # 이장

var step: Step = Step.RIDE


func _init() -> void:
	next_scene = "res://scenes/day1_arrival.tscn"


func _ready() -> void:
	wire()
	var gaze: GazeTalk = player.get_node("Camera3D/GazeTalk")
	gaze.looked_long.connect(_on_looked_long)
	player.place(car.marker("Seat_Player").global_position, car.marker("Seat_Player").global_rotation_degrees.y)
	player.sit(true)
	for pair in [[mom, "Seat_Mom"], [dad, "Seat_Dad"], [friend, "Seat_Friend"]]:
		var person: Person = pair[0]
		person.seated = true
		_place(person, pair[1])
	_place(chief, "Chief_Window")
	chief.set_gaze_enabled(false)
	chief.visible = false   # 장승 앞에 차가 멈춘 뒤에야 나타난다 (달리는 동안 같이 움직이지 않게)
	_enter(step)


func _advance(next_step: Step) -> void:
	if NEXT.get(step, -1) != next_step:
		return
	step = next_step
	_token += 1
	step_changed.emit(step)
	_enter(step)




func _enter(s: Step) -> void:
	match s:
		Step.RIDE:
			_run_ride(_token)
		Step.GATE:
			_run_gate(_token)
		Step.LEAVE:
			_run_leave(_token)


# ---------- 차 안 ----------

func _run_ride(token: int) -> void:
	hud.set_eyelids(1.0, 0.0)
	var black := hud.fade_to_black(0.0)
	await black.finished
	hud.show_title(Lines.text("title_opening"))
	await _wait(2.5)
	if not _alive(token): return
	hud.hide_title()
	await hud.fade_from_black(1.5).finished
	if not _alive(token): return
	await _wait(3.0)
	if not _alive(token): return
	# 차 안의 평범한 대화. 신호가 안 잡힌다(데모 엔딩에서 문자가 아침에야 도착하는 이유),
	# 친구는 혼자 산다(원안 추가 2026-10-22), 할머니가 손님을 유난히 반긴다.
	var i := 1
	while Lines.has_line("car_talk_%d" % i):
		hud.say("car_talk_%d" % i)
		await hud.subtitles.finished
		if not _alive(token): return
		await _wait(TALK_GAP)
		if not _alive(token): return
		i += 1
	await _wait(3.0)
	if not _alive(token): return
	hud.say("car_dad_almost")
	await _wait(4.0)
	if not _alive(token): return
	_advance(Step.GATE)


func _on_looked_long(speaker_id: String) -> void:
	if step != Step.RIDE or not LOOK_LINES.has(speaker_id):
		return
	hud.say(LOOK_LINES[speaker_id])


# ---------- 마을 입구: 이장 ----------

func _run_gate(token: int) -> void:
	# 차가 장승 앞에 멈춘다. 이장이 오른쪽 창 밖에 서 있다.
	await hud.fade_to_black(1.0).finished
	if not _alive(token): return
	car.stop_now()
	car.set_gate_visible(true)
	chief.visible = true
	chief.turn_head_to(player.camera.global_position, 0.0)
	await hud.fade_from_black(1.0).finished
	if not _alive(token): return
	hud.say("chief_greet")
	hud.say("chief_dad_reply")
	await hud.subtitles.finished
	if not _alive(token): return
	# 🟡 이장이 뒷좌석의 친구를 한참 본다
	chief.turn_head_to(friend.global_position + Vector3(0, 1.0, 0), 0.6)
	await _wait(2.2)
	if not _alive(token): return
	hud.say("chief_friend")
	hud.say("chief_dad_friend")
	hud.say("chief_alone")
	await hud.subtitles.finished
	if not _alive(token): return
	# 🟡 대답이 한 박자 늦다. 다정한 말인데 확인하는 말처럼 들린다.
	await _wait(1.6)
	if not _alive(token): return
	hud.say("chief_alone_2")
	Notebook.add("heard_chief_alone")
	await hud.subtitles.finished
	if not _alive(token): return
	chief.turn_head_to(player.camera.global_position, 0.4)
	for id in ["chief_rule_1", "chief_rule_2", "chief_rule_3"]:
		hud.say(id)
	await hud.subtitles.finished
	if not _alive(token): return
	Notebook.add("rule_chief_shrine")
	Notebook.add("rule_chief_empty_house")
	Notebook.add("rule_chief_after_dark")
	hud.say("chief_bye")
	await hud.subtitles.finished
	if not _alive(token): return
	_advance(Step.LEAVE)


func _run_leave(token: int) -> void:
	car.set_target_speed(8.0)
	await _wait(1.5)
	if not _alive(token): return
	await hud.fade_to_black(1.5).finished
	if not _alive(token): return
	go_next()


func _place(person: Person, marker_name: String) -> void:
	var m := car.marker(marker_name)
	person.place(m.global_position, m.global_rotation_degrees.y)


# ---------- 디버그 (테스트 전용) ----------


func debug_skip() -> void:
	if not debug_enabled:
		return
	match step:
		Step.RIDE:
			hud.hide_title()
			hud.fade_from_black(0.01)
			_advance(Step.GATE)
		Step.GATE:
			for id in ["heard_chief_alone", "rule_chief_shrine", "rule_chief_empty_house", "rule_chief_after_dark"]:
				Notebook.add(id)
			hud.subtitles.clear_queue()
			_advance(Step.LEAVE)
		Step.LEAVE:
			pass
