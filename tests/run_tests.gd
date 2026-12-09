# 헤드리스 자동 테스트. 실행: godot --headless -s tests/run_tests.gd
# 실패가 하나라도 있으면 종료 코드 1. (GitHub Actions에서 같은 명령을 쓴다)
# 화면·소리·분위기는 사람이 직접 확인해야 한다 — 여기서는 진행 흐름과 데이터, 저장 안전만 본다.
extends SceneTree

const TEST_SAVE := "user://test_save.json"
const TEST_SETTINGS := "user://test_settings.cfg"
const MIN_CHECKS := 1000   # 검사를 늘리면 같이 올린다

var _failures: Array[String] = []
var _script_errors: Array[String] = []


# 스크립트 실행 오류(SCRIPT ERROR)를 모은다. 검사는 통과해도 중간에 오류가 났으면 실패로 본다.
class ErrorCatcher extends Logger:
	var sink: Array[String]

	func _log_error(_function: String, file: String, line: int, code: String, rationale: String, _editor_notify: bool, error_type: int, _script_backtraces: Array[ScriptBacktrace]) -> void:
		if error_type == ERROR_TYPE_SCRIPT:
			sink.append("%s:%d %s" % [file, line, rationale if rationale != "" else code])

	func _log_message(_message: String, _error: bool) -> void:
		pass
var _checks := 0
var _current := ""


func _initialize() -> void:
	var catcher := ErrorCatcher.new()
	catcher.sink = _script_errors
	OS.add_logger(catcher)
	await process_frame
	var tests := [
		"test_lines_and_catalog",
		"test_ids_used_in_code_exist",
		"test_notebook",
		"test_game_progress_roundtrip",
		"test_game_progress_rejects_bad_saves",
		"test_game_progress_blocked_and_new_run",
		"test_scenes_load",
		"test_house_presets",
		"test_grandpa",
		"test_day1_car_flow",
		"test_day1_arrival_flow",
		"test_day1_flow_follow_bell",
		"test_day1_flow_ignore_bell",
		"test_photo_degrade",
		"test_day1_night_flow",
		"test_graphics_styles",
		"test_player_controls",
		"test_village",
		"test_day2_flow",
		"test_day_props_hidden_on_day1",
		"test_title_continue",
		"test_settings_and_pause",
		"test_font_covers_text",
		"test_ending_logic",
		"test_day2_night_flow",
		"test_day3_follow_flow",
		"test_day3_report_flow",
		"test_last_night_rescue",
		"test_last_night_madness",
		"test_last_night_revenge",
		"test_epilogues",
		"test_place_interrupts_walk",
		"test_story_chain",
		"test_terrain",
		"test_grandpa_uncanny",
		"test_anomaly_manager",
	]
	for t in tests:
		_current = t
		_reset_state()
		await call(t)
	Engine.time_scale = 1.0
	_cleanup_files()
	# 스크립트 오류로 테스트 함수가 중간에 멈추면 검사 수가 줄어든다 — 그것도 실패로 본다
	for e in _script_errors:
		_failures.append("스크립트 오류: " + e)
	if _checks < MIN_CHECKS:
		_failures.append("검사가 %d개뿐이다 (최소 %d). 스크립트 오류로 테스트가 중간에 멈췄을 수 있다." % [_checks, MIN_CHECKS])
	print("\n%d checks, %d failures" % [_checks, _failures.size()])
	for f in _failures:
		print("  FAIL ", f)
	quit(1 if not _failures.is_empty() else 0)


func check(cond: bool, message: String) -> void:
	_checks += 1
	if not cond:
		_failures.append("%s: %s" % [_current, message])


func _reset_state() -> void:
	Engine.time_scale = 1.0
	_cleanup_files()
	var gp := root.get_node("GameProgress")
	gp.save_path = TEST_SAVE
	gp.reload()
	root.get_node("Notebook").clear()
	var gs := root.get_node("GraphicsStyle")
	gs.settings_path = TEST_SETTINGS
	gs.set_style("basic", false)
	gs.set_quality("high", false)
	var st := root.get_node("Settings")
	st.settings_path = TEST_SETTINGS
	if FileAccess.file_exists(TEST_SETTINGS):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SETTINGS))
	st.load_settings()


func _cleanup_files() -> void:
	for path in [TEST_SAVE, TEST_SAVE + ".tmp", TEST_SAVE + ".bak", TEST_SETTINGS]:
		var p := ProjectSettings.globalize_path(path)
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(p)


func _write(path: String, text: String) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(text)
	f.close()


func _wait(seconds: float) -> void:
	await create_timer(seconds).timeout


# 조건이 참이 될 때까지 기다린다 (게임 시간 기준 timeout초)
func _wait_until(cond: Callable, timeout: float) -> bool:
	var waited := 0.0
	while not cond.call():
		await process_frame
		waited += root.get_process_delta_time()
		if waited > timeout:
			return false
	return true


# ---------- 데이터 ----------

func test_lines_and_catalog() -> void:
	var lines: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/lines_ko.json"))
	check(typeof(lines) == TYPE_DICTIONARY, "lines_ko.json은 JSON 객체여야 한다")
	for id in lines["lines"]:
		var line: Dictionary = lines["lines"][id]
		check(typeof(line.get("speaker")) == TYPE_STRING and typeof(line.get("text")) == TYPE_STRING and line["text"] != "", "대사 '%s'에 speaker/text가 있어야 한다" % id)
	var catalog: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/notebook_entries.json"))
	check(typeof(catalog) == TYPE_DICTIONARY, "notebook_entries.json은 JSON 객체여야 한다")
	var ids := {}
	for e in catalog["entries"]:
		check(not ids.has(e["id"]), "수첩 항목 id 중복: %s" % e["id"])
		ids[e["id"]] = e
		check(e["kind"] in ["규칙", "들은 말", "본 것"], "%s의 kind가 규칙/들은 말/본 것이 아니다" % e["id"])
		for key in ["text", "source", "when"]:
			check(typeof(e.get(key)) == TYPE_STRING and e[key] != "", "%s에 %s가 없다" % [e["id"], key])
	for id in ids:
		for other in ids[id]["conflicts_with"]:
			check(ids.has(other), "%s가 없는 항목 %s와 부딪힌다고 적혀 있다" % [id, other])
			if ids.has(other):
				check(id in ids[other]["conflicts_with"], "%s ↔ %s 부딪힘이 한쪽에만 적혀 있다" % [id, other])


# 코드와 씬에서 쓰는 대사·문구·수첩 id가 데이터 파일에 모두 있어야 한다
func test_ids_used_in_code_exist() -> void:
	var lines := root.get_node("Lines")
	var notebook := root.get_node("Notebook")
	var sources := _read_all(["res://scenes", "res://ui", "res://systems", "res://characters", "res://spaces"])
	var patterns := {
		"line": [RegEx.create_from_string("hud\\.say\\(\"([a-z0-9_]+)\""), RegEx.create_from_string("Lines\\.(?:text|speaker)\\(\"([a-z0-9_]+)\""), RegEx.create_from_string("\"(look_[a-z]+)\"")],
		"ui": [RegEx.create_from_string("Lines\\.ui\\(\"([a-z0-9_]+)\""), RegEx.create_from_string("interact_label_id\"?\\s*[,=]\\s*\"([a-z0-9_]+)\"")],
		"notebook": [RegEx.create_from_string("Notebook\\.add\\(\"([a-z0-9_]+)\""), RegEx.create_from_string("\"(rule_[a-z0-9_]+|heard_[a-z0-9_]+)\"")],
	}
	var found := 0
	for kind in patterns:
		for re in patterns[kind]:
			for m in re.search_all(sources):
				var id: String = m.get_string(1)
				found += 1
				match kind:
					"line":
						check(lines.has_line(id), "대사 id '%s'가 lines_ko.json에 없다" % id)
					"ui":
						check(id in lines.ui_ids(), "화면 문구 id '%s'가 lines_ko.json에 없다" % id)
					"notebook":
						check(id in notebook.catalog_ids(), "수첩 항목 id '%s'가 notebook_entries.json에 없다" % id)
	check(found > 20, "id 검사가 너무 적게 잡혔다 (%d) — 정규식 확인 필요" % found)


func _read_all(dirs: Array) -> String:
	var text := ""
	for dir_path in dirs:
		var dir := DirAccess.open(dir_path)
		if dir == null:
			continue
		for f in dir.get_files():
			if f.ends_with(".gd") or f.ends_with(".tscn"):
				text += FileAccess.get_file_as_string(dir_path + "/" + f) + "\n"
	return text


# ---------- 수첩 ----------

func test_notebook() -> void:
	var nb := root.get_node("Notebook")
	var conflicts: Array = []
	var on_conflict := func(a: String, b: String) -> void: conflicts.append([a, b])
	nb.conflict_found.connect(on_conflict)
	check(nb.add("rule_bell_dont_look"), "카탈로그 항목을 적을 수 있다")
	check(not nb.add("rule_bell_dont_look"), "같은 항목은 두 번 적히지 않는다")
	check(not nb.add("no_such_entry"), "없는 항목은 적히지 않는다")
	check(conflicts.is_empty(), "한쪽만 적혔을 때는 부딪힘이 없다")
	nb.add("heard_grandpa_follow_bell")
	check(conflicts.size() == 1, "두 번째 항목이 적히는 순간 부딪힘이 한 번 알려진다")
	check(nb.conflicts_of("rule_bell_dont_look") == ["heard_grandpa_follow_bell"], "conflicts_of가 상대 항목을 돌려준다")
	nb.set_doubted("rule_bell_dont_look", true)
	check(nb.get_entry("rule_bell_dont_look")["doubted"] == true, "의심 표시를 붙일 수 있다")
	nb.reveal_grandpa()
	check(nb.get_entry("heard_grandpa_follow_bell")["source"] == "(아무도 없음)", "에필로그 반전: 할아버지 출처가 바뀐다")
	check(nb.get_entry("rule_bell_dont_look")["source"] == "할머니", "할머니 출처는 그대로다")
	nb.conflict_found.disconnect(on_conflict)


# ---------- 저장 ----------

func test_game_progress_roundtrip() -> void:
	var gp := root.get_node("GameProgress")
	var nb := root.get_node("Notebook")
	check(gp.last_load_result == gp.LoadResult.NO_FILE, "파일이 없으면 NO_FILE")
	check(not FileAccess.file_exists(TEST_SAVE), "파일이 없을 때 자동으로 만들지 않는다")
	gp.set_flag("followed_bell", true)
	gp.set_flag("asked_tell_friend", false)
	gp.add_count("bell_heard_count")
	nb.add("rule_empty_house")
	nb.set_doubted("rule_empty_house", true)
	check(gp.end_day(1), "하루 끝 저장 성공")
	check(not FileAccess.file_exists(TEST_SAVE + ".tmp"), "임시 파일이 남지 않는다")
	gp.flags = {}
	nb.clear()
	check(gp.reload() == gp.LoadResult.LOADED, "다시 읽기 성공")
	check(gp.day == 2, "1일차가 끝나면 2일차")
	check(gp.get_flag("followed_bell") == true and gp.get_flag("asked_tell_friend") == false, "플래그 보존")
	check(typeof(gp.get_flag("bell_heard_count")) == TYPE_INT and gp.get_flag("bell_heard_count") == 1, "숫자 플래그는 정수로 돌아온다")
	check(nb.has_entry("rule_empty_house") and nb.get_entry("rule_empty_house")["doubted"] == true, "수첩과 의심 표시 보존")
	# 두 번째 저장은 기존 파일을 교체한다
	gp.set_flag("followed_bell", false)
	check(gp.save_game(), "기존 파일이 있어도 저장된다")
	gp.reload()
	check(gp.get_flag("followed_bell") == false, "교체된 값이 읽힌다")


func test_game_progress_rejects_bad_saves() -> void:
	var gp := root.get_node("GameProgress")
	var good: Dictionary = gp.to_dict()
	check(gp.normalize_save(good) != null, "정상 데이터는 통과")
	var cases := {
		"최상위가 배열": [],
		"버전 다름": _with(good, "version", 99),
		"일차 소수": _with(good, "day", 1.5),
		"일차 범위 밖": _with(good, "day", 9),
		"flags 없음": _without(good, "flags"),
		"flags 값이 객체": _with(good, "flags", {"a": {"b": 1}}),
		"notebook 없음": _without(good, "notebook"),
		"notebook 종류 잘못": _with(good, "notebook", [{"id": "x", "kind": "메모", "text": "", "source": "", "when": ""}]),
		"notebook id 중복": _with(good, "notebook", [_entry("x"), _entry("x")]),
		"conflicts_with 숫자": _with(good, "notebook", [_entry("x", [1])]),
		"doubted 문자열": _with(good, "notebook", [_entry("x", [], "yes")]),
	}
	for name in cases:
		check(gp.normalize_save(cases[name]) == null, "거부해야 한다: " + name)
	check(gp.normalize_save(_with(good, "day", 2.0)) != null, "2.0은 정수 2로 받아들인다")


func test_game_progress_blocked_and_new_run() -> void:
	var gp := root.get_node("GameProgress")
	for broken in ["{ 깨진 json", JSON.stringify({"version": 99, "day": 1, "flags": {}, "notebook": []})]:
		_reset_state()
		_write(TEST_SAVE, broken)
		check(gp.reload() == gp.LoadResult.BLOCKED, "손상/버전 불일치는 BLOCKED")
		gp.set_flag("x", true)
		check(not gp.end_day(1), "BLOCKED 상태에서는 저장하지 않는다")
		check(FileAccess.get_file_as_string(TEST_SAVE) == broken, "원본 파일이 그대로다")
		check(gp.start_new_run(), "새로 시작을 고르면 진행된다")
		check(not FileAccess.file_exists(TEST_SAVE), "손상 파일은 옮겨졌다")
		check(FileAccess.get_file_as_string(TEST_SAVE + ".bak") == broken, "손상 파일은 .bak으로 보존된다")
		check(gp.end_day(1), "새로 시작한 뒤에는 저장된다")


func _with(d: Dictionary, key: String, value: Variant) -> Dictionary:
	var c := d.duplicate(true)
	c[key] = value
	return c


func _without(d: Dictionary, key: String) -> Dictionary:
	var c := d.duplicate(true)
	c.erase(key)
	return c


func _entry(id: String, conflicts: Array = [], doubted: Variant = false) -> Dictionary:
	return {"id": id, "kind": "규칙", "text": "t", "source": "s", "when": "w", "conflicts_with": conflicts, "doubted": doubted}


# ---------- 씬 ----------

func test_scenes_load() -> void:
	for path in ["res://characters/person.tscn", "res://characters/grandpa.tscn", "res://systems/player.tscn", "res://spaces/house.tscn", "res://ui/title_menu.tscn", "res://scenes/day1_evening.tscn", "res://scenes/day1_night.tscn", "res://spaces/car.tscn", "res://scenes/day1_car.tscn", "res://scenes/day1_arrival.tscn"]:
		var packed: PackedScene = load(path)
		check(packed != null, "%s 를 읽을 수 있다" % path)
		if packed:
			var inst := packed.instantiate()
			check(inst != null, "%s 를 만들 수 있다" % path)
			if inst:
				inst.free()
	var house: Node3D = load("res://spaces/house.tscn").instantiate()
	for m in ["Seat_Player", "Seat_Grandpa", "Kitchen_Grandpa", "Kitchen_BackDoor_Out", "Porch_Grandma", "Gate_Friend", "Yard_Chief", "Yard_Shaman", "Store_Owner", "Mountain_Figure", "Sarang_PlayerBed", "Sarang_FriendBed", "Sarang_Door_Out", "Bathroom_Front", "Flashlight_From", "Flashlight_To", "Photo_Camera", "Photo_Man", "Arrive_Player", "Arrive_Grandma", "Arrive_Grandpa", "Yard_Walk_A", "Yard_Walk_E"]:
		check(house.get_node_or_null("Markers/" + m) != null, "표식 %s 가 있다" % m)
	var zone_ids: Array = []
	for z in house.get_node("Zones").get_children():
		zone_ids.append(z.zone_id)
	for z in ["daecheong", "gate", "alley_enter", "alley_mid", "store", "return", "yard"]:
		check(z in zone_ids, "구역 %s 가 있다" % z)
	for p in ["WaterJar", "WallGap", "Gate", "StoreCurtain", "GrandpaEmptyCup"]:
		check(house.get_node_or_null("Props/" + p) != null, "소품 %s 가 있다" % p)
	check(house.get_node("Props/WaterJar").get_meta("interact_id") == "water_jar", "물동이 상호작용 id")
	house.free()


func test_house_presets() -> void:
	var house: Node3D = load("res://spaces/house.tscn").instantiate()
	root.add_child(house)
	for p in ["day_snow", "dusk", "night", "ritual"]:
		check(house.apply_preset(p), "조명 프리셋 %s" % p)
	check(not house.apply_preset("없는 프리셋"), "없는 프리셋은 거부")
	house.apply_preset("day_snow")
	check(not house.get_node("Lights/DaecheongLamp").visible, "낮에는 집 안 불을 끈다")
	house.apply_preset("dusk")
	check(house.get_node("Lights/DaecheongLamp").visible, "저녁에는 집 안 불을 켠다")
	house.set_ambience_muted(true)
	check(house.ambience_muted(), "배경음 끊기")
	house.set_ambience_muted(false)
	house.open_gate()
	check(house.gate_is_open(), "대문 열기")
	house.queue_free()
	await process_frame


func test_grandpa() -> void:
	var g: Node3D = load("res://characters/grandpa.tscn").instantiate()
	root.add_child(g)
	g.set("speaker_id", "grandpa")
	g.place(Vector3.ZERO, 0.0)
	Engine.time_scale = 4.0
	await g.snap_look_at(Vector3(5, 1.6, 0)).finished
	check(absf(g.head.rotation_degrees.y + 90.0) < 1.0, "고개만 오른쪽(+X)을 본다 (%.1f°)" % g.head.rotation_degrees.y)
	check(absf(g.rotation_degrees.y) < 0.01, "몸은 그대로다")
	check(g.get_node_or_null("Footsteps") == null, "할아버지에게는 발소리 플레이어가 없다")
	g.set_hidden_for_replay(true)
	check(not g.visible and g.get_node("Hitbox/Shape").disabled, "다시보기용으로 숨기면 충돌도 꺼진다")
	g.set_hidden_for_replay(false)
	check(g.visible and not g.get_node("Hitbox/Shape").disabled, "다시 보이게 할 수 있다")
	g.queue_free()
	await process_frame


# ---------- 1일차 저녁 전체 흐름 ----------

func _start_day1() -> Node:
	var scene: Node = load("res://scenes/day1_evening.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	return scene


func _finish_scene(scene: Node) -> void:
	scene.queue_free()
	await process_frame
	await process_frame


func _face(player: Node3D, target: Vector3, pitch := false) -> void:
	var d := target - player.global_position
	player.rotation = Vector3(0, atan2(-d.x, -d.z), 0)
	player.camera.rotation.x = 0.0
	if pitch:
		var e: Vector3 = target - player.camera.global_position
		player.camera.rotation.x = atan2(e.y, Vector2(e.x, e.z).length())


func _ui(id: String) -> String:
	return root.get_node("Lines").ui(id)


func test_day1_flow_follow_bell() -> void:
	var gp := root.get_node("GameProgress")
	var nb := root.get_node("Notebook")
	var scene: Node = await _start_day1()
	var d: Node = scene.get_node("Director")
	var hud: Node = scene.get_node("HUD")
	var player: Node3D = scene.get_node("Player")
	var grandpa: Node3D = scene.get_node("Characters/Grandpa")
	d.next_scene = ""   # 이 테스트는 저녁 장면만 본다 (밤으로 넘어가지 않음)
	Engine.time_scale = 12.0

	# 장면 1: 저녁 식사
	check(d.step == d.Step.DINNER, "식사로 시작")
	check(player.move_locked, "식사 중에는 앉아 있다 (이동 불가)")
	scene.get_node("Player/Camera3D/GazeTalk").looked_long.emit("grandpa")
	check(nb.has_entry("heard_grandpa_alone"), "할아버지 혼잣말이 「들은 말」로 적힌다")
	check(nb.get_entry("heard_grandpa_alone")["kind"] == "들은 말", "규칙이 아니라 들은 말")
	check(gp.get_flag("looked_at_grandpa_dinner") == true, "looked_at_grandpa_dinner")
	check(await _wait_until(func() -> bool: return d.step == d.Step.KITCHEN, 100.0), "식사가 끝나면 부엌 단계")
	check(not player.move_locked, "일어설 수 있다")

	# 장면 2: 부엌
	check(grandpa.global_position.distance_to(scene.get_node("House/Markers/Kitchen_Grandpa").global_position) < 0.05, "할아버지가 이미 부엌에 있다")
	check(hud.objective_text().contains(_ui("objective_water")), "할 일 안내: 물 떠 오기")
	d.on_interact("grandpa")
	check(not d.kitchen_done, "물을 뜨기 전에는 말을 걸 수 없다")
	# 부엌 문 안쪽에서 물동이를 보면 「물 뜨기」가 뜨고, 조사 버튼으로 뜰 수 있다
	var jar: Node3D = scene.get_node("House/Props/WaterJar")
	player.place(Vector3(3.2, 0, 2.6), 180.0)
	_face(player, jar.global_position, true)
	check(await _wait_until(func() -> bool: return hud.prompt_text() == _ui("prompt_water"), 3.0), "물동이를 보면 「물 뜨기」 안내")
	hud.interact_pressed.emit()
	check(d.water_done, "조사 버튼으로 물을 뜬다")
	check(hud.objective_text() == "", "물을 뜨면 할 일 안내가 사라진다")
	check(grandpa.get_node("Hitbox").get_meta("interact_id", "") == "grandpa", "물을 뜨면 「말 걸기」가 뜬다")
	_face(player, grandpa.global_position + Vector3(0, 1.6, 0))
	d.on_interact("grandpa")
	await _wait(0.4)
	check(scene.get_node("House").ambience_muted(), "부르는 순간 배경음이 끊긴다")
	check(await _wait_until(func() -> bool: return d.step == d.Step.GRANDMA_RULES, 30.0), "할아버지가 나가면 할머니 규칙 단계")
	check(not grandpa.visible, "할아버지는 뒷문으로 나가 사라진다")
	check(not scene.get_node("House").ambience_muted(), "배경음이 돌아온다")

	# 장면 3: 할머니의 규칙
	check(not scene.get_node("House").gate_is_open(), "규칙을 듣기 전에는 대문이 닫혀 있다")
	d.on_zone_entered("alley_enter")
	check(d.step == d.Step.GRANDMA_RULES, "규칙 전에는 골목으로 갈 수 없다")
	d.on_zone_entered("gate")
	check(d.grandma_called, "대문 쪽으로 가면 할머니가 부른다")
	check(hud.objective_text().contains(_ui("objective_grandma")), "할 일 안내: 할머니에게 가기")
	# 대문 앞에서 할머니가 보여야 한다 (부엌 벽에 가리지 않게)
	var grandma: Node3D = scene.get_node("Characters/Grandma")
	var space := player.get_world_3d().direct_space_state
	var ray := PhysicsRayQueryParameters3D.create(Vector3(9.0, 1.5, 10.0), grandma.global_position + Vector3(0, 0.9, 0))
	ray.exclude = [grandma.get_node("Hitbox").get_rid()] if grandma.has_node("Hitbox") else []
	check(space.intersect_ray(ray).is_empty(), "대문 앞에서 할머니가 가리지 않고 보인다")
	d.on_zone_entered("porch")
	check(d.rules_started, "할머니 앞까지 가면 이야기가 시작된다")
	check(hud.objective_text() == "", "할머니 이야기가 시작되면 안내가 사라진다")
	check(await _wait_until(func() -> bool: return hud.is_choosing(), 60.0), "규칙 세 개 뒤 선택지가 뜬다")
	for id in ["rule_empty_house", "rule_bell_dont_look", "rule_no_such_person"]:
		check(nb.has_entry(id) and nb.get_entry(id)["source"] == "할머니", "규칙 %s (할머니)" % id)
	check(hud.is_ui_locked() and player.input_locked, "선택지가 떠 있는 동안 조작을 막는다")
	hud._on_choice(0)
	check(gp.get_flag("asked_tell_friend") == true, "asked_tell_friend")
	check(nb.has_entry("heard_grandma_guest"), "「손님이잖니」를 들었다")
	check(not player.input_locked, "선택 뒤 조작이 돌아온다")
	check(scene.get_node("House").gate_is_open(), "대문이 열린다")
	d.on_zone_entered("alley_enter")
	check(d.step == d.Step.ALLEY, "골목 단계")
	check(await _wait_until(func() -> bool: return d.broadcast_heard, 15.0), "해 질 녘 마을 방송")

	# 장면 4: 골목
	var conflicts: Array = []
	var on_conflict := func(a: String, b: String) -> void: conflicts.append(a)
	nb.conflict_found.connect(on_conflict)
	d.on_interact("wall_gap")
	check(not d.alley_choice_made, "방울 소리 전에는 담장 틈을 볼 이유가 없다")
	d.on_zone_entered("alley_mid")
	check(d.bell_heard and nb.has_entry("heard_grandpa_follow_bell"), "방울 소리와 할아버지 목소리")
	check(conflicts.size() == 1, "할머니 규칙과 할아버지 말이 부딪힌다")
	nb.conflict_found.disconnect(on_conflict)
	d.on_interact("wall_gap")
	check(gp.get_flag("followed_bell") == true, "followed_bell")
	d.on_zone_entered("store")
	check(not scene.get_node("House/Props/StoreCurtain").visible, "이미 고른 뒤에는 가게 쪽 결과가 나오지 않는다")
	check(await _wait_until(func() -> bool: return d.returning, 30.0), "돌아오는 길이 열린다")
	_face(player, scene.get_node("Characters/Figure").global_position + Vector3(0, 1.0, 0))
	d.on_zone_entered("return")
	check(scene.get_node("Characters/Figure").visible, "산 아래 누군가 서 있다")
	check(await _wait_until(func() -> bool: return d.step == d.Step.END, 30.0), "1초 뒤 사라지고 끝으로")
	check(not scene.get_node("Characters/Figure").visible, "사람은 사라졌다")

	# 끝: 하루가 끝날 때 저장
	var done := [false]
	d.finished.connect(func() -> void: done[0] = true)
	check(await _wait_until(func() -> bool: return done[0], 30.0), "「1일차 밤」 뒤 끝 화면")
	check(FileAccess.file_exists(TEST_SAVE), "하루 끝에 저장됐다")
	var saved: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(TEST_SAVE))
	check(int(saved["day"]) == 2, "저장된 일차는 2")
	check(saved["flags"].get("followed_bell") == true and saved["flags"].get("asked_tell_friend") == true and saved["flags"].get("looked_at_grandpa_dinner") == true, "플래그 3개 저장")
	check(saved["notebook"].size() == 6, "수첩 항목 6개 저장 (%d)" % saved["notebook"].size())
	await _finish_scene(scene)


func test_day1_flow_ignore_bell() -> void:
	var gp := root.get_node("GameProgress")
	var nb := root.get_node("Notebook")
	var scene: Node = await _start_day1()
	var d: Node = scene.get_node("Director")
	var hud: Node = scene.get_node("HUD")
	var player: Node3D = scene.get_node("Player")
	d.next_scene = ""
	Engine.time_scale = 12.0
	# 할아버지를 바라보지 않고, 디버그로 식사·부엌을 넘긴다
	d.debug_skip()
	check(d.step == d.Step.KITCHEN, "디버그: 식사 넘기기")
	d.debug_skip()
	check(d.step == d.Step.GRANDMA_RULES, "디버그: 부엌 넘기기")
	d.on_zone_entered("gate")
	d.on_interact("grandma")
	check(await _wait_until(func() -> bool: return hud.is_choosing(), 60.0), "선택지")
	hud._on_choice(1)
	check(gp.get_flag("asked_tell_friend") == false, "묻지 않으면 asked_tell_friend = false")
	check(not nb.has_entry("heard_grandma_guest"), "묻지 않으면 「손님이잖니」를 듣지 못한다")
	d.on_zone_entered("alley_enter")
	d.on_zone_entered("alley_mid")
	d.on_zone_entered("store")
	check(gp.get_flag("followed_bell") == false, "가게로 가면 followed_bell = false")
	check(scene.get_node("House/Props/StoreCurtain").visible, "가게 주인이 커튼을 내린다")
	check(await _wait_until(func() -> bool: return d.returning, 30.0), "돌아오는 길")
	# 사람 쪽을 끝내 보지 않아도 시간이 지나면 끝난다
	_face(player, player.global_position + Vector3(0, 0, -10))
	d.on_zone_entered("return")
	check(await _wait_until(func() -> bool: return d.step == d.Step.END, 40.0), "보지 않아도 끝으로")
	check(not nb.has_entry("heard_grandpa_alone"), "할아버지를 바라보지 않았으면 혼잣말은 적히지 않는다")
	await _finish_scene(scene)


# ---------- 1일차 밤 ~ 2일차 아침 (데모 엔딩) ----------

func test_photo_degrade() -> void:
	var src := Image.create(176, 144, false, Image.FORMAT_RGB8)
	src.fill(Color(0.05, 0.05, 0.05))
	var before := src.get_pixel(10, 10)
	var out: Image = load("res://scenes/day1_night.gd").degrade_photo(src)
	check(out.get_width() == 176 and out.get_height() == 144, "사진 크기는 그대로")
	check(out.get_pixel(10, 10).get_luminance() > 0.05, "어두운 부분을 끌어올린다")
	var differs := false
	for x in 20:
		if not out.get_pixel(x, 5).is_equal_approx(out.get_pixel(x + 1, 5)):
			differs = true
	check(differs, "잡티가 뿌려진다")
	check(src.get_pixel(10, 10) == before, "원본은 바꾸지 않는다")


func test_day1_night_flow() -> void:
	var gp := root.get_node("GameProgress")
	var scene: Node = load("res://scenes/day1_night.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	var d: Node = scene.get_node("Director")
	var hud: Node = scene.get_node("HUD")
	var player: Node3D = scene.get_node("Player")
	var friend: Node3D = scene.get_node("Characters/Friend")
	check(d.next_scene.ends_with("day2_village.tscn"), "1일차 밤 다음은 2일차")
	d.next_scene = ""   # 이 테스트는 데모 엔딩 끝 화면까지만 본다
	Engine.time_scale = 12.0

	check(d.step == d.Step.SLEEP, "밤으로 시작")
	check(not scene.get_node("House/Audio/TV").playing, "밤에는 건넛방 TV가 꺼져 있다")
	check(player.move_locked and await _wait_until(func() -> bool: return player.camera.position.y < 0.5, 2.0), "누워 있다")
	check(friend.lying, "친구도 누워 있다")
	d.on_zone_entered("yard")
	check(d.step == d.Step.SLEEP, "밤에는 마당 구역이 아무 일도 하지 않는다")
	check(await _wait_until(func() -> bool: return d.friend_trips >= 1, 60.0), "친구가 한 번 나간다")
	check(not friend.visible, "나간 동안 친구는 보이지 않는다")
	check(await _wait_until(func() -> bool: return friend.visible and friend.lying, 60.0), "돌아와서 다시 눕는다")
	check(await _wait_until(func() -> bool: return d.friend_trips >= 2, 60.0), "두 번째로 나간다")
	check(await _wait_until(func() -> bool: return d.step == d.Step.MORNING, 90.0), "2일차 아침")
	check(not friend.visible, "아침에 친구가 없다")
	check(d.photo != null and d.photo.get_width() == 176 and d.photo.get_height() == 144, "대문 앞 사진이 만들어졌다 (176x144)")
	check(not scene.get_node("Characters/Man").visible, "사진을 찍은 뒤 남자는 보이지 않는다")
	check(not scene.get_node("House").gate_is_open(), "아침에는 대문이 닫혀 있다")
	check(await _wait_until(func() -> bool: return hud.eyelid_openness() > 0.95 and not player.move_locked, 30.0), "눈을 뜨고 일어난다")

	# 마당에 나오면 문자가 한꺼번에 도착한다
	d.on_zone_entered("yard")
	check(d.step == d.Step.TEXTS, "문자 단계")
	check(hud.phone.visible and player.input_locked, "폰 화면이 열리고 조작을 막는다")
	var messages: Array = root.get_node("Lines").phone_messages()
	check(messages.size() == 6, "원안의 문자 6통 (사진 포함)")
	check(messages[0]["text"] == "화장실 앞에 누가 있어" and messages[1]["text"] == "아 할머니셨어", "첫 번째 화장실 시간대 문자")
	check(messages[4].get("photo", false) and messages[5]["text"] == "저게 뭐지?", "사진 다음 \"저게 뭐지?\"")
	var done := [false]
	d.finished.connect(func() -> void: done[0] = true)
	check(await _wait_until(func() -> bool: return hud.phone.shown_count() == 6, 60.0), "문자 6통이 모두 보인다")
	check(d.step == d.Step.TEXTS, "마지막 문자 뒤 잠시 아무것도 오지 않는다")
	check(await _wait_until(func() -> bool: return done[0], 60.0), "암전 뒤 데모 끝")
	var saved: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(TEST_SAVE))
	check(int(saved["day"]) == 2 and saved["flags"].get("saw_demo_ending") == true, "1일차 밤이 끝날 때 저장 (day 2, saw_demo_ending)")
	await _finish_scene(scene)


# ---------- 1일차 오후: 차 안 → 마을 입구 → 할머니 댁 도착 ----------

func test_day1_car_flow() -> void:
	var nb := root.get_node("Notebook")
	var scene: Node = load("res://scenes/day1_car.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	var d: Node = scene.get_node("Director")
	var player: Node3D = scene.get_node("Player")
	var car: Node3D = scene.get_node("Car")
	d.next_scene = ""
	Engine.time_scale = 12.0
	check(d.step == d.Step.RIDE, "차 안에서 시작")
	check(player.move_locked, "뒷좌석에 앉아 있다 (이동 불가)")
	var chief: Node3D = scene.get_node("Characters/Chief")
	check(not chief.visible, "달리는 동안 이장은 보이지 않는다 (차와 같이 움직이지 않게)")
	var tree: Node3D = car.get_node("Scenery/Tree0")
	var z0 := tree.position.z
	await _wait(0.5)
	check(not is_equal_approx(tree.position.z, z0), "바깥 풍경이 흘러간다")
	scene.get_node("Player/Camera3D/GazeTalk").looked_long.emit("friend")
	check(await _wait_until(func() -> bool: return d.step == d.Step.GATE, 150.0), "마을 입구에 멈춘다")
	check(await _wait_until(func() -> bool: return car.speed == 0.0 and car.get_node("Gate").visible, 10.0), "장승 앞에 멈춘다")
	check(chief.visible, "멈춘 뒤 이장이 창밖에 서 있다")
	check(await _wait_until(func() -> bool: return nb.has_entry("rule_chief_after_dark"), 90.0), "이장의 규칙이 수첩에 적힌다")
	for id in ["rule_chief_shrine", "rule_chief_empty_house", "rule_chief_after_dark"]:
		check(nb.get_entry(id).get("source", "") == "이장", "%s 출처는 이장" % id)
	check(nb.has_entry("heard_chief_alone"), "「혼자? …잘 데려왔네」가 들은 말로 적힌다 (친구는 혼자 산다)")
	var done := [false]
	d.finished.connect(func() -> void: done[0] = true)
	check(await _wait_until(func() -> bool: return done[0], 60.0), "차가 다시 출발하고 장면이 끝난다")
	await _finish_scene(scene)


func test_day1_arrival_flow() -> void:
	var scene: Node = load("res://scenes/day1_arrival.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	var d: Node = scene.get_node("Director")
	var player: Node3D = scene.get_node("Player")
	var grandpa: Node3D = scene.get_node("Characters/Grandpa")
	d.next_scene = ""
	Engine.time_scale = 12.0
	check(d.step == d.Step.GREET, "대문 앞 인사로 시작")
	check(scene.get_node("House").gate_is_open(), "대문이 열려 있다")
	check(player.move_locked, "인사하는 동안은 서 있는다")
	check(grandpa.visible, "할아버지도 대문 안에서 맞는다")
	d.on_zone_entered("yard")
	check(d.step == d.Step.GREET, "인사가 끝나기 전에는 들어가지 않는다")
	check(await _wait_until(func() -> bool: return d.step == d.Step.ENTER, 90.0), "인사가 끝나면 들어갈 수 있다")
	check(not player.move_locked, "이제 걸을 수 있다")
	check(root.get_node("Notebook").has_entry("heard_grandma_alone"), "「…그래. 혼자구나.」가 들은 말로 적힌다")
	await _wait(6.0)
	check(grandpa.global_position.distance_to(scene.get_node("House/Markers/Yard_Walk_E").global_position) < 0.1, "할아버지도 따라 들어간다")
	var done := [false]
	d.finished.connect(func() -> void: done[0] = true)
	d.on_zone_entered("yard")
	check(await _wait_until(func() -> bool: return done[0], 30.0), "마당에 들어서면 저녁 밥상으로")
	await _finish_scene(scene)


# ---------- 화면 스타일 ----------

func test_graphics_styles() -> void:
	var gs := root.get_node("GraphicsStyle")
	check(gs.style_ids() == ["basic", "retro", "camcorder", "cinematic", "lofi"], "스타일 다섯 가지")
	for id in gs.style_ids():
		check(gs.display_name(id) != "" and not gs.display_name(id).begins_with("style_"), "스타일 이름 %s" % id)
	var scene: Node = await _start_day1()
	scene.get_node("Director").next_scene = ""
	var house: Node = scene.get_node("House")
	var env: Environment = house.get_node("WorldEnvironment").environment
	var wall: CSGCylinder3D = house.get_node("Props/DinnerTable")   # 텍스처 없는 단색 재질
	var plaster: CSGBox3D = house.get_node("Geometry/AnchaeBack")   # 흙벽 텍스처
	check(plaster.material.albedo_texture != null, "벽에 흙벽 텍스처")
	var base_fog := env.fog_density
	var base_tonemap := env.tonemap_mode
	await process_frame
	check(not gs.overlay_active(), "기본 스타일은 후처리 없음")

	check(gs.set_style("cinematic"), "영화 스타일 적용")
	check(env.glow_enabled and env.tonemap_mode == Environment.TONE_MAPPER_ACES, "영화: 빛 번짐 + ACES")
	check(is_equal_approx(env.fog_density, base_fog * 1.3), "영화: 안개 배율")
	check(wall.material.albedo_texture != null and wall.material.normal_enabled, "영화: 단색 재질에 결")
	check(not plaster.material.has_meta("gs_detail"), "영화: 원래 텍스처는 그대로")
	check(house.get_node("Lights/DaecheongLamp").shadow_blur > 2.0, "영화: 부드러운 그림자")
	await process_frame
	check(gs.overlay_active() and float(gs.screen_param("vignette")) > 0.0, "영화: 후처리 켜짐")
	house.apply_preset("night")
	check(is_equal_approx(env.fog_density, 0.035 * 1.3), "조명 프리셋을 바꿔도 안개 배율 유지")
	house.apply_preset("dusk")

	gs.set_style("retro")
	check(float(gs.screen_param("pixel_height")) > 0.0 and env.tonemap_mode == Environment.TONE_MAPPER_LINEAR, "레트로: 낮은 해상도")
	check(wall.material.texture_filter == BaseMaterial3D.TEXTURE_FILTER_NEAREST, "레트로: 뭉개지지 않는 결")
	check(house.get_node("Lights/DaecheongLamp").shadow_blur < 2.0, "레트로: 그림자 원래대로")

	gs.set_style("camcorder")
	check(float(gs.screen_param("grain")) > 0.0 and float(gs.screen_param("pixel_height")) == 0.0, "캠코더: 노이즈, 해상도는 그대로")

	gs.set_style("basic")
	check(is_equal_approx(env.fog_density, base_fog) and env.tonemap_mode == base_tonemap and not env.glow_enabled, "기본으로 돌아오면 원래 값")
	check(wall.material.albedo_texture == null and not wall.material.has_meta("gs_detail"), "기본: 결을 지운다")
	await process_frame
	check(not gs.overlay_active(), "기본: 후처리 꺼짐")

	check(gs.cycle() == "retro", "화면 버튼: 다음 스타일")
	var cfg := ConfigFile.new()
	check(cfg.load(TEST_SETTINGS) == OK and cfg.get_value("graphics", "style") == "retro", "고른 스타일을 저장한다")
	check(not gs.set_style("nope", false), "없는 스타일은 거부")
	check(gs.current == "retro", "거부해도 그대로")
	gs.set_style("basic", false)
	await _finish_scene(scene)


# ---------- 조작감 ----------

func test_player_controls() -> void:
	var scene: Node = await _start_day1()
	var d: Node = scene.get_node("Director")
	d.next_scene = ""
	var player: Node3D = scene.get_node("Player")
	var hud: Node = scene.get_node("HUD")
	d.debug_skip()   # 부엌 단계: 일어서서 걸을 수 있다
	await _wait(0.5)
	check(not player.move_locked, "부엌에서는 걸을 수 있다")

	# 장면이 잠그면 수첩을 열었다 닫아도 풀리지 않는다
	player.story_locked = true
	hud.notebook_ui.toggle()
	await process_frame
	hud.notebook_ui.close_notebook()
	await process_frame
	check(player.input_locked, "장면 잠금은 수첩을 닫아도 그대로")
	player.story_locked = false
	check(not player.input_locked, "장면 잠금을 풀면 움직인다")

	# 선택지 위에서 시작한 터치는 시점·이동으로 쓰지 않는다
	hud.show_choices(["가", "나"])
	await process_frame
	var panel: Control = hud._choices
	check(hud.blocks_touch(panel.get_global_rect().get_center()), "선택지 위 터치는 막는다")
	hud._on_choice(0)

	# 걸으면 서서히 빨라지고 발소리 신호가 난다
	var steps := [0]
	player.footstep.connect(func() -> void: steps[0] += 1)
	player.place(Vector3(7.0, 0, 4.0), 180.0)
	Input.action_press("move_forward")
	await _wait(0.05)
	var early := Vector2(player.velocity.x, player.velocity.z).length()
	await _wait(1.5)
	var later := Vector2(player.velocity.x, player.velocity.z).length()
	Input.action_release("move_forward")
	check(early < later and later > 1.8, "가속해서 걷는다 (%.2f → %.2f)" % [early, later])
	check(steps[0] >= 2, "발소리 신호 (%d)" % steps[0])
	await _wait(0.6)
	check(Vector2(player.velocity.x, player.velocity.z).length() < 0.05, "손을 떼면 멈춘다")

	# iPad: 오른쪽 화면을 짧게 톡 치면 가운데 점이 가리키는 것을 조사한다
	var jar0: Node3D = scene.get_node("House/Props/WaterJar")
	player.place(Vector3(3.2, 0, 2.6), 180.0)
	_face(player, jar0.global_position, true)
	await _wait(0.2)
	var tap := InputEventScreenTouch.new()
	tap.index = 0
	tap.position = Vector2(1000, 300)
	tap.pressed = true
	player._on_touch(tap)
	var up := tap.duplicate()
	up.pressed = false
	player._on_touch(up)
	check(scene.get_node("Director").water_done, "톡 쳐서 물을 뜬다")
	# 물동이를 살짝 빗겨 봐도 잡힌다 (조준 보정)
	var jar: Node3D = scene.get_node("House/Props/WaterJar")
	player.place(Vector3(3.2, 0, 2.6), 180.0)
	_face(player, jar.global_position, true)
	player.rotation.y += 0.05
	check(await _wait_until(func() -> bool: return hud.prompt_text() == _ui("prompt_water"), 3.0), "조금 빗나가도 「물 뜨기」")
	await _finish_scene(scene)


# ---------- 마을 ----------

func test_village() -> void:
	var scene: Node = await _start_day1()
	scene.get_node("Director").next_scene = ""
	var house: Node = scene.get_node("House")
	check(house.floor_kind(Vector3(7, 0, -2)) == "wood" and house.floor_kind(Vector3(9, 0, 20)) == "snow", "대청은 마루, 골목은 눈")
	check(house.get_node("Audio/WallClock").bus == "Ambience", "벽시계는 배경 소리 (할아버지가 돌아보면 같이 멈춘다)")
	for path in ["Geometry/Village/VillageHall", "Geometry/Village/EmptyHouse", "Geometry/Village/Entrance/DangsanTrunk",
			"Geometry/Village/MountainEntrance/Rope", "Geometry/Village/Bridge", "Lights/StreetLampFlicker", "Audio/Wind", "Audio/AmbientEvents"]:
		check(house.has_node(path), "마을: %s" % path)
	var zone_ids: Array = []
	for z in house.zones():
		zone_ids.append(z.zone_id)
	for id in ["village_hall", "empty_house", "mountain_rope", "village_entrance"]:
		check(id in zone_ids, "마을 구역 %s" % id)
	# 마을 사람: 가까이 가면 고개를 돌려 본다
	var villager: Node3D = scene.get_node("Characters/VillagerAlleyEnd")
	var player: Node3D = scene.get_node("Player")
	check(villager.has_node("Watcher"), "골목 끝 마을 사람")
	var head: Node3D = villager.get_node("Head")
	player.place(villager.global_position + Vector3(4.0, 0, -3.0), 0.0)   # 옆에 서서 다른 곳을 본다
	_face(player, villager.global_position + Vector3(10, 1.5, -10))
	var before := head.rotation.y
	await _wait(1.5)
	check(absf(head.rotation.y - before) > 0.3, "마을 사람이 고개를 돌려 플레이어를 본다")
	# 플레이어가 똑바로 쳐다보면 고개를 돌린다
	_face(player, head.global_position)
	await _wait(2.2)
	check(not villager.get_node("Watcher").is_watching(), "쳐다보면 고개를 돌린다")
	await _finish_scene(scene)


# ---------- 2일차 ----------

func test_day2_flow() -> void:
	var gp := root.get_node("GameProgress")
	var nb := root.get_node("Notebook")
	var scene: Node = load("res://scenes/day2_village.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	var d: Node = scene.get_node("Director")
	var player: Node3D = scene.get_node("Player")
	var house: Node = scene.get_node("House")
	var grandpa: Node3D = scene.get_node("Characters/Grandpa")
	d.next_scene = ""
	Engine.time_scale = 12.0
	check(d.step == d.Step.BREAKFAST and player.move_locked, "설날 아침 밥상으로 시작")
	check(house.prop("DrinkPack").visible and house.prop("DrinkPack").has_meta("interact_id"), "2일차 물건이 켜진다")
	var prep: Node3D = house.get_node("Geometry/Village/FeastPrep")
	check(not prep.visible and prep.find_children("*", "CollisionShape3D", true, false).all(func(c: Node) -> bool: return c.disabled), "2일차에는 잔치 준비가 없다 (안 보이고 막히지도 않는다)")
	scene.get_node("Player/Camera3D/GazeTalk").looked_long.emit("grandpa")
	check(nb.has_entry("heard_grandpa_bus"), "할아버지 혼잣말: 첫차는 아홉 시")
	d.on_interact("friend_bowl")
	check(nb.has_entry("seen_friend_bowl"), "친구 자리의 떡국 (아침 밥상에서 볼 수 있다)")
	check(await _wait_until(func() -> bool: return d.step == d.Step.EXPLORE, 90.0), "밥을 먹고 나면 마을로")
	check(nb.has_entry("heard_mom_seoul"), "엄마: 친구는 서울 갔다")
	check(nb.conflicts_of("seen_friend_bowl").has("heard_mom_seoul"), "친구 자리의 떡국 ↔ 서울 갔다")
	check(nb.conflicts_of("heard_mom_seoul").size() >= 1, "엄마 말과 할아버지 혼잣말이 부딪힌다")
	check(not player.move_locked, "걸을 수 있다")
	check(grandpa.global_position.distance_to(house.marker("Jangdok_Grandpa").global_position) < 0.1, "할아버지는 장독대 옆에 서 있다")
	check(scene.get_node("HUD").objective_text().contains("■■■■"), "남은 시간 네 칸")

	# 시간을 쓰지 않는 단서
	d.on_interact("friend_shoes")
	check(nb.has_entry("seen_friend_shoes") and d.slots_left == 4, "사랑채 앞 운동화 (시간 안 씀)")
	# 구멍가게
	d.on_interact("store_owner")
	check(d.slots_left == 3 and nb.has_entry("heard_store_never") and nb.has_entry("rule_store_yard"), "가게 주인: 못 봤다 + 마을 사람 규칙")
	d.on_interact("drink_pack")
	check(nb.has_entry("seen_drink_pack") and nb.conflicts_of("seen_drink_pack").has("heard_store_never"), "음료수 팩과 가게 주인 말이 부딪힌다")
	d.on_interact("store_owner")
	check(d.slots_left == 3, "같은 장소는 다시 시간을 쓰지 않는다")
	# 마을 끝 빈집 (규칙 위반)
	d.on_zone_entered("empty_house")
	check(gp.get_flag("entered_empty_house") == true, "빈집에 들어갔다 (규칙 위반 기록)")
	d.on_interact("empty_photo")
	d.on_interact("empty_marks")
	check(d.slots_left == 2 and nb.has_entry("seen_empty_photo") and nb.has_entry("seen_empty_marks"), "빈집 안은 한 칸으로 여러 개를 본다")
	d.on_zone_exited("empty_house")
	check(await _wait_until(func() -> bool: return nb.has_entry("heard_chief_seoul"), 20.0), "빈집에서 나오면 이장: 친구는 서울 갔다며?")
	# 산 입구
	d.on_interact("rope")
	check(d.slots_left == 1 and nb.has_entry("seen_rope_footprints"), "금줄 앞 발자국")
	check(scene.get_node("Characters/Figure").visible, "금줄 너머에 그 남자가 잠깐 서 있다")
	# 마지막 칸: 마을회관 → 해가 진다
	d.on_interact("hall_door")
	check(d.step == d.Step.SUNSET and d.slots_left == 0, "시간을 다 쓰면 해가 진다")
	check(nb.has_entry("seen_hall_shoes"), "마을회관 앞 신발")
	d.on_interact("wall_gap")
	check(not nb.has_entry("heard_shaman_grandson") and not d.visited.has("shaman"), "해가 지면 더 볼 수 없다")
	# 집으로
	var done := [false]
	d.finished.connect(func() -> void: done[0] = true)
	player.place(Vector3(-20, 0, 42), 0.0)
	d.on_zone_entered("yard")
	check(await _wait_until(func() -> bool: return done[0], 40.0), "마당에 들어오면 2일차 끝")
	var saved: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(TEST_SAVE))
	check(int(saved["day"]) == 3, "저장된 일차는 3")
	check(saved["flags"].get("entered_empty_house") == true and saved["flags"].get("day2_visited_store") == true, "2일차 플래그 저장")
	await _finish_scene(scene)


func test_day_props_hidden_on_day1() -> void:
	var scene: Node = await _start_day1()
	scene.get_node("Director").next_scene = ""
	var house: Node = scene.get_node("House")
	check(not house.prop("DrinkPack").visible, "1일차에는 음료수 팩이 없다")
	check(not house.prop("HallDoor").has_meta("interact_id"), "1일차에는 마을회관 문을 두드릴 수 없다")
	await _finish_scene(scene)


func test_title_continue() -> void:
	var gp := root.get_node("GameProgress")
	var title_scene: PackedScene = load("res://ui/title_menu.tscn")
	var t: Node = title_scene.instantiate()
	root.add_child(t)
	await process_frame
	check(t.find_child("Continue", true, false) == null, "저장이 없으면 이어하기가 없다")
	t.queue_free()
	await process_frame
	gp.day = 2
	gp.save_game()
	gp.reload()
	t = title_scene.instantiate()
	root.add_child(t)
	await process_frame
	var cont: Button = t.find_child("Continue", true, false)
	check(cont != null and cont.text.contains("2"), "2일차 저장이 있으면 「이어하기 (2일차)」")
	t.queue_free()
	await process_frame


func test_settings_and_pause() -> void:
	var st := root.get_node("Settings")
	var gs := root.get_node("GraphicsStyle")
	var scene: Node = await _start_day1()
	scene.get_node("Director").next_scene = ""
	var player: Node3D = scene.get_node("Player")
	var hud: Node = scene.get_node("HUD")
	st.set_value("camera_sensitivity", 2.0)
	check(is_equal_approx(player._look_scale, 2.0), "시점 감도가 바로 적용된다")
	st.set_value("subtitle_size", 2)
	check(hud.subtitles.get_theme_font_size("font_size") == 34, "자막 크게")
	st.set_value("head_bob", false)
	check(player.head_bob == 0.0, "화면 흔들림 끄기")
	var cfg := ConfigFile.new()
	check(cfg.load(TEST_SETTINGS) == OK and cfg.get_value("settings", "subtitle_size") == 2, "설정이 저장된다")
	# 일시정지
	hud.open_pause()
	check(paused and player.input_locked, "일시정지: 게임이 멈추고 조작이 막힌다")
	hud._open_settings()
	check(hud.settings_panel.visible and not hud._pause.visible, "일시정지에서 설정 열기 (메뉴는 가린다)")
	hud.settings_panel.close_panel()
	check(hud._pause.visible and paused, "설정을 닫으면 일시정지 메뉴로")
	hud.resume()
	check(not paused and not player.input_locked and not hud.settings_panel.visible, "계속하기")
	# 품질: 낮음이면 점광원 그림자를 끈다
	var lamp: OmniLight3D = scene.get_node("House/Lights/DaecheongLamp")
	gs.set_quality("low", false)
	check(not lamp.shadow_enabled and is_equal_approx(root.scaling_3d_scale, 0.75), "품질 낮음: 그림자 끄고 해상도 75%")
	gs.set_quality("high", false)
	check(lamp.shadow_enabled and is_equal_approx(root.scaling_3d_scale, 1.0), "품질 높음: 원래대로")
	check(scene.get_node("House/Lights/Flashlight").shadow_enabled, "손전등 그림자는 품질과 상관없이 켜져 있다")
	await _finish_scene(scene)


# 대사·화면 문구에 쓰인 글자가 모두 글꼴에 있어야 한다 (없으면 iPad에서 네모로 나온다)
func test_font_covers_text() -> void:
	var path: String = ProjectSettings.get_setting("gui/theme/custom_font", "")
	check(path != "" and ResourceLoader.exists(path), "한글 글꼴이 지정돼 있다")
	if path == "":
		return
	var font: Font = load(path)
	var text := FileAccess.get_file_as_string("res://data/lines_ko.json") + FileAccess.get_file_as_string("res://data/notebook_entries.json")
	var missing := {}
	for i in text.length():
		var c := text.unicode_at(i)
		if c >= 0xAC00 and c <= 0xD7A3 and not font.has_char(c):
			missing[String.chr(c)] = true
	check(missing.is_empty(), "글꼴에 없는 글자: %s (tools/subset_font.py 다시 실행)" % "".join(missing.keys()))


# ---------- 결말 · 2일차 밤 · 3일차 · 마지막 밤 · 에필로그 ----------

func _load_scene(path: String) -> Node:
	var scene: Node = load(path).instantiate()
	root.add_child(scene)
	await process_frame
	scene.get_node("Director").next_scene = ""
	return scene


func test_ending_logic() -> void:
	var gp := root.get_node("GameProgress")
	check(gp.decide_ending() == "madness", "아무것도 안 하면: 미치는 결말")
	gp.set_flag("trusted_ajussi", true)
	gp.set_flag("gave_evidence_to_ajussi", true)
	check(gp.decide_ending() == "revenge", "아저씨를 믿고 사진 이야기: 복수 결말")
	gp.set_flag("found_ritual_site", true)
	gp.set_flag("stayed_with_friend", true)
	check(gp.decide_ending() == "revenge", "할아버지 경고 1개뿐이면 아직 해피 아님")
	gp.set_flag("followed_bell", true)
	check(gp.grandpa_warnings_followed() == 2 and gp.decide_ending() == "rescue", "믿음 + 당집 + 경고 2개: 친구를 구함")
	gp.set_flag("reported_ajussi", true)
	check(gp.decide_ending() == "madness", "아저씨를 알렸으면 해피가 닫힌다")


func test_day2_night_flow() -> void:
	var gp := root.get_node("GameProgress")
	var nb := root.get_node("Notebook")
	var scene: Node = await _load_scene("res://scenes/day2_night.tscn")
	var d: Node = scene.get_node("Director")
	var house: Node = scene.get_node("House")
	Engine.time_scale = 12.0
	check(d.step == d.Step.WAKE, "2일차 밤: 사랑채에서 깬다")
	check(house.prop("ListenDoor").has_meta("interact_id") and not house.prop("DrinkPack").visible, "2일차 밤 물건만 켜진다")
	check(await _wait_until(func() -> bool: return d.step == d.Step.FREE, 30.0), "일어나 돌아다닐 수 있다")
	d.on_interact("listen_door")
	check(await _wait_until(func() -> bool: return nb.has_entry("heard_parents"), 40.0), "문 너머 대화를 들었다")
	check(gp.get_flag("heard_parents") == true, "heard_parents")
	d.on_zone_exited("sarang")
	var done := [false]
	d.finished.connect(func() -> void: done[0] = true)
	d.on_zone_entered("sarang")
	check(d.step == d.Step.SLEEP, "사랑채로 돌아오면 잔다")
	check(scene.get_node("Characters/Grandpa").visible, "방문 앞에 할아버지")
	check(await _wait_until(func() -> bool: return done[0], 40.0), "2일차 밤 끝")
	var saved: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(TEST_SAVE))
	check(int(saved["day"]) == 3 and saved["flags"].get("heard_parents") == true, "저장: 3일차, 엿들음")
	await _finish_scene(scene)


func test_day3_follow_flow() -> void:
	var gp := root.get_node("GameProgress")
	var nb := root.get_node("Notebook")
	nb.add("seen_empty_photo")   # 2일차에 빈집 가족사진을 봤다
	var scene: Node = await _load_scene("res://scenes/day3.tscn")
	var d: Node = scene.get_node("Director")
	var house: Node = scene.get_node("House")
	var hud: Node = scene.get_node("HUD")
	var ajussi: Node3D = scene.get_node("Characters/Ajussi")
	Engine.time_scale = 12.0
	check(await _wait_until(func() -> bool: return d.step == d.Step.EXPLORE, 60.0), "3일차 아침 뒤 마을로")
	check(not house.get_node("Geometry/Village/MountainEntrance/Rope").visible, "금줄이 풀려 있다")
	var prep: Node3D = house.get_node("Geometry/Village/FeastPrep")
	check(prep.visible, "마을회관 앞에 잔치 준비")
	var mom: Node3D = scene.get_node("Characters/Mom")
	check(mom.visible and mom.global_position.distance_to(house.marker("Tent_Mom").global_position) < 0.1, "엄마는 천막 아래")
	check(mom.get_node("Hitbox").get_meta("interact_id", "") == "mom_d3", "엄마에게 말을 걸 수 있다")
	d.on_interact("mom_d3")
	check(mom.get_node("Hitbox").get_meta("interact_id", "") == "", "엄마는 한 번만 말한다")
	hud.subtitles.clear_queue()
	d.on_zone_entered("forest_path")
	check(d.step == d.Step.MEET and ajussi.visible, "숲길에서 아저씨를 만난다")
	check(await _wait_until(func() -> bool: return hud.is_choosing(), 40.0), "따라갈지 고른다")
	check(nb.has_entry("heard_ajussi_alive"), "「아직 살아 있다」가 적힌다")
	hud._on_choice(0)
	check(d.step == d.Step.FOLLOW and gp.get_flag("trusted_ajussi") == true, "따라간다 (trusted_ajussi)")
	d.on_zone_entered("hideout")
	check(await _wait_until(func() -> bool: return hud.is_choosing(), 40.0), "사진 이야기를 꺼낼지 고른다")
	check(nb.has_entry("rule_ajussi"), "아저씨의 규칙이 적힌다")
	hud._on_choice(0)
	check(await _wait_until(func() -> bool: return nb.has_entry("heard_ajussi_photo"), 40.0), "「그 집 할매가 골랐다」")
	check(gp.get_flag("gave_evidence_to_ajussi") == true, "gave_evidence_to_ajussi")
	check(await _wait_until(func() -> bool: return nb.has_entry("heard_ajussi_bye"), 40.0), "「내일 밤, 뒷문으로 나와라」")
	d.on_interact("hideout_items")
	d.on_interact("ritual_site")
	d.on_interact("friend_phone")
	check(gp.get_flag("found_ritual_site") == true and nb.has_entry("seen_friend_phone"), "당집: 굿 준비와 친구 휴대폰")
	d.on_zone_entered("yard")
	check(d.step == d.Step.DUSK, "집에 오면 해 질 녘")
	check(scene.get_node("Characters/Grandpa").get_node("Hitbox").get_meta("interact_id", "") == "grandpa_d3", "장독대 할아버지에게 말을 걸 수 있다")
	var done := [false]
	d.finished.connect(func() -> void: done[0] = true)
	d.on_interact("grandpa_d3")
	check(await _wait_until(func() -> bool: return done[0], 60.0), "3일차 끝")
	check(nb.has_entry("heard_grandpa_twice"), "「내가 한 번이면 됐다. 두 번은 안 된다.」")
	var saved: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(TEST_SAVE))
	check(int(saved["day"]) == 4, "저장: 마지막 밤")
	await _finish_scene(scene)


func test_day3_report_flow() -> void:
	var gp := root.get_node("GameProgress")
	var scene: Node = await _load_scene("res://scenes/day3.tscn")
	var d: Node = scene.get_node("Director")
	var hud: Node = scene.get_node("HUD")
	Engine.time_scale = 12.0
	check(await _wait_until(func() -> bool: return d.step == d.Step.EXPLORE, 60.0), "3일차 마을로")
	d.on_zone_entered("forest_path")
	check(await _wait_until(func() -> bool: return hud.is_choosing(), 40.0), "선택지")
	hud._on_choice(1)
	check(d.step == d.Step.REPORTED and gp.get_flag("reported_ajussi") == true, "할머니에게 알린다")
	check(not scene.get_node("Characters/Ajussi").visible, "아저씨는 사라진다")
	d.on_zone_entered("yard")
	check(await _wait_until(func() -> bool: return d.step == d.Step.DUSK, 40.0), "할머니 「잘했다」 뒤 해 질 녘")
	await _finish_scene(scene)


func test_last_night_rescue() -> void:
	var gp := root.get_node("GameProgress")
	for f in ["trusted_ajussi", "found_ritual_site", "stayed_with_friend", "followed_bell"]:
		gp.set_flag(f, true)
	var scene: Node = await _load_scene("res://scenes/last_night.tscn")
	var d: Node = scene.get_node("Director")
	var house: Node = scene.get_node("House")
	var friend: Node3D = scene.get_node("Characters/Friend")
	Engine.time_scale = 12.0
	check(d.ending == "rescue", "결말: 친구를 구함")
	check(await _wait_until(func() -> bool: return d.step == d.Step.ESCAPE, 60.0), "가족이 나가면 탈출 시작")
	check(not house.prop("BackGate").visible, "뒷문이 열려 있다")
	check(friend.visible and scene.get_node("Characters/Chief").visible, "당집에 친구와 이장")
	check(house.is_gut_playing(), "굿 소리가 들린다")
	d.on_zone_entered("shrine")
	check(await _wait_until(func() -> bool: return friend.get_node("Hitbox").get_meta("interact_id", "") == "take_friend", 30.0), "소동 뒤 친구를 데려갈 수 있다")
	check(not house.is_gut_playing(), "소동이 나면 굿 소리가 뚝 그친다")
	d.on_interact("take_friend")
	check(friend.get_node("Follow").active and gp.get_flag("rescued_friend") == true, "친구가 따라온다")
	d.on_zone_entered("escape_fork")
	check(gp.get_flag("saw_torch_out") == true, "갈림길에서 횃불이 꺼진다")
	check(house.prop("DadCar").visible, "마을 입구에 아빠 차")
	var done := [false]
	d.finished.connect(func() -> void: done[0] = true)
	d.on_interact("dad_car")
	check(await _wait_until(func() -> bool: return done[0], 40.0), "「…타.」 뒤 끝")
	check(gp.get_flag("saw_ending_rescue") == true, "결말 기록")
	await _finish_scene(scene)


func test_last_night_madness() -> void:
	var gp := root.get_node("GameProgress")
	var scene: Node = await _load_scene("res://scenes/last_night.tscn")
	var d: Node = scene.get_node("Director")
	Engine.time_scale = 12.0
	check(d.ending == "madness", "결말: 미침")
	check(await _wait_until(func() -> bool: return scene.get_node("House").is_gut_playing(), 60.0), "기다리는 밤: 멀리 굿 소리")
	check(await _wait_until(func() -> bool: return not scene.get_node("House").is_gut_playing(), 60.0), "굿 소리가 뚝 그친다")
	check(await _wait_until(func() -> bool: return not scene.get_node("House/Lights/DaecheongLamp").visible, 10.0), "그 순간 집 안 불이 꺼진다")
	check(await _wait_until(func() -> bool: return d.step == d.Step.DAWN, 120.0), "기다리는 밤 → 새벽")
	check(not scene.get_node("House").is_gut_playing(), "새벽에는 굿 소리가 없다")
	check(await _wait_until(func() -> bool: return scene.get_node("House/Lights/DaecheongLamp").visible, 5.0), "새벽에 불이 다시 들어온다")
	check(scene.get_node("House").prop("BackGate").visible, "뒷문은 닫혀 있다")
	var done := [false]
	d.finished.connect(func() -> void: done[0] = true)
	d.on_interact("sarang_door")
	check(await _wait_until(func() -> bool: return done[0], 40.0), "사랑채는 비어 있다 → 끝")
	await _finish_scene(scene)


func test_last_night_revenge() -> void:
	var gp := root.get_node("GameProgress")
	gp.set_flag("trusted_ajussi", true)
	gp.set_flag("gave_evidence_to_ajussi", true)
	var scene: Node = await _load_scene("res://scenes/last_night.tscn")
	var d: Node = scene.get_node("Director")
	Engine.time_scale = 12.0
	check(d.ending == "revenge", "결말: 복수")
	var done := [false]
	d.finished.connect(func() -> void: done[0] = true)
	check(await _wait_until(func() -> bool: return scene.get_node("Characters/Ajussi").visible, 120.0), "새벽 마당에 그 남자")
	check(await _wait_until(func() -> bool: return done[0], 40.0), "끝")
	await _finish_scene(scene)


func test_epilogues() -> void:
	var gp := root.get_node("GameProgress")
	for e in ["rescue", "madness", "revenge"]:
		gp.set_flag("ending", e)
		var scene: Node = await _load_scene("res://scenes/epilogue.tscn")
		var d: Node = scene.get_node("Director")
		Engine.time_scale = 12.0
		check(d.ending == e and d.cuts.size() >= 3, "에필로그 %s: 컷 %d개" % [e, d.cuts.size()])
		var done := [false]
		d.finished.connect(func() -> void: done[0] = true)
		check(await _wait_until(func() -> bool: return done[0], 80.0), "에필로그 %s 끝까지" % e)
		if e == "rescue":
			check(scene.get_node("House").prop("FuneralPortrait").visible, "마지막 컷: 영정 사진")
		check(gp.get_flag("saw_epilogue_" + e) == true, "에필로그 %s 기록" % e)
		await _finish_scene(scene)


# 걷는 도중 place로 옮기면 그 자리에 그대로 있어야 한다 (걷기 트윈이 다시 끌고 가지 않는다)
func test_place_interrupts_walk() -> void:
	var p: Node3D = load("res://characters/person.tscn").instantiate()
	root.add_child(p)
	await process_frame
	p.global_position = Vector3.ZERO
	var walked := [false]
	var walk := func() -> void:
		await p.walk_to(Vector3(10, 0, 0), 2.0)
		walked[0] = true
	walk.call()
	await create_timer(0.3).timeout
	p.place(Vector3(0, 0, 5), 0.0)
	await create_timer(0.5).timeout
	check(p.global_position.distance_to(Vector3(0, 0, 5)) < 0.01, "걷다가 옮겨도 새 자리에 있다")
	check(walked[0], "기다리던 걷기도 끝난다")
	p.queue_free()
	await process_frame


# 처음(차 안)부터 에필로그까지 장면이 빠짐없이 이어진다. 장면 파일이 _init의 다음 장면을 덮어쓰지 않는지도 본다.
func test_story_chain() -> void:
	var chain := ["day1_car", "day1_arrival", "day1_evening", "day1_night", "day2_village", "day2_night", "day3", "last_night", "epilogue"]
	for i in chain.size():
		var path := "res://scenes/%s.tscn" % chain[i]
		check(ResourceLoader.exists(path), "장면 파일: " + chain[i])
		var scene: Node = load(path).instantiate()
		var d: Node = scene.get_node("Director")
		var expected := "" if i == chain.size() - 1 else "res://scenes/%s.tscn" % chain[i + 1]
		check(d.next_scene == expected, "%s 다음은 %s (지금: %s)" % [chain[i], expected, d.next_scene])
		scene.free()


# 땅의 높낮이: 이야기 장소(마커)·구역·사람 자리는 평평하고, 빈 땅에는 실제로 언덕이 있다
func test_terrain() -> void:
	var house: Node3D = load("res://spaces/house.tscn").instantiate()
	root.add_child(house)
	await process_frame
	var bumpy: Array = []
	for m in house.get_node("Markers").get_children():
		var p: Vector3 = m.global_position
		if TerrainHeight.height(p.x, p.z) > 0.02:
			bumpy.append("%s %.2f" % [m.name, TerrainHeight.height(p.x, p.z)])
	check(bumpy.is_empty(), "마커는 평평한 땅 위에 있다 " + str(bumpy))
	var zone_bumpy: Array = []
	for z in house.get_node("Zones").get_children():
		var p: Vector3 = z.global_position
		if TerrainHeight.height(p.x, p.z) > 0.02:
			zone_bumpy.append(z.name)
	check(zone_bumpy.is_empty(), "구역도 평평한 땅 위에 있다 " + str(zone_bumpy))
	var top := 0.0
	for x in range(-30, 0, 2):
		top = maxf(top, TerrainHeight.height(float(x), 16.0))
	check(top > 0.3, "집 뒤 빈 땅에는 언덕이 있다 (%.2f m)" % top)
	check(TerrainHeight.height(0.0, -30.0) > 5.0, "뒷산 쪽은 높다")
	check(house.get_node("Geometry/Village/Terrain/TerrainBody") != null, "지형 충돌이 만들어진다")
	# 언덕 위에서 떨어뜨린 물체가 지형에 걸린다
	var space := house.get_world_3d().direct_space_state
	await process_frame
	var q := PhysicsRayQueryParameters3D.create(Vector3(-20, 30, 16), Vector3(-20, -5, 16))
	var hit := space.intersect_ray(q)
	check(not hit.is_empty() and absf(hit["position"].y - (TerrainHeight.height(-20, 16) - 0.03)) < 0.1, "지형 충돌 높이가 맞다")
	house.queue_free()
	await process_frame


# 할아버지는 안 볼 때 천천히 돌아보고, 카메라가 보면 고개를 홱 돌린다
func test_grandpa_uncanny() -> void:
	var w := Node3D.new()
	root.add_child(w)
	var cam := Camera3D.new()
	w.add_child(cam)
	cam.make_current()
	var g: Node3D = load("res://characters/grandpa.tscn").instantiate()
	w.add_child(g)
	await process_frame
	g.place(Vector3.ZERO, 0.0)   # 앞쪽 -Z
	check(g.has_meta("rigged"), "할아버지가 뼈대 모델이다")
	check(g.get_node_or_null("Rig/Armature/Skeleton3D/BoneLook") != null, "BoneLook이 붙는다")
	# 카메라는 할아버지 오른쪽(+X)에 서서 반대쪽을 본다 (할아버지를 안 본다)
	cam.global_position = Vector3(4, 1.5, -1)
	cam.look_at(Vector3(10, 1.5, -1))
	g._manual_until = 0.0
	Engine.time_scale = 4.0
	await create_timer(6.0 * 4.0 / 4.0).timeout
	var head: Node3D = g.get_node("Head")
	check(head.rotation.y < -0.3, "안 보면 고개를 돌려 카메라 쪽을 본다 (%.2f)" % head.rotation.y)
	cam.look_at(g.global_position + Vector3(0, 1.4, 0))
	await create_timer(0.6).timeout
	check(absf(head.rotation.y) < 0.05, "보면 고개를 홱 돌린다 (%.2f)" % head.rotation.y)
	Engine.time_scale = 1.0
	w.queue_free()
	await process_frame


# 이상현상 관리자: 발동·복구·없는 id·저장/불러오기 (가짜 장면으로 확인)
func test_anomaly_manager() -> void:
	var am := root.get_node("AnomalyManager")
	am.restore_all()
	check(am.has_anomaly("photo_missing_person"), "가족사진 이상현상이 정의되어 있다")
	var house := Node3D.new()
	house.name = "House"
	root.add_child(house)
	var props := Node3D.new()
	props.name = "Props"
	house.add_child(props)
	var photo := Node3D.new()
	photo.name = "FamilyPhoto"
	props.add_child(photo)
	var person := Node3D.new()
	person.name = "MissingPerson"
	photo.add_child(person)
	await process_frame
	check(am.activate("photo_missing_person"), "이상현상이 발동된다")
	check(not person.visible, "사진 속 사람이 사라진다")
	check(am.is_active("photo_missing_person"), "발동 상태로 기록된다")
	check(am.activate("photo_missing_person"), "이미 발동된 것을 다시 불러도 괜찮다")
	var state: Dictionary = am.get_state()
	check(am.restore("photo_missing_person"), "복구된다")
	check(person.visible, "사진 속 사람이 돌아온다")
	check(not am.is_active("photo_missing_person"), "복구 후에는 발동 상태가 아니다")
	check(not am.restore("photo_missing_person"), "이미 복구된 것은 다시 복구하지 않는다")
	check(not am.activate("no_such_anomaly"), "없는 이상현상은 무시한다")
	am.load_state(state)
	check(am.is_active("photo_missing_person"), "불러오면 발동 상태가 돌아온다")
	check(am.restore("photo_missing_person") and person.visible, "불러온 상태에서도 원래대로 복구된다")
	am.load_state({"active": ["no_such_anomaly"]})
	check(not am.is_active("no_such_anomaly"), "저장 파일의 모르는 id는 버린다")
	house.queue_free()
	await process_frame
