# 자동 로드 이름: GameProgress
# 플래그·일차·수첩을 저장한다.
# 기준: 노션 「구현 초안 — 수첩 화면과 GameProgress」 + 「GameProgress 저장 설계 보완 v0.2」의 안전 원칙
# - 저장은 하루가 끝날 때만 한다 (장면 중간 저장 없음)
# - 임시 파일에 먼저 쓰고 교체한다
# - 손상되거나 버전이 다른 저장 파일은 자동으로 덮어쓰지 않는다. 플레이어가 새로 시작을 고를 때만
#   기존 파일을 .bak 으로 옮기고 새로 시작한다
# - 검증을 통과한 데이터만 메모리에 반영한다
extends Node

signal save_failed(reason: String)

enum LoadResult { NO_FILE, LOADED, BLOCKED }

const SAVE_VERSION := 1
const DEFAULT_SAVE_PATH := "user://save.json"
const LAST_DAY := 4   # 1~3일차 + 마지막 밤

var save_path := DEFAULT_SAVE_PATH
var day := 1
var flags: Dictionary = {}
var save_blocked := false
var last_load_result: LoadResult = LoadResult.NO_FILE


func _ready() -> void:
	reload()


func reload() -> LoadResult:
	_reset_memory()
	save_blocked = false
	if not FileAccess.file_exists(save_path):
		last_load_result = LoadResult.NO_FILE
	elif load_game():
		last_load_result = LoadResult.LOADED
	else:
		save_blocked = true
		last_load_result = LoadResult.BLOCKED
		push_warning("GameProgress: 저장 파일이 손상됐거나 지원하지 않는 버전입니다. 새로 시작하기 전까지 저장하지 않습니다.")
	return last_load_result


# 시작 화면에서 플레이어가 새로 시작을 고른 경우에만 호출한다
func start_new_run() -> bool:
	if save_blocked and FileAccess.file_exists(save_path):
		var err := DirAccess.rename_absolute(_abs(save_path), _abs(save_path + ".bak"))
		if err != OK:
			push_warning("GameProgress: 손상된 저장 파일을 백업하지 못했습니다 (%s)." % error_string(err))
			return false
	_reset_memory()
	save_blocked = false
	last_load_result = LoadResult.NO_FILE
	return true


# ---------- 플래그 ----------

func set_flag(key: String, value: Variant) -> void:
	if not _valid_flag_value(value):
		push_warning("GameProgress: 플래그 '%s'에 저장할 수 없는 값" % key)
		return
	flags[key] = value


func get_flag(key: String, default_value: Variant = false) -> Variant:
	return flags.get(key, default_value)


func add_count(key: String, amount: int = 1) -> int:
	var value := int(flags.get(key, 0)) + amount
	flags[key] = value
	return value


# ---------- 결말 판정 (노션 「결말 판정 로직 (제안)」) ----------
# 마지막 밤이 시작될 때 한 번만 계산한다.

# 할아버지 경고를 따른 횟수 (당집 확인은 해피 조건에 따로 들어가므로 세지 않는다)
#   「그 애를 혼자 재우면 안 되는데」 → 1일차 밤 친구와 같은 방(stayed_with_friend, 지금은 늘 그렇다)
#   「방울 소리 나면 따라가 봐야지」 → followed_bell
#   (빈집 쪽을 보고 서 있는 할아버지) → entered_empty_house
func grandpa_warnings_followed() -> int:
	var n := 0
	for key in ["stayed_with_friend", "followed_bell", "entered_empty_house"]:
		if get_flag(key, false) == true:
			n += 1
	return n


func decide_ending() -> String:
	var trusted: bool = get_flag("trusted_ajussi", false) == true
	if get_flag("reported_ajussi", false) == true:
		return "madness"   # 아저씨를 알린 것은 확실한 배신이라 해피를 닫는다
	if trusted and get_flag("found_ritual_site", false) == true and grandpa_warnings_followed() >= 2:
		return "rescue"
	if trusted and get_flag("gave_evidence_to_ajussi", false) == true:
		return "revenge"
	return "madness"


# ---------- 하루 끝 ----------

# 하루가 끝날 때만 저장한다
func end_day(finished_day: int) -> bool:
	day = clampi(finished_day + 1, 1, LAST_DAY)
	return save_game()


# ---------- 저장 / 불러오기 ----------

func to_dict() -> Dictionary:
	return {
		"version": SAVE_VERSION,
		"day": day,
		"flags": flags.duplicate(true),
		"notebook": _notebook_entries(),
	}


func save_game() -> bool:
	if save_blocked:
		save_failed.emit("blocked")
		return false
	var tmp_path := save_path + ".tmp"
	var file := FileAccess.open(tmp_path, FileAccess.WRITE)
	if file == null:
		var reason := error_string(FileAccess.get_open_error())
		push_warning("GameProgress: 저장 실패 (%s)" % reason)
		save_failed.emit(reason)
		return false
	file.store_string(JSON.stringify(to_dict(), "\t"))
	file.close()
	# 대상 파일이 있어도 교체된다 (Windows는 MoveFileEx REPLACE_EXISTING, 그 밖은 rename)
	var err := DirAccess.rename_absolute(_abs(tmp_path), _abs(save_path))
	if err != OK:
		push_warning("GameProgress: 저장 파일 교체 실패 (%s)" % error_string(err))
		save_failed.emit(error_string(err))
		return false
	return true


func load_game() -> bool:
	var file := FileAccess.open(save_path, FileAccess.READ)
	if file == null:
		return false
	var text := file.get_as_text()
	file.close()
	var parser := JSON.new()
	if parser.parse(text) != OK:
		return false
	var data: Variant = normalize_save(parser.data)
	if data == null:
		return false
	day = data["day"]
	flags = data["flags"]
	var notebook := get_node_or_null("/root/Notebook")
	if notebook:
		notebook.restore(data["notebook"])
	return true


# 검증을 통과하면 정리된 새 Dictionary를, 실패하면 null을 돌려준다.
# JSON은 숫자를 모두 float으로 읽으므로 1.0은 정수 1로 받아들이고 1.5는 정수 자리에서 거부한다.
func normalize_save(candidate: Variant) -> Variant:
	if typeof(candidate) != TYPE_DICTIONARY:
		return null
	var src: Dictionary = candidate

	var version: Variant = _as_int(src.get("version"))
	if version == null or version != SAVE_VERSION:
		return null
	var saved_day: Variant = _as_int(src.get("day"))
	if saved_day == null or saved_day < 1 or saved_day > LAST_DAY:
		return null

	if typeof(src.get("flags")) != TYPE_DICTIONARY:
		return null
	var clean_flags := {}
	for key in src["flags"]:
		var value: Variant = src["flags"][key]
		if typeof(key) != TYPE_STRING or not _valid_flag_value(value):
			return null
		var as_int: Variant = _as_int(value)
		clean_flags[key] = as_int if typeof(value) == TYPE_FLOAT and as_int != null else value

	if typeof(src.get("notebook")) != TYPE_ARRAY:
		return null
	var clean_entries: Array = []
	var seen := {}
	for e in src["notebook"]:
		if typeof(e) != TYPE_DICTIONARY:
			return null
		for key in ["id", "kind", "text", "source", "when"]:
			if typeof(e.get(key)) != TYPE_STRING:
				return null
		if e["kind"] not in ["규칙", "들은 말", "본 것"] or seen.has(e["id"]):
			return null
		var conflicts: Variant = e.get("conflicts_with", [])
		if typeof(conflicts) != TYPE_ARRAY:
			return null
		for c in conflicts:
			if typeof(c) != TYPE_STRING:
				return null
		var doubted: Variant = e.get("doubted", false)
		if typeof(doubted) != TYPE_BOOL:
			return null
		seen[e["id"]] = true
		clean_entries.append({
			"id": e["id"], "kind": e["kind"], "text": e["text"], "source": e["source"],
			"when": e["when"], "conflicts_with": conflicts.duplicate(), "doubted": doubted,
		})

	return { "version": version, "day": saved_day, "flags": clean_flags, "notebook": clean_entries }


func _reset_memory() -> void:
	day = 1
	flags = {}
	var notebook := get_node_or_null("/root/Notebook")
	if notebook:
		notebook.clear()


func _notebook_entries() -> Array:
	var notebook := get_node_or_null("/root/Notebook")
	return notebook.entries.duplicate(true) if notebook else []


func _valid_flag_value(value: Variant) -> bool:
	match typeof(value):
		TYPE_BOOL, TYPE_INT, TYPE_STRING:
			return true
		TYPE_FLOAT:
			return is_finite(value)
	return false


func _as_int(value: Variant) -> Variant:
	if typeof(value) == TYPE_INT:
		return value
	if typeof(value) == TYPE_FLOAT and is_finite(value) and value == floorf(value):
		return int(value)
	return null


func _abs(path: String) -> String:
	return ProjectSettings.globalize_path(path)
