# 마지막 밤 — 굿. 시작할 때 결말을 한 번 정한다 (GameProgress.decide_ending, 노션 「결말 판정 로직」).
#   rescue  : 가족이 「마을 잔치」에 나간 뒤 뒷문으로 → 당집, 아저씨가 소동을 일으킨 틈에 친구를 데리고 나온다
#             → 산길 갈림길(한쪽 횃불만 꺼진다) → 마을 입구 장승 앞, 아빠 차 「…타.」
#   madness : 문을 잠그고 기다린다. 방울 소리가 다가왔다 멀어진다. 새벽에 사랑채에서 친구 목소리. 사랑채는 비어 있다.
#   revenge : 기다리는 밤은 같다. 새벽, 마당에 그 남자가 안방 쪽을 보고 서 있다. 화면은 여기까지.
# 기준: 노션 「2·3일차와 마지막 밤 장면 상세 (제안)」 마지막 밤 🟡. 폭력은 보여주지 않는다.
extends SceneDirector

enum Step { DEPART, NIGHT, ESCAPE, DAWN, END }

const NEXT := {
	Step.DEPART: Step.NIGHT,
	Step.NIGHT: Step.ESCAPE,   # rescue만
	Step.ESCAPE: Step.END,
	Step.DAWN: Step.END,
}
const WAIT_BELL := 18.0       # 기다리는 밤: 방울 소리가 오기까지
const WAIT_DAWN := 20.0       # 그 뒤 새벽까지
const NOISE_DELAY := 3.0      # 당집에 닿고 아저씨가 소동을 일으키기까지

@export var house: House
@export var mom: Person
@export var dad: Person
@export var grandma: Person
@export var grandpa: Grandpa
@export var friend: Person
@export var chief: Person
@export var ajussi: Person
var villagers: Array = []   # 굿에 모인 마을 사람들 (Characters/RitualV*)

var step: Step = Step.DEPART
var ending := ""
var friend_rescued := false
var noise_started := false
var opened_sarang := false


func _init() -> void:
	next_scene = "res://scenes/epilogue.tscn"


func _ready() -> void:
	wire(house)
	for c in get_parent().get_node("Characters").get_children():
		if c.name.begins_with("RitualV"):
			villagers.append(c)
	ending = GameProgress.decide_ending()
	GameProgress.set_flag("ending", ending)
	house.apply_preset("night")
	house.set_tv(false)
	house.close_gate()
	house.set_back_gate(false)
	player.place(house.marker("Last_Player").global_position, house.marker("Last_Player").global_rotation_degrees.y)
	for pair in [[mom, "Yard_Walk_B"], [dad, "Yard_Walk_C"], [grandma, "Yard_Walk_A"]]:
		var person: Person = pair[0]
		person.seated = false
		_place(person, pair[1])
		person.turn_head_to(player.camera.global_position, 0.0)
	grandpa.visible = false
	friend.visible = false
	chief.visible = false
	ajussi.visible = false
	for v in villagers:
		v.visible = false
	for person in [mom, dad, grandma, friend, chief, ajussi]:
		person.set_gaze_enabled(false)
	_enter(step)


func on_interact(id: String) -> void:
	match id:
		"take_friend":
			if step == Step.ESCAPE and noise_started and not friend_rescued:
				_take_friend(_token)
		"dad_car":
			if step == Step.ESCAPE and friend_rescued:
				_get_in_car(_token)
		"sarang_door":
			if step == Step.DAWN and ending == "madness" and not opened_sarang:
				_open_sarang(_token)


func on_zone_entered(zone_id: String) -> void:
	match zone_id:
		"shrine":
			if step == Step.ESCAPE and not noise_started:
				_ritual(_token)
		"escape_fork":
			if step == Step.ESCAPE and friend_rescued and not GameProgress.get_flag("saw_torch_out", false):
				GameProgress.set_flag("saw_torch_out", true)
				hud.say("ln_torch_out")
				house.set_torches(false)


func _advance(next_step: Step) -> void:
	var ok: bool = NEXT.get(step, -1) == next_step or (step == Step.NIGHT and next_step == Step.DAWN)
	if not ok:
		return
	step = next_step
	_token += 1
	step_changed.emit(step)
	_enter(step)


func _enter(s: Step) -> void:
	match s:
		Step.DEPART:
			_run_depart(_token)
		Step.NIGHT:
			if ending == "rescue":
				_advance(Step.ESCAPE)
			else:
				_run_wait(_token)
		Step.ESCAPE:
			house.activate_day("4")
			house.set_back_gate(true)
			house.set_torches(true)
			house.set_gut(true)
			_set_ritual(true)
			hud.set_objective(Lines.ui("objective_backdoor"))
		Step.DAWN:
			_run_dawn(_token)
		Step.END:
			_end_sequence()


func _run_depart(token: int) -> void:
	await hud.fade_to_black(0.0).finished
	hud.show_title(Lines.text("title_last_night"))
	await _wait(2.5)
	if not _alive(token): return
	hud.hide_title()
	await hud.fade_from_black(1.5).finished
	if not _alive(token): return
	hud.say("ln_mom")
	hud.say("ln_grandma")
	hud.say("ln_dad")
	Notebook.add("rule_grandma_lastnight")
	await hud.subtitles.finished
	if not _alive(token): return
	# 가족이 대문 밖으로 나간다. 대문이 밖에서 잠긴다.
	house.open_gate()
	for person in [mom, dad, grandma]:
		person.reset_head(0.2)
		person.walk_to(house.marker("Gate_Friend").global_position, 4.0)
	await _wait(4.2)
	if not _alive(token): return
	for person in [mom, dad, grandma]:
		person.visible = false
	house.close_gate()
	_advance(Step.NIGHT)


# ---------- rescue ----------

func _set_ritual(on: bool) -> void:
	_place(friend, "Ritual_Friend")
	friend.seated = true
	friend.visible = on
	_place(chief, "Ritual_Chief")
	chief.visible = on
	for i in villagers.size():
		_place(villagers[i], "Ritual_V%d" % (i + 1))
		villagers[i].visible = on


func _ritual(token: int) -> void:
	noise_started = true
	house.play_bell()
	await _wait(NOISE_DELAY)
	if not _alive(token): return
	# 아저씨가 반대편에서 소동을 일으킨다. 굿 소리가 뚝 그치고 사람들이 그쪽으로 몰려간다.
	house.set_gut(false)
	hud.say("ln_ajussi_noise")
	var crowd: Array = villagers.duplicate()
	crowd.append(chief)
	for v in crowd:
		v.walk_to(v.global_position + Vector3(14, 0, 4), 5.0)
	await _wait(5.2)
	if not _alive(token): return
	for v in crowd:
		v.visible = false
	friend.set_interaction("take_friend", Lines.ui("prompt_take_friend"))


func _take_friend(token: int) -> void:
	friend_rescued = true
	friend.set_interaction("")
	friend.seated = false
	hud.say("ln_friend_found")
	hud.say("ln_friend_run")
	var follow := friend.get_node_or_null("Follow")
	if follow:
		follow.target = player
		follow.active = true
	hud.set_objective(Lines.ui("objective_escape"))
	GameProgress.set_flag("rescued_friend", true)
	await hud.subtitles.finished
	if not _alive(token): return


func _get_in_car(token: int) -> void:
	player.story_locked = true
	hud.set_objective("")
	dad.visible = true
	_place(dad, "Entrance_Player")
	dad.turn_head_to(player.camera.global_position, 0.3)
	hud.say("ln_dad_car")
	await hud.subtitles.finished
	if not _alive(token): return
	_advance(Step.END)


# ---------- madness / revenge: 기다리는 밤 ----------

func _run_wait(token: int) -> void:
	hud.set_objective(Lines.ui("objective_wait"))
	house.set_gut(true)   # 뒷산에서 굿 소리가 멀리 들린다
	await _wait(WAIT_BELL - 4.0)
	if not _alive(token): return
	house.set_gut(false)   # 뚝 그친다. 집 안 불이 깜빡이다 꺼지고, 몇 초 조용하다가 방울 소리가 가까이 온다.
	house.flicker_house_lights(false)
	await _wait(4.0)
	if not _alive(token): return
	house.play_bell()
	hud.say("ln_bell_near")
	await _wait(WAIT_DAWN)
	if not _alive(token): return
	_advance(Step.DAWN)


func _run_dawn(token: int) -> void:
	house.apply_preset_blend("night", "dusk", 0.6)   # 푸르스름한 새벽
	house.flicker_house_lights(true)
	hud.set_objective("")
	if ending == "revenge":
		_place(ajussi, "Yard_Ajussi")
		ajussi.visible = true
		await _wait(1.0)
		if not _alive(token): return
		hud.say("ln_ajussi_yard")
		await hud.subtitles.finished
		if not _alive(token): return
		await _wait(2.0)
		if not _alive(token): return
		_advance(Step.END)
		return
	# madness: 사랑채에서 친구 목소리. 열어도 안 열어도 같다.
	house.activate_day("4")
	hud.say("ln_friend_voice")
	await _wait(12.0)
	if _alive(token) and not opened_sarang:
		_open_sarang(token)


func _open_sarang(token: int) -> void:
	opened_sarang = true
	house.deactivate_prop("SarangKnock")
	hud.say("ln_sarang_empty")
	await hud.subtitles.finished
	if not _alive(token): return
	await _wait(1.5)
	if not _alive(token): return
	_advance(Step.END)


func _end_sequence() -> void:
	player.story_locked = true
	house.set_gut(false)
	await hud.fade_to_black(2.5).finished
	if not is_inside_tree():
		return
	GameProgress.set_flag("saw_ending_" + ending, true)
	GameProgress.end_day(4)
	go_next("end_" + ending)


func _place(person: Person, marker_name: String) -> void:
	var m := house.marker(marker_name)
	person.place(m.global_position, m.global_rotation_degrees.y)


func debug_skip() -> void:
	if not debug_enabled:
		return
	match step:
		Step.DEPART:
			hud.subtitles.clear_queue()
			hud.hide_title()
			hud.fade_from_black(0.01)
			for person in [mom, dad, grandma]:
				person.visible = false
			_advance(Step.NIGHT)
		Step.NIGHT:
			_advance(Step.DAWN)
		Step.ESCAPE:
			if not noise_started:
				_ritual(_token)
			elif not friend_rescued:
				_take_friend(_token)
			else:
				_advance(Step.END)
		Step.DAWN:
			_advance(Step.END)
		Step.END:
			pass
