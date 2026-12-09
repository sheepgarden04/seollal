# 3일차 밤 사건 진행을 관리한다.
# 기준: 노션 「구현: 3일차 밤 첫 구현 단위」 v0.3 + GPT 「3일차 최소 안전 패치」 v0.1·v0.2
# - 바로 다음 상태로만 이동한다 (명시적 전이표)
# - 상태가 바뀌면 이전 상태의 대기·연출은 토큰으로 무효화된다
# - 보고 선택, 인터폰 응답, 일지 열람 횟수는 GameProgress에 저장한다 (없어도 진행은 된다)
extends Node

enum State { SHIFT_START, INTRO_TASK, RACK_INSPECTED, WARNING_DISAPPEARED, LOG_CONTRADICTION_FOUND, INTERCOM_RINGING, REPORT_CHOSEN, END }

signal state_changed(new_state: int)
signal report_choices_requested(choices: PackedStringArray)
signal document_requested(title: String, bbcode: String)
signal subtitle_requested(text: String, seconds: float)
signal fade_requested(to_black: bool, seconds: float)
signal night_finished

@export var terminal_label: Label3D
@export var clock_label: Label3D
@export var server_ambience: AudioStreamPlayer3D
@export var warning_sound: AudioStreamPlayer3D
@export var terminal_beep: AudioStreamPlayer3D
@export var intercom_ring: AudioStreamPlayer3D
@export var corridor_light: Light3D
@export var debug_enabled := OS.is_debug_build()   # 출시(릴리스) 빌드에서는 자동으로 꺼진다

const DAY := 3
const NUDGE_FIRST := 60.0
const NUDGE_REPEAT := 10.0
const INTERCOM_SECONDS := 20.0
const CONTRADICTION_TO_INTERCOM := 8.0
const REPORT_TO_END := 3.0
const END_TO_FADE := 4.0
const FADE_SECONDS := 3.0

const NEXT := {
	State.SHIFT_START: State.INTRO_TASK,
	State.INTRO_TASK: State.RACK_INSPECTED,
	State.RACK_INSPECTED: State.WARNING_DISAPPEARED,
	State.WARNING_DISAPPEARED: State.LOG_CONTRADICTION_FOUND,
	State.LOG_CONTRADICTION_FOUND: State.INTERCOM_RINGING,
	State.INTERCOM_RINGING: State.REPORT_CHOSEN,
	State.REPORT_CHOSEN: State.END,
}

# 상태별 벽시계 (03:47은 4일차 덮어쓰기 연출의 '작성 시각'과 맞춘다)
const CLOCK := {
	State.SHIFT_START: "03:05",
	State.INTRO_TASK: "03:12",
	State.RACK_INSPECTED: "03:16",
	State.WARNING_DISAPPEARED: "03:19",
	State.LOG_CONTRADICTION_FOUND: "03:26",
	State.INTERCOM_RINGING: "03:31",
	State.REPORT_CHOSEN: "03:47",
	State.END: "03:52",
}

# ---------- 임시 문안 (노션 「3일차 밤 연출·서사 시트」) ----------
const LOG_TASK := "[03:12] 점검 요청 — B-12 상태 확인"
const LOG_WARNING := "[03:12] 온도 경고 — B-12"
const LOG_B13 := "[03:26] 점검 완료 — B-13 / 처리자: 신입"
const LOG_NEXT_STEP := "퇴근 전 인수인계 일지를 작성하세요."
const LOG_FINAL := "점검 요청 — B-13 상태 확인"
const REPORT_CHOICES := ["이상 없음.", "B-13 점검 기록 있음. 나는 처리하지 않았음."]

const RULES_TITLE := "근무 수칙 (B동 야간)"
const RULES_TEXT := """1. 출근하면 인수인계 일지를 먼저 읽을 것.
2. 온도 경고는 단말기에서만 확인할 것. 서버실에서 경고음이 들려도 따라가지 말 것.
3. 목록에 없는 랙 번호의 점검 요청은 무시할 것.
4. 새벽 3시 이후 인터폰이 울리면 받지 말 것.
5. 사원증은 출입할 때 한 번만 찍을 것.
6. 퇴근 전 일지에는 사실만 적을 것.



[color=#7a2a2a][i]인터폰이 세 번 이상 울리면 반드시 받을 것.[/i][/color]"""

const LOG_TITLE := "인수인계 일지"
const LOG_TEXT := """[2일차 / 신입]
이상 없음.

[2일차]
- B-12 팬 소리 큼. 이상 없음.
- 인터폰 점검 요청함. 아직 안 옴.
- B열 랙 개수 한 번 세어볼 것."""
const LOG_WRITE_PROMPT := "\n\n[3일차 / 신입]\n[color=#888888](오늘 밤 기록을 고른다)[/color]"

var state: State = State.SHIFT_START
var read_log := false
var read_rules := false
var intercom_done := false
var intercom_answered := false
var report_choice := -1

var _ringing := false
var _pending_token := 0
var _nudge_timer: Timer
var _intercom_timer: Timer


func _ready() -> void:
	_nudge_timer = _make_timer(NUDGE_FIRST, _on_nudge_timeout)
	_intercom_timer = _make_timer(INTERCOM_SECONDS, _on_intercom_timeout)
	if intercom_ring:
		intercom_ring.finished.connect(_on_ring_finished)
	_enter_state(state)


func _make_timer(seconds: float, callback: Callable) -> Timer:
	var t := Timer.new()
	t.wait_time = seconds
	t.one_shot = true
	t.timeout.connect(callback)
	add_child(t)
	return t


# ---------- 다른 스크립트가 호출 ----------

func on_interact(id: String) -> void:
	match id:
		"handover_log":
			_open_log()
		"rules":
			document_requested.emit(RULES_TITLE, RULES_TEXT)
			if state == State.SHIFT_START:
				read_rules = true
				_try_start_task()
		"rack_b12":
			if state == State.INTRO_TASK:
				_advance(State.RACK_INSPECTED)
		"terminal":
			if state == State.WARNING_DISAPPEARED:
				_advance(State.LOG_CONTRADICTION_FOUND)
		"intercom":
			if state == State.INTERCOM_RINGING and _ringing:
				intercom_answered = true
				_finish_intercom()
				# 받아도 아무 일도 일어나지 않는 버전 (어느 쪽이 더 무서운지는 플레이테스트로 정한다)
				subtitle_requested.emit("……", 3.0)


func on_zone_entered(zone_id: String) -> void:
	if state == State.RACK_INSPECTED and zone_id == "desk":
		_advance(State.WARNING_DISAPPEARED)


func choose_report(index: int) -> void:
	if report_choice != -1:
		return
	if index < 0 or index >= REPORT_CHOICES.size():
		return
	if state != State.INTERCOM_RINGING or not intercom_done:
		return
	report_choice = index
	_progress_call("set_report_choice", [DAY, index])
	_advance(State.REPORT_CHOSEN)


func can_choose_report() -> bool:
	return state == State.INTERCOM_RINGING and intercom_done and report_choice == -1


# ---------- 내부 ----------

func _open_log() -> void:
	_progress_call("increment_log_open_count", [DAY])
	if can_choose_report():
		document_requested.emit(LOG_TITLE, LOG_TEXT + LOG_WRITE_PROMPT)
		report_choices_requested.emit(PackedStringArray(REPORT_CHOICES))
		return
	document_requested.emit(LOG_TITLE, LOG_TEXT)
	if state == State.SHIFT_START:
		read_log = true
		_try_start_task()


func _try_start_task() -> void:
	if read_log and read_rules:
		_advance(State.INTRO_TASK)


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
		State.INTRO_TASK:
			_set_terminal(LOG_TASK)
			_play(terminal_beep)
		State.RACK_INSPECTED:
			_set_terminal(LOG_TASK + "\n" + LOG_WARNING)
			_play(warning_sound)
		State.WARNING_DISAPPEARED:
			_set_terminal(LOG_TASK)
			_nudge_timer.start(NUDGE_FIRST)
		State.LOG_CONTRADICTION_FOUND:
			_nudge_timer.stop()
			_set_terminal(LOG_TASK + "\n" + LOG_B13)
			_flicker_corridor(token)
			_pause_ambience(2.0)
			_wait_then_advance(CONTRADICTION_TO_INTERCOM, State.LOG_CONTRADICTION_FOUND, State.INTERCOM_RINGING, token)
		State.INTERCOM_RINGING:
			if server_ambience:
				server_ambience.stream_paused = true
			_ringing = true
			_play(intercom_ring)
			_intercom_timer.start(INTERCOM_SECONDS)
		State.REPORT_CHOSEN:
			_wait_then_advance(REPORT_TO_END, State.REPORT_CHOSEN, State.END, token)
		State.END:
			_set_terminal(LOG_FINAL)
			_play(terminal_beep)
			_finish_night(token)


# 일정 시간 뒤 다음 상태로. 그 사이 상태가 바뀌었거나 무효화됐으면 아무것도 하지 않는다.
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
	if state == State.WARNING_DISAPPEARED:
		_play(terminal_beep)
		_nudge_timer.start(NUDGE_REPEAT)


func _on_intercom_timeout() -> void:
	if _ringing:
		_finish_intercom()


func _on_ring_finished() -> void:
	# 벨소리 파일이 반복 설정이 아니어도 울리는 동안 계속 다시 튼다
	if _ringing and intercom_ring:
		intercom_ring.play()


func _finish_intercom() -> void:
	_ringing = false
	_intercom_timer.stop()
	if intercom_ring:
		intercom_ring.stop()
	if server_ambience:
		server_ambience.stream_paused = false
	intercom_done = true
	_progress_call("set_intercom_answered", [DAY, intercom_answered])
	_set_terminal(LOG_TASK + "\n" + LOG_B13 + "\n" + LOG_NEXT_STEP)
	_play(terminal_beep)


func _flicker_corridor(token: int) -> void:
	if corridor_light == null:
		return
	var original_visible := corridor_light.visible
	for i in 6:
		if token != _pending_token or not is_inside_tree():
			corridor_light.visible = original_visible
			return
		corridor_light.visible = not corridor_light.visible
		await get_tree().create_timer(0.07).timeout
	corridor_light.visible = original_visible


func _pause_ambience(seconds: float) -> void:
	if server_ambience == null:
		return
	server_ambience.stream_paused = true
	await get_tree().create_timer(seconds).timeout
	if not is_inside_tree():
		return
	# 그 사이 인터폰이 울리기 시작했다면 팬 소리를 계속 멈춰 둔다 (인터폰이 끝날 때 다시 켠다)
	if state != State.INTERCOM_RINGING:
		server_ambience.stream_paused = false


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
			_advance(State.INTRO_TASK)
		State.INTRO_TASK:
			_advance(State.RACK_INSPECTED)
		State.RACK_INSPECTED:
			_advance(State.WARNING_DISAPPEARED)
		State.WARNING_DISAPPEARED:
			_advance(State.LOG_CONTRADICTION_FOUND)
		State.LOG_CONTRADICTION_FOUND:
			_advance(State.INTERCOM_RINGING)
		State.INTERCOM_RINGING:
			# 인터폰만 끝낸다. 보고 선택은 자동으로 확정하지 않는다.
			if _ringing:
				_finish_intercom()
		State.REPORT_CHOSEN:
			_advance(State.END)
		State.END:
			pass
