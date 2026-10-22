# 1일차 저녁 프로토타입 장면 진행. 씬의 Director(Node)에 붙인다.
# 기준: 노션 「프로토타입 대본 — 1일차 저녁 (제안)」, 「구현 초안 — 1일차 저녁 프로토타입 코드 (제안)」
#   장면 1 저녁 식사(앉아서 바라보기 대사) → 장면 2 부엌, 할아버지와 둘만 →
#   장면 3 할머니의 규칙 → 장면 4 골목, 방울 소리 선택 → 1일차 밤
# - 바로 다음 단계로만 이동한다. 대기는 토큰으로 무효화한다 (데이터센터 때 패턴 재사용)
# - 대사는 data/lines_ko.json, 수첩 항목은 data/notebook_entries.json 에 있다
# - 할아버지는 항상 별도 노드다
extends Node

enum Step { DINNER, KITCHEN, GRANDMA_RULES, ALLEY, END }

signal step_changed(step: int)
signal finished

const DAY := 1
const DINNER_SECONDS := 90.0        # 임시값. 테스트 후 조절 (구현 초안)
const STARE_SECONDS := 2.0           # 고개를 돌린 뒤 빤히 보는 시간
const GRANDPA_WALK_SECONDS := 2.5
const RETURN_DELAY := 4.0            # 골목 선택 결과 뒤 돌아오는 길이 열리기까지
const FIGURE_SECONDS := 1.0          # 산 아래 사람은 보이고 1초 뒤 사라진다
const FIGURE_TIMEOUT := 8.0          # 끝내 보지 않아도 이 시간이 지나면 사라진다
const CONFLICT_TOAST_DELAY := 3.2
const BROADCAST_DELAY := 3.0         # 골목에 나선 뒤 마을 방송이 나오기까지

const NEXT := {
	Step.DINNER: Step.KITCHEN,
	Step.KITCHEN: Step.GRANDMA_RULES,
	Step.GRANDMA_RULES: Step.ALLEY,
	Step.ALLEY: Step.END,
}

const LOOK_LINES := {
	"mom": "look_mom",
	"dad": "look_dad",
	"grandma": "look_grandma",
	"friend": "look_friend",
	"grandpa": "look_grandpa",
}

@export var house: House
@export var player: Player
@export var hud: HUD
@export var mom: Person
@export var dad: Person
@export var grandma: Person
@export var friend: Person
@export var grandpa: Grandpa
@export var chief: Person          # 이장
@export var shaman: Person         # 무당집 사람
@export var store_owner: Person    # 구멍가게 주인
@export var figure: Person         # 산 아래 어둠 속의 사람
@export var debug_enabled := OS.is_debug_build()
# 비워 두면 이 장면만으로 끝난다(하루 끝 저장 + 끝 화면). 데모에서는 1일차 밤으로 이어진다.
@export_file("*.tscn") var next_scene := "res://scenes/day1_night.tscn"

var step: Step = Step.DINNER

# 장면 안의 세부 진행
var water_done := false
var kitchen_done := false
var grandma_glanced := false
var grandma_called := false
var rules_started := false
var rules_done := false
var bell_heard := false
var alley_choice_made := false
var returning := false
var figure_shown := false
var broadcast_heard := false

var _token := 0
var _awaiting_rules_choice := false
var _interact: PlayerInteract
var _gaze: GazeTalk


func _ready() -> void:
	_interact = player.get_node("Camera3D/Interact")
	_gaze = player.get_node("Camera3D/GazeTalk")
	_interact.controller = self
	_interact.focus_changed.connect(hud.set_prompt)
	_gaze.looked_long.connect(_on_looked_long)
	hud.interact_pressed.connect(_interact.try_interact)
	hud.ui_lock_changed.connect(func(locked: bool) -> void: player.ui_locked = locked)
	hud.choice_made.connect(_on_choice)
	hud.debug_pressed.connect(debug_skip)
	hud.restart_pressed.connect(_on_restart)
	Notebook.conflict_found.connect(_on_conflict_found)
	for zone in house.zones():
		zone.controller = self
	house.apply_preset("dusk")
	house.set_ambience_muted(false)
	_setup_dinner()
	_enter(step)


func _exit_tree() -> void:
	if Notebook.conflict_found.is_connected(_on_conflict_found):
		Notebook.conflict_found.disconnect(_on_conflict_found)
	if house:
		house.set_ambience_muted(false)


# ---------- 다른 스크립트가 호출 ----------

func on_interact(id: String) -> void:
	match id:
		"water_jar":
			if step == Step.KITCHEN and not water_done:
				water_done = true
				hud.set_objective("")
				# 물을 뜨는 사이 할아버지는 움직이지 않는다. 이제 말을 걸 수 있다.
				grandpa.set_interaction("grandpa", Lines.ui("prompt_talk"))
		"grandpa":
			if step == Step.KITCHEN and water_done and not kitchen_done:
				kitchen_done = true
				grandpa.set_interaction("")
				_kitchen_moment()
		"grandma":
			if step == Step.GRANDMA_RULES and grandma_called and not rules_started:
				_grandma_rules()
		"wall_gap":
			if step == Step.ALLEY and bell_heard and not alley_choice_made:
				_alley_result(true)


func on_zone_entered(zone_id: String) -> void:
	match zone_id:
		"daecheong":
			# 대청으로 돌아오면 할아버지 자리는 비어 있다. 할머니만 빈자리를 한 번 본다.
			if step == Step.GRANDMA_RULES and not grandma_glanced and not grandma_called:
				grandma_glanced = true
				_grandma_glance()
		"gate":
			if step == Step.GRANDMA_RULES and not grandma_called:
				_call_grandma()
		"porch":
			# 할머니 앞까지 오면 말을 걸지 않아도 이야기를 시작한다
			if step == Step.GRANDMA_RULES and grandma_called and not rules_started:
				_grandma_rules()
		"alley_enter":
			if step == Step.GRANDMA_RULES and rules_done:
				_advance(Step.ALLEY)
		"alley_mid":
			if step == Step.ALLEY and not bell_heard:
				_bell_moment()
		"store":
			if step == Step.ALLEY and bell_heard and not alley_choice_made:
				_alley_result(false)
		"return":
			if step == Step.ALLEY and returning and not figure_shown:
				_show_figure()


# ---------- 단계 ----------

func _advance(next_step: Step) -> void:
	if NEXT.get(step, -1) != next_step:
		return
	step = next_step
	_token += 1
	step_changed.emit(step)
	_enter(step)


func _wait_then_advance(seconds: float, expected: Step, next_step: Step) -> void:
	var token := _token
	await get_tree().create_timer(seconds).timeout
	if not is_inside_tree() or token != _token or step != expected:
		return
	_advance(next_step)


func _enter(s: Step) -> void:
	match s:
		Step.DINNER:
			var i := 1
			while Lines.has_line("dinner_auto_%d" % i):
				hud.say("dinner_auto_%d" % i)
				i += 1
			_wait_then_advance(DINNER_SECONDS, Step.DINNER, Step.KITCHEN)
		Step.KITCHEN:
			hud.say("dinner_end")
			player.sit(false)
			# 식사 후 친구는 사랑채에 짐을 풀러 갔다
			friend.visible = false
			friend.set_gaze_enabled(false)
			# 부엌 문을 들어서면 할아버지가 이미 거기 있다 (언제 지나갔는지 모른다)
			grandpa.seated = false
			_place(grandpa, "Kitchen_Grandpa")
			hud.set_objective(Lines.ui("objective_water"))
		Step.GRANDMA_RULES:
			pass
		Step.ALLEY:
			# 친구와 함께 나선다
			friend.visible = true
			friend.seated = false
			_place(friend, "Gate_Friend")
			var follow := friend.get_node_or_null("Follow")
			if follow:
				follow.target = player
				follow.active = true
			hud.say("alley_friend_store")
			_broadcast(_token)
		Step.END:
			_end_sequence()


func _setup_dinner() -> void:
	player.place(house.marker("Seat_Player").global_position, house.marker("Seat_Player").global_rotation_degrees.y)
	player.sit(true)
	for pair in [[mom, "Seat_Mom"], [dad, "Seat_Dad"], [grandma, "Seat_Grandma"], [friend, "Seat_Friend"], [grandpa, "Seat_Grandpa"]]:
		var person: Person = pair[0]
		person.seated = true
		_place(person, pair[1])
	_place(chief, "Yard_Chief")
	_place(shaman, "Yard_Shaman")
	_place(store_owner, "Store_Owner")
	_place(figure, "Mountain_Figure")
	figure.visible = false
	grandpa.set_hidden_for_replay(false)


# ---------- 장면 1: 저녁 식사 ----------

func _on_looked_long(speaker_id: String) -> void:
	if step != Step.DINNER or not LOOK_LINES.has(speaker_id):
		return
	hud.say(LOOK_LINES[speaker_id])
	match speaker_id:
		"grandpa":
			# 가족 아무도 반응하지 않는다. 수첩에는 「들은 말」로 적힌다.
			GameProgress.set_flag("looked_at_grandpa_dinner", true)
			Notebook.add("heard_grandpa_alone")
		"grandma":
			# 중간에 한 번, 할아버지 자리를 힐끗 본다
			_glance_at_seat(grandma, 1.0)


# ---------- 장면 2: 부엌 ----------

func _kitchen_moment() -> void:
	var token := _token
	hud.say("kitchen_call")
	# 부르는 순간 아궁이 불 소리만 남기고 나머지는 끊는다
	house.set_ambience_muted(true)
	grandpa.snap_look_at(player.camera.global_position)
	await get_tree().create_timer(STARE_SECONDS + 0.2).timeout
	if not is_inside_tree() or token != _token:
		return
	hud.say("kitchen_ask")
	await get_tree().create_timer(Subtitles.duration_for(Lines.text("kitchen_ask"))).timeout
	if not is_inside_tree() or token != _token:
		return
	# 대답 없이 돌아서 뒷문으로 나간다. 발소리가 나지 않는다.
	grandpa.reset_head(0.3)
	await grandpa.walk_out(house.marker("Kitchen_BackDoor_Out").global_position, GRANDPA_WALK_SECONDS)
	if not is_inside_tree() or token != _token:
		return
	house.set_ambience_muted(false)
	_advance(Step.GRANDMA_RULES)


func _grandma_glance() -> void:
	_glance_at_seat(grandma, 1.2)


func _glance_at_seat(person: Person, seconds: float) -> void:
	person.turn_head_to(house.marker("Seat_Grandpa").global_position + Vector3(0, 1.0, 0), 0.4)
	await get_tree().create_timer(seconds).timeout
	if is_inside_tree():
		person.reset_head(0.4)


# ---------- 장면 3: 할머니의 규칙 ----------

func _call_grandma() -> void:
	grandma_called = true
	grandma.seated = true
	_place(grandma, "Porch_Grandma")
	grandma.set_gaze_enabled(false)
	grandma.set_interaction("grandma", Lines.ui("prompt_talk"))
	grandma.turn_head_to(player.camera.global_position, 0.4)
	hud.say("grandma_call")
	hud.set_objective(Lines.ui("objective_grandma"))


func _grandma_rules() -> void:
	rules_started = true
	grandma.set_interaction("")
	hud.set_objective("")
	grandma.turn_head_to(player.camera.global_position, 0.3)
	var token := _token
	for id in ["grandma_rule_1", "grandma_rule_2", "grandma_rule_3"]:
		hud.say(id)
	await hud.subtitles.finished
	if not is_inside_tree() or token != _token:
		return
	# 주인공이 수첩을 꺼낸다. 규칙 세 개가 「할머니 · 1일차 저녁」으로 적힌다.
	Notebook.add("rule_empty_house")
	Notebook.add("rule_bell_dont_look")
	Notebook.add("rule_no_such_person")
	_awaiting_rules_choice = true
	hud.show_choices([Lines.ui("choice_ask_friend"), Lines.ui("choice_leave")])


func _on_choice(index: int) -> void:
	if not _awaiting_rules_choice:
		return
	_awaiting_rules_choice = false
	if index == 0:
		# 첫 번째 진짜 단서. 이 선택을 하지 않으면 듣지 못한다.
		GameProgress.set_flag("asked_tell_friend", true)
		hud.say("ask_tell_friend")
		hud.say("grandma_answer_friend")
		Notebook.add("heard_grandma_guest")
	else:
		GameProgress.set_flag("asked_tell_friend", false)
	_finish_rules()


func _finish_rules() -> void:
	rules_done = true
	house.open_gate()


# ---------- 장면 4: 골목 ----------

# 🟡 해 질 녘 마을 방송. 평범한 안내인데 「손님」을 콕 집는다.
func _broadcast(token: int) -> void:
	await get_tree().create_timer(BROADCAST_DELAY).timeout
	if not is_inside_tree() or token != _token or bell_heard:
		return
	house.play_broadcast()
	await get_tree().create_timer(1.6).timeout
	if not is_inside_tree() or token != _token or bell_heard:
		return
	broadcast_heard = true
	for id in ["broadcast_1", "broadcast_2", "broadcast_3", "alley_friend_broadcast"]:
		hud.say(id)


func _bell_moment() -> void:
	bell_heard = true
	house.play_bell()
	# 수첩에 적힌 할머니의 규칙이 화면 구석에 잠깐 뜬다
	var rule := Notebook.get_entry("rule_bell_dont_look")
	if not rule.is_empty():
		hud.show_toast("%s\n(%s · %s)" % [rule["text"], rule["source"], rule["when"]], 3.0)
	# 동시에 할아버지 목소리가 귀에 가까이 들린다. 돌아보면 아무도 없다.
	hud.say("alley_grandpa_bell")
	Notebook.add("heard_grandpa_follow_bell")
	# 친구는 방울 소리는 들었지만 할아버지 목소리는 못 들었다
	hud.say("alley_friend_what")


func _alley_result(followed: bool) -> void:
	alley_choice_made = true
	GameProgress.set_flag("followed_bell", followed)
	if followed:
		# 담장 틈으로 무당집 마당. 이장이 내 뒤의 친구를 가리킨다. 눈이 마주치자 웃는다.
		chief.turn_head_to(friend.global_position + Vector3(0, 1.4, 0), 0.5)
		chief.point_at(friend.global_position + Vector3(0, 1.2, 0))
		var token := _token
		await get_tree().create_timer(1.5).timeout
		if not is_inside_tree() or token != _token:
			return
		chief.stop_pointing()
		chief.turn_head_to(player.camera.global_position, 0.3)
		hud.say("alley_chief")
	else:
		# 가게는 일찍 문을 닫았다. 유리문 너머로 주인이 우리를 보고 커튼을 내린다.
		store_owner.turn_head_to(player.camera.global_position, 0.4)
		house.lower_store_curtain()
		hud.say("alley_store_closed")
	_open_return_after_delay()


func _open_return_after_delay() -> void:
	var token := _token
	await get_tree().create_timer(RETURN_DELAY).timeout
	if is_inside_tree() and token == _token and step == Step.ALLEY:
		returning = true
		# 이미 돌아오는 길 구역 안에 서 있으면 들어오는 신호가 다시 오지 않는다
		for zone in house.zones():
			if zone.zone_id == "return" and (zone as Area3D).overlaps_body(player):
				on_zone_entered("return")


# 돌아오는 길. 산 아래 어둠 속에 누군가 서 있다. 1초 뒤 사라진다. 친구는 못 봤다.
func _show_figure() -> void:
	figure_shown = true
	figure.visible = true
	var token := _token
	var waited := 0.0
	while waited < FIGURE_TIMEOUT and not player.camera.is_position_in_frustum(figure.global_position + Vector3(0, 1.0, 0)):
		await get_tree().process_frame
		if not is_inside_tree() or token != _token:
			return
		waited += get_process_delta_time()
	await get_tree().create_timer(FIGURE_SECONDS).timeout
	if not is_inside_tree() or token != _token:
		return
	figure.visible = false
	_advance(Step.END)


# ---------- 끝 ----------

func _end_sequence() -> void:
	var follow := friend.get_node_or_null("Follow")
	if follow:
		follow.active = false
	player.story_locked = true
	await hud.fade_to_black(2.0).finished
	if not is_inside_tree():
		return
	hud.show_title(Lines.text("title_day1_night"))
	await get_tree().create_timer(3.0).timeout
	if not is_inside_tree():
		return
	finished.emit()
	if next_scene != "":
		# 1일차는 밤까지 이어진다. 저장은 1일차 밤이 끝날 때 한다.
		get_tree().change_scene_to_file(next_scene)
		return
	GameProgress.end_day(DAY)   # 하루가 끝날 때만 저장
	hud.show_end_panel(Lines.ui("end_prototype"), Lines.ui("button_restart"))


func _on_restart() -> void:
	get_tree().change_scene_to_file("res://ui/title_menu.tscn")


func _on_conflict_found(_a: String, _b: String) -> void:
	# 규칙이 화면 구석에 뜬 뒤에 「수첩에 뭔가 걸린다」를 띄운다
	await get_tree().create_timer(CONFLICT_TOAST_DELAY).timeout
	if is_inside_tree():
		hud.show_toast(Lines.ui("toast_conflict"), 2.0)


func _place(person: Person, marker_name: String) -> void:
	var m := house.marker(marker_name)
	person.place(m.global_position, m.global_rotation_degrees.y)


# ---------- 디버그 (테스트 전용) ----------

func _unhandled_input(event: InputEvent) -> void:
	if debug_enabled and event.is_action_pressed("debug_next"):
		debug_skip()


func debug_skip() -> void:
	if not debug_enabled:
		return
	match step:
		Step.DINNER:
			_advance(Step.KITCHEN)
		Step.KITCHEN:
			water_done = true
			kitchen_done = true
			hud.set_objective("")
			grandpa.set_hidden_for_replay(true)
			house.set_ambience_muted(false)
			_advance(Step.GRANDMA_RULES)
		Step.GRANDMA_RULES:
			if not grandma_called:
				_call_grandma()
			if not rules_done:
				rules_started = true
				hud.set_objective("")
				for id in ["rule_empty_house", "rule_bell_dont_look", "rule_no_such_person"]:
					Notebook.add(id)
				_finish_rules()
			# 골목 쪽(+Z)을 보도록 세운다
			player.place(house.marker("Gate_Friend").global_position + Vector3(0, 0, 1.5), 180.0)
			_advance(Step.ALLEY)
		Step.ALLEY:
			if not bell_heard:
				_bell_moment()
			elif not alley_choice_made:
				_alley_result(false)
			else:
				_advance(Step.END)
		Step.END:
			pass
