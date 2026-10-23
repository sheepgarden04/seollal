# 3일차 (설 다음 날): 금줄이 풀려 있다 → 숲길에서 아저씨('없는 사람') → 따라간다 / 할머니에게 알린다
#   → (따라가면) 움막, 아저씨의 진짜 규칙, 가족사진 이야기 → (선택) 당집 확인 → 해 질 녘 장독대의 할아버지
# 기준: 노션 「스토리 원안」(3일차 '없는 사람'과 접촉, 그를 믿을지 결정), 「2·3일차와 마지막 밤 장면 상세」 3-1~3-4 🟡
# 바꾼 점: 당집 마당에서 찾는 것은 친구 신발이 아니라 친구 휴대폰이다 (2일차에 친구 운동화가 사랑채에 그대로 있으므로).
extends SceneDirector

enum Step { MORNING, EXPLORE, MEET, FOLLOW, REPORTED, DUSK, END }

const DAY := 3
const NEXT := {
	Step.MORNING: Step.EXPLORE,
	Step.EXPLORE: Step.MEET,
	Step.MEET: Step.FOLLOW,      # 또는 REPORTED (_choose)
	Step.FOLLOW: Step.DUSK,
	Step.REPORTED: Step.DUSK,
	Step.DUSK: Step.END,
}

@export var house: House
@export var mom: Person
@export var dad: Person
@export var grandma: Person
@export var grandpa: Grandpa
@export var ajussi: Person

var step: Step = Step.MORNING
var hideout_talked := false
var _choice := ""   # "meet" / "photo"


func _init() -> void:
	next_scene = "res://scenes/last_night.tscn"


func _ready() -> void:
	wire(house)
	hud.choice_made.connect(_on_choice)
	house.apply_preset("day_snow")
	house.activate_day("3")
	house.close_gate()
	player.place(house.marker("Seat_Player").global_position, house.marker("Seat_Player").global_rotation_degrees.y)
	player.sit(true)
	for pair in [[mom, "Seat_Mom"], [dad, "Seat_Dad"], [grandma, "Seat_Grandma"], [grandpa, "Seat_Grandpa"]]:
		var person: Person = pair[0]
		person.seated = true
		_place(person, pair[1])
	ajussi.visible = false
	ajussi.set_gaze_enabled(false)
	_enter(step)


func on_interact(id: String) -> void:
	match id:
		"hideout_items":
			Notebook.add("seen_hideout")
			_toast_entry("seen_hideout")
			house.deactivate_prop("HideoutItems")
		"ritual_site":
			# 이장의 규칙을 어기고 당집을 본다
			GameProgress.set_flag("found_ritual_site", true)
			Notebook.add("seen_ritual_site")
			_toast_entry("seen_ritual_site")
			house.deactivate_prop("RitualSite")
		"friend_phone":
			Notebook.add("seen_friend_phone")
			_toast_entry("seen_friend_phone")
			house.deactivate_prop("FriendPhone")
			house.prop("FriendPhone").visible = false
		"mom_d3":
			mom.set_interaction("")
			mom.turn_head_to(player.camera.global_position, 0.3)
			hud.say("d3_mom_tent_1")
			hud.say("d3_mom_tent_2")
		"dad_d3":
			dad.set_interaction("")
			dad.turn_head_to(player.camera.global_position, 0.5)
			hud.say("d3_dad_tent")
			grandma.turn_head_to(player.camera.global_position, 0.0)   # 할머니는 말없이 고개만
		"grandpa_d3":
			if step == Step.DUSK:
				_grandpa_dusk(_token)


func on_zone_entered(zone_id: String) -> void:
	match zone_id:
		"forest_path":
			if step == Step.EXPLORE:
				_advance(Step.MEET)
		"hideout":
			if step == Step.FOLLOW and not hideout_talked:
				_hideout_talk(_token)
		"shrine":
			GameProgress.set_flag("went_to_shrine", true)
		"yard":
			if step == Step.REPORTED and not GameProgress.get_flag("reported_told", false):
				_report_to_grandma(_token)
			elif step == Step.FOLLOW and hideout_talked:
				_advance(Step.DUSK)


func _advance(next_step: Step) -> void:
	var allowed: Variant = NEXT.get(step, -1)
	if allowed != next_step and not (step == Step.MEET and next_step == Step.REPORTED):
		return
	step = next_step
	_token += 1
	step_changed.emit(step)
	_enter(step)


func _enter(s: Step) -> void:
	match s:
		Step.MORNING:
			_run_morning(_token)
		Step.EXPLORE:
			player.sit(false)
			player.place(house.marker("Day2_Start").global_position, house.marker("Day2_Start").global_rotation_degrees.y)
			# 엄마·아빠·할머니는 마을회관 앞에서 잔치 준비를 돕는다
			for pair in [[mom, "Tent_Mom"], [dad, "Tent_Dad"], [grandma, "Tent_Grandma"]]:
				var person: Person = pair[0]
				person.seated = false
				_place(person, pair[1])
			mom.set_interaction("mom_d3", Lines.ui("prompt_talk"))
			dad.set_interaction("dad_d3", Lines.ui("prompt_talk"))
			grandpa.visible = false
			house.open_gate()
			house.set_rope_open(true)
			hud.set_objective(Lines.ui("objective_mountain"))
		Step.MEET:
			_run_meet(_token)
		Step.FOLLOW:
			GameProgress.set_flag("trusted_ajussi", true)
			hud.set_objective(Lines.ui("objective_follow"))
			ajussi.walk_to(house.marker("Hideout_Ajussi").global_position, 6.0)
		Step.REPORTED:
			GameProgress.set_flag("reported_ajussi", true)
			ajussi.visible = false
			hud.set_objective(Lines.ui("objective_home_d3"))
			grandma.visible = true
			grandma.seated = true
			_place(grandma, "Porch_Grandma")
		Step.DUSK:
			house.apply_preset_blend("day_snow", "dusk", 0.75)
			hud.set_objective(Lines.ui("objective_jangdok"))
			grandpa.visible = true
			grandpa.seated = false
			_place(grandpa, "Jangdok_Grandpa")
			grandpa.set_interaction("grandpa_d3", Lines.ui("prompt_talk"))
		Step.END:
			_end_sequence()


func _run_morning(token: int) -> void:
	await hud.fade_to_black(0.0).finished
	hud.show_title(Lines.text("title_day3"))
	await _wait(2.5)
	if not _alive(token): return
	hud.hide_title()
	await hud.fade_from_black(1.5).finished
	if not _alive(token): return
	var i := 1
	while Lines.has_line("d3_morning_%d" % i):
		hud.say("d3_morning_%d" % i)
		i += 1
	await hud.subtitles.finished
	if not _alive(token): return
	await _wait(2.0)
	if not _alive(token): return
	await hud.fade_to_black(1.0).finished
	if not _alive(token): return
	_advance(Step.EXPLORE)
	hud.say("d3_rope_open")
	hud.fade_from_black(1.0)


# 숲길에서 아저씨가 나타난다. 처음엔 거리를 두고 서 있다.
func _run_meet(token: int) -> void:
	hud.set_objective("")
	var m := house.marker("Forest_Ajussi")
	ajussi.place(m.global_position, m.global_rotation_degrees.y)
	ajussi.visible = true
	ajussi.turn_head_to(player.camera.global_position, 0.0)
	await _wait(1.2)
	if not _alive(token): return
	for id in ["d3_ajussi_1", "d3_ajussi_2", "d3_ajussi_3"]:
		hud.say(id)
	await hud.subtitles.finished
	if not _alive(token): return
	Notebook.add("heard_ajussi_alive")
	_choice = "meet"
	hud.show_choices([Lines.ui("choice_follow_ajussi"), Lines.ui("choice_report_ajussi")])


func _on_choice(index: int) -> void:
	match _choice:
		"meet":
			_choice = ""
			if index == 0:
				_advance(Step.FOLLOW)
			else:
				_advance(Step.REPORTED)
		"photo":
			_choice = ""
			if index == 0:
				GameProgress.set_flag("gave_evidence_to_ajussi", true)
				_tell_photo(_token)
			else:
				_hideout_bye(_token)


func _hideout_talk(token: int) -> void:
	hideout_talked = true
	hud.set_objective("")
	var m := house.marker("Hideout_Ajussi")
	ajussi.place(m.global_position, m.global_rotation_degrees.y)
	ajussi.turn_head_to(player.camera.global_position, 0.4)
	for id in ["d3_hideout_1", "d3_hideout_2", "d3_hideout_rule"]:
		hud.say(id)
	await hud.subtitles.finished
	if not _alive(token): return
	Notebook.add("rule_ajussi")
	# 빈집의 가족사진을 봤다면 그 이야기를 꺼낼 수 있다
	if Notebook.has_entry("seen_empty_photo"):
		_choice = "photo"
		hud.show_choices([Lines.ui("choice_tell_photo"), Lines.ui("choice_keep_photo")])
	else:
		_hideout_bye(token)


func _tell_photo(token: int) -> void:
	hud.say("d3_tell_photo")
	await hud.subtitles.finished
	if not _alive(token): return
	await _wait(2.0)   # 한참 말이 없다
	if not _alive(token): return
	hud.say("d3_ajussi_photo")
	Notebook.add("heard_ajussi_photo")
	await hud.subtitles.finished
	if not _alive(token): return
	_hideout_bye(token)


func _hideout_bye(token: int) -> void:
	hud.say("d3_ajussi_bye")
	Notebook.add("heard_ajussi_bye")
	await hud.subtitles.finished
	if not _alive(token): return
	hud.set_objective(Lines.ui("objective_home_d3"))


func _report_to_grandma(token: int) -> void:
	GameProgress.set_flag("reported_told", true)
	grandma.turn_head_to(player.camera.global_position, 0.3)
	hud.say("d3_report_grandma")
	hud.say("d3_report_grandma_2")
	await hud.subtitles.finished
	if not _alive(token): return
	grandma.visible = false
	_advance(Step.DUSK)


# 해 질 녘 장독대. 할아버지는 뒷산을 보며 말한다. 쓰다듬으려다 손을 거둔다 (닿지 않음).
func _grandpa_dusk(token: int) -> void:
	grandpa.set_interaction("")
	hud.set_objective("")
	hud.say("d3_grandpa_1")
	Notebook.add("heard_grandpa_twice")
	await hud.subtitles.finished
	if not _alive(token): return
	hud.say("d3_ask_grandpa")
	await hud.subtitles.finished
	if not _alive(token): return
	grandpa.turn_head_to(player.camera.global_position, 0.6)
	grandpa.point_at(player.camera.global_position + Vector3(0, 0.15, 0))
	await _wait(1.2)
	if not _alive(token): return
	grandpa.stop_pointing()
	await _wait(1.0)
	if not _alive(token): return
	_advance(Step.END)


func _end_sequence() -> void:
	player.story_locked = true
	await hud.fade_to_black(2.0).finished
	if not is_inside_tree():
		return
	hud.show_title(Lines.text("title_day3_night"))
	await _wait(2.5)
	if not is_inside_tree():
		return
	hud.hide_title()
	GameProgress.end_day(DAY)
	go_next("end_prototype")


func _toast_entry(entry: String) -> void:
	var e := Notebook.get_entry(entry)
	if not e.is_empty():
		hud.show_toast(e["text"], 3.0)


func _place(person: Person, marker_name: String) -> void:
	var m := house.marker(marker_name)
	person.place(m.global_position, m.global_rotation_degrees.y)


func debug_skip() -> void:
	if not debug_enabled:
		return
	match step:
		Step.MORNING:
			hud.subtitles.clear_queue()
			hud.hide_title()
			hud.fade_from_black(0.01)
			_advance(Step.EXPLORE)
		Step.EXPLORE:
			_advance(Step.MEET)
		Step.MEET:
			hud.subtitles.clear_queue()
			if hud.is_choosing():
				hud._on_choice(0)
		Step.FOLLOW:
			if not hideout_talked:
				_hideout_talk(_token)
			else:
				_advance(Step.DUSK)
		Step.REPORTED:
			_advance(Step.DUSK)
		Step.DUSK:
			_advance(Step.END)
		Step.END:
			pass
