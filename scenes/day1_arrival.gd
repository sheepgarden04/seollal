# 1일차 해 질 녘: 할머니 댁 대문 앞에서 내려 인사 → 들어가면 저녁 밥상. 씬의 Director(Node)에 붙인다.
# 기준: 노션 「스토리 원안」 — 할머니 댁에서 할아버지와 할머니를 만난다. 할아버지는 나에게만 보이는 존재지만
#   초반엔 눈치채지 못한다. 할머니·할아버지가 "어서 와" 하면 가족이 "네, 오랜만이에요" 하는 식이라 자연스럽다.
# 가족은 할아버지에게 직접 말을 걸지 않는다. 대답은 할머니에게 한 말로 들릴 수 있다. (스토리 원안 구조화의 단서 제안)
extends Node

enum Step { GREET, ENTER, END }

signal step_changed(step: int)
signal finished

const NEXT := {
	Step.GREET: Step.ENTER,
	Step.ENTER: Step.END,
}

@export var house: House
@export var player: Player
@export var hud: HUD
@export var mom: Person
@export var dad: Person
@export var friend: Person
@export var grandma: Person
@export var grandpa: Grandpa
@export var debug_enabled := OS.is_debug_build()
@export_file("*.tscn") var next_scene := "res://scenes/day1_evening.tscn"

var step: Step = Step.GREET
var _token := 0


func _ready() -> void:
	var interact: PlayerInteract = player.get_node("Camera3D/Interact")
	interact.controller = self
	interact.focus_changed.connect(hud.set_prompt)
	hud.interact_pressed.connect(interact.try_interact)
	hud.ui_lock_changed.connect(func(locked: bool) -> void: player.input_locked = locked)
	hud.debug_pressed.connect(debug_skip)
	for zone in house.zones():
		zone.controller = self
	house.apply_preset("dusk")
	house.set_light("GateLamp", true)
	house.open_gate()
	player.place(house.marker("Arrive_Player").global_position, house.marker("Arrive_Player").global_rotation_degrees.y)
	player.sit(false)
	player.move_locked = true
	for pair in [[mom, "Arrive_Mom"], [dad, "Arrive_Dad"], [friend, "Arrive_Friend"], [grandma, "Arrive_Grandma"], [grandpa, "Arrive_Grandpa"]]:
		var person: Person = pair[0]
		person.seated = false
		_place(person, pair[1])
	for person in [mom, dad, friend, grandma, grandpa]:
		person.set_gaze_enabled(false)
	_enter(step)


func on_interact(_id: String) -> void:
	pass


func on_zone_entered(zone_id: String) -> void:
	# 대문 안 마당으로 들어서면 저녁 밥상으로
	if zone_id == "yard" and step == Step.ENTER:
		_advance(Step.END)


func _advance(next_step: Step) -> void:
	if NEXT.get(step, -1) != next_step:
		return
	step = next_step
	_token += 1
	step_changed.emit(step)
	_enter(step)


func _alive(token: int) -> bool:
	return is_inside_tree() and token == _token


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _enter(s: Step) -> void:
	match s:
		Step.GREET:
			_run_greet(_token)
		Step.ENTER:
			# 가족이 먼저 들어간다. 이제 걸어서 따라 들어갈 수 있다.
			player.move_locked = false
			for pair in [[grandma, "Yard_Walk_A"], [mom, "Yard_Walk_B"], [dad, "Yard_Walk_C"], [friend, "Yard_Walk_D"]]:
				_walk(pair[0], pair[1], 3.5)
			_grandpa_follows(_token)
		Step.END:
			_end_sequence()


func _run_greet(token: int) -> void:
	await hud.fade_to_black(0.0).finished
	await _wait(0.5)
	if not _alive(token): return
	await hud.fade_from_black(1.5).finished
	if not _alive(token): return
	# 할머니와 할아버지가 대문 안에서 맞는다. 가족은 할머니를 보고 대답한다.
	grandma.turn_head_to(player.camera.global_position, 0.3)
	grandpa.turn_head_to(player.camera.global_position, 0.3)
	hud.say("grandma_welcome")
	hud.say("grandpa_welcome")
	await hud.subtitles.finished
	if not _alive(token): return
	mom.turn_head_to(grandma.global_position + Vector3(0, 1.5, 0), 0.3)
	hud.say("family_reply")
	await hud.subtitles.finished
	if not _alive(token): return
	friend.turn_head_to(grandma.global_position + Vector3(0, 1.5, 0), 0.3)
	grandma.turn_head_to(friend.global_position + Vector3(0, 1.5, 0), 0.4)
	hud.say("friend_greet")
	hud.say("grandma_to_friend")
	hud.say("mom_cut_in")
	hud.say("friend_alone")
	await hud.subtitles.finished
	if not _alive(token): return
	# 🟡 할머니가 친구를 한참 본다. 웃지도 않는다. (원안 추가 2026-10-22: 친구는 혼자 산다)
	await _wait(1.8)
	if not _alive(token): return
	hud.say("grandma_alone")
	Notebook.add("heard_grandma_alone")
	await hud.subtitles.finished
	if not _alive(token): return
	await _wait(0.8)
	if not _alive(token): return
	grandma.turn_head_to(player.camera.global_position, 0.3)
	hud.say("grandma_inside")
	await hud.subtitles.finished
	if not _alive(token): return
	_advance(Step.ENTER)


# 할아버지는 조금 늦게, 발소리 없이 따라 들어간다
func _grandpa_follows(token: int) -> void:
	await _wait(1.2)
	if not _alive(token): return
	await grandpa.walk_to(house.marker("Yard_Walk_E").global_position, 4.0)


func _walk(person: Person, marker_name: String, seconds: float) -> void:
	person.reset_head(0.2)
	person.walk_to(house.marker(marker_name).global_position, seconds)


func _end_sequence() -> void:
	player.input_locked = true
	await hud.fade_to_black(1.5).finished
	if not is_inside_tree():
		return
	finished.emit()
	if next_scene != "":
		get_tree().change_scene_to_file(next_scene)


func _place(person: Person, marker_name: String) -> void:
	var m := house.marker(marker_name)
	person.place(m.global_position, m.global_rotation_degrees.y)


func _unhandled_input(event: InputEvent) -> void:
	if debug_enabled and event.is_action_pressed("debug_next"):
		debug_skip()


func debug_skip() -> void:
	if not debug_enabled:
		return
	match step:
		Step.GREET:
			Notebook.add("heard_grandma_alone")
			hud.subtitles.clear_queue()
			hud.fade_from_black(0.01)
			_advance(Step.ENTER)
		Step.ENTER:
			_advance(Step.END)
		Step.END:
			pass
