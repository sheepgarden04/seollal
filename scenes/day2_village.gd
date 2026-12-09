# 2일차 (설날): 아침 밥상의 거짓말 → 마을을 뒤지며 친구 찾기 → 해 지면 집으로. 씬의 Director(Node)에 붙인다.
# 기준: 노션 「스토리 원안」(다음 날 친구가 갑자기 안 보인다. 친구를 찾으러 마을을 뒤지며 마을 사람들을 만난다.
#   그들도 "이건 하면 안 돼", "여기서 뭐 해" 한다.), 「2일차 마을 탐색 구조와 대사 풀 (제안)」 🟡
# - 시간 칸 4개, 장소 6곳. 한 곳을 처음 제대로 조사할 때 한 칸이 줄고 해가 기운다. 한 번에 다 볼 수 없다.
# - 걸어 다니는 것은 시간을 쓰지 않는다. 사랑채 앞 운동화와 버스 시간표는 시간을 쓰지 않는 덤이다.
# - 할아버지는 아침 밥상에서 혼잣말을 하고, 오후에는 장독대 옆에 서 있다. 가족은 그를 보지 않는다.
extends SceneDirector

enum Step { BREAKFAST, EXPLORE, SUNSET, END }

const DAY := 2
const SLOTS := 4
const PLACES := ["store", "hall", "shaman", "empty_house", "mountain", "jangdok"]
const LOOK_LINES := {
	"mom": "look_d2_mom",
	"dad": "look_d2_dad",
	"grandma": "look_d2_grandma",
	"grandpa": "look_d2_grandpa",
}
const NEXT := {
	Step.BREAKFAST: Step.EXPLORE,
	Step.EXPLORE: Step.SUNSET,
	Step.SUNSET: Step.END,
}
const MAN_SECONDS := 1.2

@export var house: House
@export var mom: Person
@export var dad: Person
@export var grandma: Person
@export var grandpa: Grandpa
@export var chief: Person
@export var shaman: Person
@export var store_owner: Person
@export var man: Person
@export var snowfall: Snowfall

var step: Step = Step.BREAKFAST
var slots_left := SLOTS
var visited: Array[String] = []
var store_asked := false
var shaman_talks := 0
var chief_met := false
var in_empty_house := false

var _gaze: GazeTalk


func _init() -> void:
	next_scene = "res://scenes/day2_night.tscn"


func _ready() -> void:
	wire(house)
	_gaze = player.get_node("Camera3D/GazeTalk")
	_gaze.looked_long.connect(_on_looked_long)
	house.apply_preset("day_snow")
	house.activate_day(DAY)
	house.close_gate()
	player.place(house.marker("Seat_Player").global_position, house.marker("Seat_Player").global_rotation_degrees.y)
	player.sit(true)
	for pair in [[mom, "Seat_Mom"], [dad, "Seat_Dad"], [grandma, "Seat_Grandma"], [grandpa, "Seat_Grandpa"]]:
		var person: Person = pair[0]
		person.seated = true
		_place(person, pair[1])
	_place(chief, "Lane_Chief")
	chief.visible = false
	_place(shaman, "Yard_Shaman")
	_place(store_owner, "Store_Owner")
	_place(man, "Mountain_Man")
	man.visible = false
	for person in [chief, shaman, store_owner, man]:
		person.set_gaze_enabled(false)
	_enter(step)


func on_interact(id: String) -> void:
	if id == "friend_bowl":
		_note_free("FriendBowl", "seen_friend_bowl")
		return
	if step != Step.EXPLORE and step != Step.SUNSET:
		return
	match id:
		"friend_shoes":
			_note_free("FriendShoes", "seen_friend_shoes")
		"bus_sign":
			_note_free("BusSign", "seen_bus_timetable")
		"drink_pack":
			if _can_spend("store"):
				_note_free("DrinkPack", "seen_drink_pack")
				if store_asked:
					hud.say("d2_store_owner_3")
		"store_owner":
			if not store_asked and _spend("store"):
				store_asked = true
				store_owner.turn_head_to(player.camera.global_position, 0.6)
				for line in ["d2_store_owner_1", "d2_store_ask", "d2_store_owner_2", "d2_store_owner_rule"]:
					hud.say(line)
				Notebook.add("heard_store_never")
				Notebook.add("rule_store_yard")
				if Notebook.has_entry("seen_drink_pack"):
					hud.say("d2_store_owner_3")
				house.deactivate_prop("StoreDoor")
		"hall_door":
			if _spend("hall"):
				for line in ["d2_hall_voice", "d2_hall_ask", "d2_hall_close"]:
					hud.say(line)
				Notebook.add("rule_hall_wander")
				Notebook.add("seen_hall_shoes")
				house.deactivate_prop("HallDoor")
		"wall_gap":
			if shaman_talks == 0 and not _spend("shaman"):
				return
			shaman_talks += 1
			shaman.turn_head_to(player.camera.global_position, 0.25)
			if shaman_talks == 1:
				hud.say("d2_shaman_1")
			elif shaman_talks == 2:
				hud.say("d2_shaman_2")
				Notebook.add("heard_shaman_grandson")
		"empty_photo", "empty_talisman", "empty_marks":
			if _spend("empty_house") or visited.has("empty_house"):
				var entry := "seen_" + id
				Notebook.add(entry)
				_toast_entry(entry)
				house.deactivate_prop({"empty_photo": "EmptyPhoto", "empty_talisman": "EmptyTalisman", "empty_marks": "EmptyMarks"}[id])
		"rope":
			if _spend("mountain"):
				Notebook.add("seen_rope_footprints")
				_toast_entry("seen_rope_footprints")
				house.deactivate_prop("MountainRope")
				_show_man(_token)
		"grandpa_jangdok":
			if _spend("jangdok"):
				grandpa.set_interaction("")
				Notebook.add("seen_grandpa_jangdok")
				_toast_entry("seen_grandpa_jangdok")


func on_zone_entered(zone_id: String) -> void:
	match zone_id:
		"empty_house":
			if step == Step.EXPLORE or step == Step.SUNSET:
				in_empty_house = true
				if not GameProgress.get_flag("entered_empty_house", false):
					# 할머니·이장의 규칙을 어겼다. 벌은 없지만 수첩에 남는다.
					GameProgress.set_flag("entered_empty_house", true)
					hud.show_toast(Lines.ui("toast_rule_broken"), 2.5)
		"yard":
			if step == Step.SUNSET:
				_advance(Step.END)


func on_zone_exited(zone_id: String) -> void:
	# 빈집에서 나오는 길목에 이장이 서 있다
	if zone_id == "empty_house" and in_empty_house:
		in_empty_house = false
		if not chief_met:
			_meet_chief(_token)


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
		Step.BREAKFAST:
			_run_breakfast(_token)
		Step.EXPLORE:
			player.sit(false)
			player.place(house.marker("Day2_Start").global_position, house.marker("Day2_Start").global_rotation_degrees.y)
			for person in [mom, dad, grandma]:
				person.visible = false   # 집안일 하러 들어갔다
				person.set_gaze_enabled(false)
			grandpa.seated = false
			_place(grandpa, "Jangdok_Grandpa")
			grandpa.set_gaze_enabled(false)
			grandpa.set_interaction("grandpa_jangdok", Lines.ui("prompt_look"))
			house.open_gate()
			if snowfall:
				snowfall.set_intensity(0.35)   # 🟡 설날 오후, 눈이 조금씩 내린다
			_update_objective()
		Step.SUNSET:
			hud.show_toast(Lines.ui("toast_sunset"), 3.0)
			hud.set_objective(Lines.ui("objective_home"))
			house.apply_preset_blend("day_snow", "dusk", 1.0)
			_home_if_already_there(_token)
		Step.END:
			_end_sequence()


func _run_breakfast(token: int) -> void:
	await hud.fade_to_black(0.0).finished
	hud.show_title(Lines.text("title_day2_village"))
	await _wait(2.5)
	if not _alive(token): return
	hud.hide_title()
	await hud.fade_from_black(1.5).finished
	if not _alive(token): return
	var i := 1
	while Lines.has_line("breakfast_%d" % i):
		hud.say("breakfast_%d" % i)
		if i == 1:
			Notebook.add("heard_mom_seoul")
		i += 1
	await hud.subtitles.finished
	if not _alive(token): return
	# 밥상에 앉은 채 둘러볼 시간 (할아버지의 혼잣말, 친구 자리의 떡국)
	var j := 1
	while Lines.has_line("breakfast_chat_%d" % j):
		await _wait(3.0)
		if not _alive(token): return
		hud.say("breakfast_chat_%d" % j)
		j += 1
	await hud.subtitles.finished
	if not _alive(token): return
	await _wait(6.0)
	if not _alive(token): return
	await hud.fade_to_black(1.0).finished
	if not _alive(token): return
	_advance(Step.EXPLORE)
	hud.fade_from_black(1.0)


func _on_looked_long(speaker_id: String) -> void:
	if step != Step.BREAKFAST or not LOOK_LINES.has(speaker_id):
		return
	hud.say(LOOK_LINES[speaker_id])
	if speaker_id == "grandpa":
		Notebook.add("heard_grandpa_bus")


# ---------- 시간 칸 ----------

func _can_spend(place: String) -> bool:
	return visited.has(place) or slots_left > 0


# 이 장소를 처음 조사하면 시간 한 칸을 쓴다. 시간이 없으면 false.
func _spend(place: String) -> bool:
	if visited.has(place):
		return false
	if slots_left <= 0:
		hud.show_toast(Lines.ui("toast_too_late"), 2.0)
		return false
	visited.append(place)
	slots_left -= 1
	GameProgress.set_flag("day2_visited_" + place, true)
	house.apply_preset_blend("day_snow", "dusk", float(SLOTS - slots_left) / SLOTS * 0.8)
	if snowfall:
		snowfall.set_intensity(0.35 + 0.15 * (SLOTS - slots_left))   # 해가 기울수록 굵어진다
	_update_objective()
	if slots_left == 0 and step == Step.EXPLORE:
		_advance(Step.SUNSET)
	return true


func _update_objective() -> void:
	if step != Step.EXPLORE:
		return
	var bar := "■".repeat(slots_left) + "□".repeat(SLOTS - slots_left)
	hud.set_objective(Lines.ui("objective_find") % bar)


func _note_free(prop_name: String, entry: String) -> void:
	Notebook.add(entry)
	_toast_entry(entry)
	house.deactivate_prop(prop_name)


func _toast_entry(entry: String) -> void:
	var e := Notebook.get_entry(entry)
	if not e.is_empty():
		hud.show_toast(e["text"], 3.0)


# ---------- 사건 ----------

func _meet_chief(token: int) -> void:
	chief_met = true
	chief.visible = true
	chief.turn_head_to(player.camera.global_position, 0.0)
	await _wait(0.6)
	if not _alive(token): return
	hud.say("d2_chief_1")
	hud.say("d2_chief_2")
	Notebook.add("heard_chief_seoul")
	await hud.subtitles.finished
	if not _alive(token): return
	await _wait(2.0)
	if is_inside_tree():
		chief.visible = false


# 금줄 너머 산길 위에 그 남자가 잠깐 서 있다
func _show_man(token: int) -> void:
	man.visible = true
	man.turn_head_to(player.camera.global_position, 0.0)
	await _wait(MAN_SECONDS)
	if is_inside_tree():
		man.visible = false
	if _alive(token):
		GameProgress.set_flag("day2_saw_man", true)


func _end_sequence() -> void:
	player.story_locked = true
	hud.set_objective("")
	mom.visible = true
	hud.say("d2_home_mom")
	await hud.subtitles.finished
	if not is_inside_tree():
		return
	await hud.fade_to_black(2.0).finished
	if not is_inside_tree():
		return
	hud.show_title(Lines.text("title_day2_night"))
	await _wait(2.5)
	if not is_inside_tree():
		return
	hud.hide_title()
	GameProgress.end_day(DAY)
	go_next("end_day2")


# 해가 질 때 이미 마당에 서 있으면 들어오는 신호가 다시 오지 않으니 직접 확인한다
func _home_if_already_there(token: int) -> void:
	await _wait(3.0)
	if _alive(token) and step == Step.SUNSET and house.body_in_zone("yard", player):
		_advance(Step.END)


func _place(person: Person, marker_name: String) -> void:
	var m := house.marker(marker_name)
	person.place(m.global_position, m.global_rotation_degrees.y)


# ---------- 디버그 (테스트 전용) ----------

func debug_skip() -> void:
	if not debug_enabled:
		return
	match step:
		Step.BREAKFAST:
			Notebook.add("heard_mom_seoul")
			hud.subtitles.clear_queue()
			hud.hide_title()
			hud.fade_from_black(0.01)
			_advance(Step.EXPLORE)
		Step.EXPLORE:
			while slots_left > 0:
				for place in PLACES:
					if not visited.has(place):
						_spend(place)
						break
		Step.SUNSET:
			_advance(Step.END)
		Step.END:
			pass
