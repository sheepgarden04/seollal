# 4일차 밤 사건 진행을 관리한다. 3일차 컨트롤러와 별도 스크립트이고, 맵과 상호작용 ID 규약만 공유한다.
# 기준: 노션 「4일차 컨트롤러 설계 확정 후보 v0.1」, 「4일차 밤 연출·서사 시트」
# - 핵심: 내가 쓴 기록이 고쳐져 있다
# - SECOND_READ는 상태가 아니라 일지를 두 번째로 열 때 한 번만 실행되는 연출이다
extends Node

enum State { SHIFT_START, RULES_READ, INTRO_TASK, RACK_CHOICE, LOG_UPDATED, REPORT_CHOSEN, END }

signal state_changed(new_state: int)
signal report_choices_requested(choices: PackedStringArray)
signal document_requested(title: String, bbcode: String)
signal document_updated(bbcode: String)
signal subtitle_requested(text: String, seconds: float)
signal fade_requested(to_black: bool, seconds: float)
signal night_finished

@export var terminal_label: Label3D
@export var clock_label: Label3D
@export var server_ambience: AudioStreamPlayer3D
@export var terminal_beep: AudioStreamPlayer3D
@export var corridor_light: Light3D
@export var debug_enabled := OS.is_debug_build()

const DAY := 4
const OVERWRITE_SECONDS := 1.5
const RULES_TO_TASK := 1.5
const NUDGE_FIRST := 60.0
const NUDGE_REPEAT := 10.0
const REPORT_TO_END := 3.0
const END_TO_FADE := 4.0
const FADE_SECONDS := 3.0
const AMBIENCE_QUIETER_DB := -4.0   # 서버실 팬 소리가 어제보다 조금 작다

const NEXT := {
	State.SHIFT_START: State.RULES_READ,
	State.RULES_READ: State.INTRO_TASK,
	State.INTRO_TASK: State.RACK_CHOICE,
	State.RACK_CHOICE: State.LOG_UPDATED,
	State.LOG_UPDATED: State.REPORT_CHOSEN,
	State.REPORT_CHOSEN: State.END,
}

const CLOCK := {
	State.SHIFT_START: "03:02",
	State.RULES_READ: "03:05",
	State.INTRO_TASK: "03:09",
	State.RACK_CHOICE: "03:15",
	State.LOG_UPDATED: "03:31",
	State.REPORT_CHOSEN: "03:44",
	State.END: "03:50",
}

# ---------- 임시 문안 (노션 「4일차 밤 연출·서사 시트」) ----------
const LOG_TASK := "[03:09] 점검 요청 — B-13 상태 확인"
const LOG_DONE := "[03:26] 점검 완료 — B-13 / 처리자: 신입"
const LOG_NEXT_STEP := "퇴근 전 인수인계 일지를 작성하세요."
const LOG_FINAL := "내일 근무표 — 야간: 신입 / 신입"
const REPORT_CHOICES := ["이상 없음.", "B-13 점검 기록 있음. 나는 처리하지 않았음."]

const RULES_TITLE := "근무 수칙 (B동 야간)"
const RULES_TEXT := """1. 출근하면 인수인계 일지를 먼저 읽을 것.
2. 온도 경고는 단말기에서만 확인할 것. 서버실에서 경고음이 들려도 따라가지 말 것.
3. B-13 점검 요청은 반드시 완료할 것.
4. 새벽 3시 이후 인터폰이 울리면 받지 말 것.
5. 사원증은 출입할 때 한 번만 찍을 것.
6. 퇴근 전 일지에는 사실만 적을 것.
7. 근무 중 인수인계 일지를 두 번 읽지 말 것."""

const LOG_TITLE := "인수인계 일지"
const MEMO_FIRST := "B열 랙 개수 한 번 세어볼 것."
const MEMO_SECOND := "B열 랙 개수는 세지 말 것."
const DAY3_TRUTH := "B-13 점검 기록 있음. 나는 처리하지 않았음."
const DAY3_CLEAN := "이상 없음."
const CLUE_PERFORMED := "\n\n[4일차]\n- B-13 상태: "
const CLUE_IGNORED := "\n\n[4일차]\n- [03:58] B-13 점검 완료."
const LOG_WRITE_PROMPT := "\n\n[4일차 / 신입]\n[color=#888888](오늘 밤 기록을 고른다)[/color]"

var state: State = State.SHIFT_START
var read_log := false
var read_rules := false
var b13_action := "undecided"
var report_choice := -1
var second_read_done := false

var _log_open_count := 0
var _overwrite_shown := false
var _pending_token := 0
var _fan_pause_on_close := false
var _nudge_timer: Timer


func _ready() -> void:
	_nudge_timer = Timer.new()
	_nudge_timer.one_shot = true
	_nudge_timer.timeout.connect(_on_nudge_timeout)
	add_child(_nudge_timer)
	# 어제 깜빡이던 복도 등은 처음부터 꺼져 있다
	if corridor_light:
		corridor_light.visible = false
	if server_ambience:
		server_ambience.volume_db += AMBIENCE_QUIETER_DB
	_enter_state(state)


# ---------- 다른 스크립트가 호출 ----------

func on_interact(id: String) -> void:
	match id:
		"handover_log":
			_open_log()
		"rules":
			document_requested.emit(RULES_TITLE, RULES_TEXT)
			if state == State.SHIFT_START:
				read_rules = true
				_try_rules_read()
		"rack_b13":
			if state == State.RACK_CHOICE and b13_action == "undecided":
				_decide_b13("performed")
				subtitle_requested.emit("라벨이 없다.", 2.5)
		"terminal":
			if state == State.RACK_CHOICE and b13_action != "undecided":
				_advance(State.LOG_UPDATED)


func on_zone_entered(zone_id: String) -> void:
	if state == State.INTRO_TASK and zone_id == "server_room":
		_advance(State.RACK_CHOICE)
	elif state == State.RACK_CHOICE and zone_id == "desk" and b13_action == "undecided":
		# 라벨 없는 랙을 조사하지 않고 돌아왔다
		_decide_b13("ignored")


# 일지·수칙 화면을 닫았을 때 UI가 호출한다
func on_document_closed() -> void:
	if _fan_pause_on_close:
		_fan_pause_on_close = false
		_pause_ambience(1.0)


func choose_report(index: int) -> void:
	if report_choice != -1:
		return
	if index < 0 or index >= REPORT_CHOICES.size():
		return
	if state != State.LOG_UPDATED:
		return
	report_choice = index
	_progress_call("set_report_choice", [DAY, index])
	_advance(State.REPORT_CHOSEN)


func can_choose_report() -> bool:
	return state == State.LOG_UPDATED and report_choice == -1


# 3일차 선택에 맞춘 덮어쓰기 전 / 후 문장
func day3_entry_before() -> String:
	if _day3_choice() == 1:
		return "[03:47] " + DAY3_TRUTH
	return "[03:47] " + DAY3_CLEAN


func day3_entry_after() -> String:
	if _day3_choice() == 1:
		# 같은 글꼴로 적힌 "이상 없음."이 곧 '내 필체'다
		return "[s][03:47] " + DAY3_TRUTH + "[/s]\n" + DAY3_CLEAN
	# 선택 0 (또는 기록 없음): 작성 시각이 사건 이전으로 바뀌어 있다
	return "[03:11] " + DAY3_CLEAN


func build_log_text(day3_entry: String) -> String:
	var memo := MEMO_SECOND if second_read_done else MEMO_FIRST
	var text := "[2일차 / 신입]\n이상 없음.\n\n[2일차]\n- B-12 팬 소리 큼. 이상 없음.\n- 인터폰 점검 요청함. 아직 안 옴.\n- %s\n\n[3일차 / 신입]\n%s\n인터폰 점검 완료." % [memo, day3_entry]
	if state == State.LOG_UPDATED or state == State.REPORT_CHOSEN or state == State.END:
		text += CLUE_PERFORMED if b13_action == "performed" else CLUE_IGNORED
	return text


# ---------- 내부 ----------

func _open_log() -> void:
	_log_open_count += 1
	_progress_call("increment_log_open_count", [DAY])
	if _log_open_count >= 2 and not second_read_done:
		# 수칙 7번 위반. 바뀌는 순간은 보여주지 않고, 닫을 때 팬 소리가 1초 멈춘다.
		second_read_done = true
		_fan_pause_on_close = true

	if not _overwrite_shown:
		_overwrite_shown = true
		document_requested.emit(LOG_TITLE, build_log_text(day3_entry_before()))
		_show_overwrite()
	elif can_choose_report():
		document_requested.emit(LOG_TITLE, build_log_text(day3_entry_after()) + LOG_WRITE_PROMPT)
		report_choices_requested.emit(PackedStringArray(REPORT_CHOICES))
	else:
		document_requested.emit(LOG_TITLE, build_log_text(day3_entry_after()))

	if state == State.SHIFT_START:
		read_log = true
		_try_rules_read()


# 처음 연 일지에서 어제 쓴 문장을 잠깐 보여 준 뒤 고쳐진 문장으로 바꾼다.
# 수칙을 먼저 읽어 그 사이 상태가 넘어가도 연출은 끝까지 재생한다. 화면을 닫았다면 UI가 무시한다.
func _show_overwrite() -> void:
	await get_tree().create_timer(OVERWRITE_SECONDS).timeout
	if not is_inside_tree():
		return
	document_updated.emit(build_log_text(day3_entry_after()))


func _try_rules_read() -> void:
	if read_log and read_rules:
		_advance(State.RULES_READ)


func _decide_b13(action: String) -> void:
	b13_action = action
	_progress_call("set_day4_b13_action", [action])
	_nudge_timer.start(NUDGE_FIRST)


func _advance(next_state: State) -> void:
	if NEXT.get(state, -1) != next_state:
		return
	state = next_state
	state_changed.emit(state)
	_enter_state(state)


func _enter_state(s: State) -> void:
	_invalidate_pending_steps()
	var token := _pending_token
	if clock_label:
		clock_label.text = CLOCK[s]
	match s:
		State.SHIFT_START:
			_set_terminal("")
		State.RULES_READ:
			_wait_then_advance(RULES_TO_TASK, State.RULES_READ, State.INTRO_TASK, token)
		State.INTRO_TASK:
			_set_terminal(LOG_TASK)
			_play(terminal_beep)
		State.RACK_CHOICE:
			pass
		State.LOG_UPDATED:
			_nudge_timer.stop()
			# 수행했든 무시했든 같은 문구
			_set_terminal(LOG_TASK + "\n" + LOG_DONE + "\n" + LOG_NEXT_STEP)
			_play(terminal_beep)
		State.REPORT_CHOSEN:
			_wait_then_advance(REPORT_TO_END, State.REPORT_CHOSEN, State.END, token)
		State.END:
			_set_terminal(LOG_FINAL)
			_play(terminal_beep)
			# 서버실 팬 소리가 완전히 멈춘다
			if server_ambience:
				server_ambience.stream_paused = true
			_finish_night(token)


func _wait_then_advance(seconds: float, expected: State, next_state: State, token: int) -> void:
	await get_tree().create_timer(seconds).timeout
	if not is_inside_tree() or token != _pending_token or state != expected:
		return
	_advance(next_state)


func _finish_night(token: int) -> void:
	await get_tree().create_timer(END_TO_FADE).timeout
	if not is_inside_tree() or token != _pending_token:
		return
	fade_requested.emit(true, FADE_SECONDS)
	await get_tree().create_timer(FADE_SECONDS).timeout
	if not is_inside_tree() or token != _pending_token:
		return
	night_finished.emit()


func _invalidate_pending_steps() -> void:
	_pending_token += 1


func _on_nudge_timeout() -> void:
	if state == State.RACK_CHOICE and b13_action != "undecided":
		_play(terminal_beep)
		_nudge_timer.start(NUDGE_REPEAT)


func _pause_ambience(seconds: float) -> void:
	if server_ambience == null or server_ambience.stream_paused:
		return
	server_ambience.stream_paused = true
	await get_tree().create_timer(seconds).timeout
	if is_inside_tree() and state != State.END:
		server_ambience.stream_paused = false


func _day3_choice() -> int:
	var progress := get_node_or_null("/root/GameProgress")
	if progress and progress.has_method("get_report_choice"):
		return progress.get_report_choice(3)
	return -1


func _set_terminal(text: String) -> void:
	if terminal_label:
		terminal_label.text = text


func _play(p: AudioStreamPlayer3D) -> void:
	if p and p.stream:
		p.play()


func _progress_call(method: String, args: Array) -> void:
	var progress := get_node_or_null("/root/GameProgress")
	if progress and progress.has_method(method):
		progress.callv(method, args)


# ---------- 디버그 (테스트 전용) ----------

func _unhandled_input(event: InputEvent) -> void:
	if debug_enabled and event.is_action_pressed("debug_next"):
		debug_skip()


func debug_skip() -> void:
	if not debug_enabled:
		return
	match state:
		State.SHIFT_START:
			read_log = true
			read_rules = true
			_overwrite_shown = true
			_advance(State.RULES_READ)
		State.RULES_READ:
			_advance(State.INTRO_TASK)
		State.INTRO_TASK:
			_advance(State.RACK_CHOICE)
		State.RACK_CHOICE:
			if b13_action == "undecided":
				_decide_b13("ignored")
			_advance(State.LOG_UPDATED)
		State.LOG_UPDATED:
			pass   # 보고 선택은 자동으로 확정하지 않는다
		State.REPORT_CHOSEN:
			_advance(State.END)
		State.END:
			pass
