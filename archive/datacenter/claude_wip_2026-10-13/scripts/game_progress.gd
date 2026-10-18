# 밤을 넘어 기억해야 하는 진행 상황을 저장한다. Autoload 이름: GameProgress
# 기준 문서: 노션 「GameProgress 저장 설계 보완 v0.2」, 「P0 저장 계약 정적 감사」
# - 일차별 맵 키는 문자열 "1"~"5"
# - 보고 미선택은 키 생략, 선택하면 0 또는 1만 허용
# - day4_b13_action은 "undecided" / "performed" / "ignored"
# - 손상되거나 버전이 다른 저장 파일은 자동으로 덮어쓰지 않는다 (명시적 새 게임 전까지 저장 중단)
extends Node

signal save_failed(reason: String)

enum LoadResult { NO_FILE, LOADED, BLOCKED }

const SAVE_VERSION := 1
const DEFAULT_SAVE_PATH := "user://game_progress.json"
const FIRST_DAY := 3   # 프로토타입은 3일차 밤부터 시작한다
const B13_ACTIONS := ["undecided", "performed", "ignored"]
const DAY_MAPS := [
	"report_choice_by_day",
	"intercom_answered_by_day",
	"log_open_count_by_day",
	"anomaly_ids_by_day",
	"recorded_anomaly_ids_by_day",
]

var save_path := DEFAULT_SAVE_PATH
var data: Dictionary = {}
var save_blocked := false
var last_load_result: LoadResult = LoadResult.NO_FILE


func _ready() -> void:
	reload()


# 저장 파일을 다시 읽는다. 파일이 없으면 새 데이터를 메모리에만 만든다.
func reload() -> LoadResult:
	data = default_data()
	save_blocked = false
	if not FileAccess.file_exists(save_path):
		last_load_result = LoadResult.NO_FILE
		return last_load_result
	if load_progress():
		last_load_result = LoadResult.LOADED
	else:
		save_blocked = true
		last_load_result = LoadResult.BLOCKED
		push_warning("GameProgress: 저장 파일이 손상됐거나 지원하지 않는 버전입니다. 새 게임을 고르기 전까지 저장하지 않습니다.")
	return last_load_result


func default_data() -> Dictionary:
	return {
		"version": SAVE_VERSION,
		"current_day": FIRST_DAY,
		"report_choice_by_day": {},
		"intercom_answered_by_day": {},
		"log_open_count_by_day": {},
		"anomaly_ids_by_day": {},
		"recorded_anomaly_ids_by_day": {},
		"day4_b13_action": "undecided",
	}


# 시작 화면에서 플레이어가 새 게임을 고른 경우에만 호출한다.
# 손상된 저장 파일이 있으면 지우지 않고 .bak 으로 옮겨 둔다.
func start_new_run() -> bool:
	if save_blocked and FileAccess.file_exists(save_path):
		var backup := save_path + ".bak"
		var err := DirAccess.rename_absolute(_abs(save_path), _abs(backup))
		if err != OK:
			push_warning("GameProgress: 손상된 저장 파일을 백업하지 못했습니다 (%s)." % error_string(err))
			return false
	data = default_data()
	save_blocked = false
	last_load_result = LoadResult.NO_FILE
	return save_progress()


func has_resumable_run() -> bool:
	return last_load_result == LoadResult.LOADED


# ---------- 읽기 ----------

func get_current_day() -> int:
	return int(data["current_day"])


# 아직 고르지 않았으면 -1
func get_report_choice(day: int) -> int:
	return int(data["report_choice_by_day"].get(str(day), -1))


func get_intercom_answered(day: int) -> bool:
	return bool(data["intercom_answered_by_day"].get(str(day), false))


func get_log_open_count(day: int) -> int:
	return int(data["log_open_count_by_day"].get(str(day), 0))


func get_day4_b13_action() -> String:
	return data["day4_b13_action"]


func get_anomaly_ids(day: int) -> Array:
	return data["anomaly_ids_by_day"].get(str(day), []).duplicate()


func get_recorded_anomaly_ids(day: int) -> Array:
	return data["recorded_anomaly_ids_by_day"].get(str(day), []).duplicate()


# ---------- 쓰기 (확정되는 순간마다 저장) ----------

func set_current_day(day: int) -> bool:
	if day < 1 or day > 5:
		return false
	data["current_day"] = day
	return save_progress()


func set_report_choice(day: int, choice: int) -> bool:
	if not _valid_day(day) or (choice != 0 and choice != 1):
		return false
	data["report_choice_by_day"][str(day)] = choice
	return save_progress()


func set_intercom_answered(day: int, answered: bool) -> bool:
	if not _valid_day(day):
		return false
	data["intercom_answered_by_day"][str(day)] = answered
	return save_progress()


func increment_log_open_count(day: int) -> int:
	if not _valid_day(day):
		return 0
	var count := get_log_open_count(day) + 1
	data["log_open_count_by_day"][str(day)] = count
	save_progress()
	return count


func set_day4_b13_action(action: String) -> bool:
	if action not in B13_ACTIONS:
		return false
	data["day4_b13_action"] = action
	return save_progress()


func set_anomaly_ids(day: int, ids: Array) -> bool:
	if not _valid_day(day):
		return false
	var unique: Array = []
	for id in ids:
		if typeof(id) == TYPE_STRING and not unique.has(id):
			unique.append(id)
	data["anomaly_ids_by_day"][str(day)] = unique
	return save_progress()


func record_anomaly(day: int, anomaly_id: String) -> bool:
	if not _valid_day(day):
		return false
	var key := str(day)
	var recorded: Array = data["recorded_anomaly_ids_by_day"].get(key, [])
	if recorded.has(anomaly_id):
		return true
	recorded.append(anomaly_id)
	data["recorded_anomaly_ids_by_day"][key] = recorded
	return save_progress()


# ---------- 저장 / 불러오기 ----------

func save_progress() -> bool:
	if save_blocked:
		save_failed.emit("blocked")
		return false
	data["version"] = SAVE_VERSION
	# 임시 파일에 먼저 쓰고 성공하면 교체한다. 쓰는 도중 앱이 꺼져도 기존 파일이 남는다.
	var tmp_path := save_path + ".tmp"
	var file := FileAccess.open(tmp_path, FileAccess.WRITE)
	if file == null:
		var reason := error_string(FileAccess.get_open_error())
		push_warning("GameProgress: 저장 실패 (%s)" % reason)
		save_failed.emit(reason)
		return false
	file.store_string(JSON.stringify(data, "\t"))
	file.close()
	var err := DirAccess.rename_absolute(_abs(tmp_path), _abs(save_path))
	if err != OK:
		push_warning("GameProgress: 저장 파일 교체 실패 (%s)" % error_string(err))
		save_failed.emit(error_string(err))
		return false
	return true


# 성공하면 data를 교체한다. 실패하면 data와 파일을 건드리지 않는다.
func load_progress() -> bool:
	var file := FileAccess.open(save_path, FileAccess.READ)
	if file == null:
		return false
	var text := file.get_as_text()
	file.close()
	var parser := JSON.new()
	if parser.parse(text) != OK:
		return false
	var normalized: Variant = normalize_save(parser.data)
	if normalized == null:
		return false
	data = normalized
	return true


# 검증을 통과하면 정수 필드를 int로 바꾼 새 Dictionary를, 실패하면 null을 돌려준다.
# JSON은 숫자를 모두 float으로 읽기 때문에 1.0은 1로 받아들이고 1.5는 거부한다.
func normalize_save(candidate: Variant) -> Variant:
	if typeof(candidate) != TYPE_DICTIONARY:
		return null
	var src: Dictionary = candidate
	var out := {}

	var version: Variant = _as_int(src.get("version"))
	if version == null or version != SAVE_VERSION:
		return null
	out["version"] = version

	var day: Variant = _as_int(src.get("current_day"))
	if day == null or day < 1 or day > 5:
		return null
	out["current_day"] = day

	for map_key in DAY_MAPS:
		if typeof(src.get(map_key)) != TYPE_DICTIONARY:
			return null

	var reports := {}
	for key in src["report_choice_by_day"]:
		var choice: Variant = _as_int(src["report_choice_by_day"][key])
		if not _valid_day_key(key) or choice == null or (choice != 0 and choice != 1):
			return null
		reports[key] = choice
	out["report_choice_by_day"] = reports

	var intercom := {}
	for key in src["intercom_answered_by_day"]:
		var answered: Variant = src["intercom_answered_by_day"][key]
		if not _valid_day_key(key) or typeof(answered) != TYPE_BOOL:
			return null
		intercom[key] = answered
	out["intercom_answered_by_day"] = intercom

	var counts := {}
	for key in src["log_open_count_by_day"]:
		var count: Variant = _as_int(src["log_open_count_by_day"][key])
		if not _valid_day_key(key) or count == null or count < 0:
			return null
		counts[key] = count
	out["log_open_count_by_day"] = counts

	for map_key in ["anomaly_ids_by_day", "recorded_anomaly_ids_by_day"]:
		var ids_by_day := {}
		for key in src[map_key]:
			var ids: Variant = src[map_key][key]
			if not _valid_day_key(key) or typeof(ids) != TYPE_ARRAY:
				return null
			var unique: Array = []
			for id in ids:
				if typeof(id) != TYPE_STRING:
					return null
				if not unique.has(id):
					unique.append(id)
			ids_by_day[key] = unique
		out[map_key] = ids_by_day

	var action: Variant = src.get("day4_b13_action")
	if typeof(action) != TYPE_STRING or action not in B13_ACTIONS:
		return null
	out["day4_b13_action"] = action
	return out


func _as_int(value: Variant) -> Variant:
	if typeof(value) == TYPE_INT:
		return value
	if typeof(value) == TYPE_FLOAT and is_finite(value) and value == floorf(value):
		return int(value)
	return null


func _valid_day(day: int) -> bool:
	return day >= 1 and day <= 5


func _valid_day_key(key: Variant) -> bool:
	if typeof(key) != TYPE_STRING:
		return false
	return key in ["1", "2", "3", "4", "5"]


func _abs(path: String) -> String:
	return ProjectSettings.globalize_path(path)
