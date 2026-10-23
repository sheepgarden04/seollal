# 에필로그: 결말 뒤를 짧은 영상처럼 보여 주고 '내'가 해설한다 (원안 「마무리 방식」).
# 기준: 노션 「에필로그 영상과 해설 구성 (제안)」 🟡. 해설 문장(epi_*)은 사용자가 직접 쓸 부분이라 지금은 임시.
# 컷마다: 조명 프리셋, 카메라 위치·시선, 보일 사람, 해설 한 줄. 카메라만 움직이고 새 모델은 쓰지 않는다.
extends SceneDirector

const CUT_SECONDS := 6.5

@export var house: House
@export var camera: Camera3D
@export var mom: Person
@export var dad: Person
@export var grandma: Person
@export var grandpa: Grandpa
@export var friend: Person
@export var ajussi: Person
@export var new_friend: Person

var ending := ""
var cut_index := 0
var cuts: Array = []


func _ready() -> void:
	wire(house)
	ending = str(GameProgress.get_flag("ending", "madness"))
	if not ending in ["rescue", "madness", "revenge"]:
		ending = "madness"
	player.visible = false
	player.story_locked = true
	camera.make_current()
	cuts = _cuts_for(ending)
	_run(_token)


# [프리셋, 카메라 위치, 바라볼 곳, 보일 사람 목록, 해설 id, 준비 함수 이름]
func _cuts_for(e: String) -> Array:
	match e:
		"rescue":
			return [
				["night", Vector3(21.5, 1.5, 87), Vector3(19, 0.9, 99), [], "epi_rescue_1", "_cut_car_leaving"],
				["dusk", Vector3(-38.5, 1.6, 4), Vector3(-38.5, 1.4, -12), [ajussi], "epi_rescue_2", "_cut_ajussi_away"],
				["day_snow", Vector3(9, 1.6, 6), Vector3(7, 1.0, -2), [], "epi_rescue_3", ""],
				["dusk", Vector3(7.0, 1.35, -0.2), Vector3(7.0, 0.75, -3.0), [mom, dad, grandma, friend], "epi_rescue_4", "_cut_dinner_without_grandpa"],
				["dusk", Vector3(5.6, 1.7, -2.6), Vector3(5.6, 1.7, -3.9), [], "epi_rescue_5", "_cut_portrait"],
			]
		"revenge":
			return [
				["dusk", Vector3(9, 1.6, 10), Vector3(6, 1.2, 3), [ajussi], "epi_revenge_1", "_cut_ajussi_yard"],
				["dusk", Vector3(20, 1.6, 80), Vector3(20, 1.0, 100), [], "epi_revenge_2", "_cut_police"],
				["night", Vector3(2.0, 1.4, -0.5), Vector3(2.0, 0.6, -3.5), [], "epi_revenge_3", ""],
			]
		_:
			return [
				["day_snow", Vector3(9, 1.6, 10), Vector3(7, 1.0, 1), [mom, dad, grandma, new_friend], "epi_madness_1", "_cut_next_year"],
				["day_snow", Vector3(8.2, 1.6, 4.2), Vector3(7.6, 1.5, 2.2), [new_friend], "epi_madness_2", "_cut_new_friend"],
				["day_snow", Vector3(9, 1.6, 9), Vector3(-1.9, 1.5, 6.6), [grandpa], "epi_madness_3", "_cut_grandpa_corner"],
			]


func _run(token: int) -> void:
	await hud.fade_to_black(0.0).finished
	for i in cuts.size():
		if not _alive(token): return
		cut_index = i
		_show_cut(cuts[i])
		await hud.fade_from_black(1.0).finished
		if not _alive(token): return
		await _wait(CUT_SECONDS)
		if not _alive(token): return
		await hud.fade_to_black(1.0).finished
	if not _alive(token): return
	hud.subtitles.clear_queue()
	GameProgress.set_flag("saw_epilogue_" + ending, true)
	GameProgress.save_game()
	finished.emit()
	var end_id := "end_" + ending   # end_rescue / end_madness / end_revenge
	hud.show_end_panel(Lines.ui(end_id) + "\n" + Lines.ui("end_game"), Lines.ui("button_restart"))


func _show_cut(cut: Array) -> void:
	house.apply_preset(cut[0])
	house.set_tv(false)
	for p in [mom, dad, grandma, grandpa, friend, ajussi, new_friend]:
		p.visible = (cut[3] as Array).has(p)
	camera.global_position = cut[1]
	camera.look_at(cut[2], Vector3.UP)
	if cut[5] != "":
		call(cut[5])
	var line_id: String = cut[4]
	if Lines.text(line_id) != "…":
		hud.say(line_id)


# ---------- 컷 준비 ----------

func _cut_car_leaving() -> void:
	house.activate_day("4")
	var car := house.prop("DadCar")
	car.visible = true
	var t := create_tween()
	t.tween_property(car, "position:z", car.position.z + 14.0, CUT_SECONDS)


func _cut_ajussi_away() -> void:
	_place(ajussi, "Forest_Ajussi")
	ajussi.rotation_degrees.y = 0.0
	ajussi.walk_to(house.marker("Forest_Ajussi").global_position + Vector3(0, 0, -10), CUT_SECONDS)


# 할아버지를 뺀 다시보기: 1일차 저녁 밥상. 상석이 비어 있다. 해설 없음.
func _cut_dinner_without_grandpa() -> void:
	for pair in [[mom, "Seat_Mom"], [dad, "Seat_Dad"], [grandma, "Seat_Grandma"], [friend, "Seat_Friend"]]:
		var person: Person = pair[0]
		person.seated = true
		_place(person, pair[1])


func _cut_portrait() -> void:
	house.prop("FuneralPortrait").visible = true


func _cut_ajussi_yard() -> void:
	_place(ajussi, "Yard_Ajussi")


func _cut_police() -> void:
	# 마을 입구의 경찰차 불빛 (빨강·파랑이 번갈아)
	var red := OmniLight3D.new()
	red.light_color = Color(1, 0.1, 0.1)
	red.omni_range = 14.0
	var blue := OmniLight3D.new()
	blue.light_color = Color(0.2, 0.3, 1)
	blue.omni_range = 14.0
	for l in [red, blue]:
		add_child(l)
		l.global_position = Vector3(20, 1.6, 100)
	var t := create_tween().set_loops(8)
	t.tween_property(red, "light_energy", 3.0, 0.2)
	t.parallel().tween_property(blue, "light_energy", 0.0, 0.2)
	t.tween_property(red, "light_energy", 0.0, 0.2)
	t.parallel().tween_property(blue, "light_energy", 3.0, 0.2)


func _cut_next_year() -> void:
	for pair in [[mom, "Arrive_Mom"], [dad, "Arrive_Dad"], [grandma, "Yard_Walk_A"], [new_friend, "Yard_Walk_B"]]:
		var person: Person = pair[0]
		person.seated = false
		_place(person, pair[1])
		person.turn_head_to(camera.global_position, 0.0)


func _cut_new_friend() -> void:
	_place(new_friend, "Yard_Walk_B")
	new_friend.turn_head_to(camera.global_position, 0.0)


func _cut_grandpa_corner() -> void:
	_place(grandpa, "Jangdok_Grandpa")
	grandpa.turn_head_to(camera.global_position, 0.0)


func _place(person: Person, marker_name: String) -> void:
	var m := house.marker(marker_name)
	person.place(m.global_position, m.global_rotation_degrees.y)


func debug_skip() -> void:
	if not debug_enabled:
		return
	_token += 1
	hud.subtitles.clear_queue()
	finished.emit()
	var end_id := "end_" + ending
	hud.show_end_panel(Lines.ui(end_id), Lines.ui("button_restart"))
