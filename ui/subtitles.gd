# 화면 아래 자막. 모든 대사는 자막으로 나온다 (목소리 녹음은 나중에).
# (노션 「구현 초안 — 1일차 저녁」 subtitles.gd)
class_name Subtitles
extends Label

signal finished   # 줄을 모두 보여 주고 비었을 때

const BASE_SECONDS := 1.6
const SECONDS_PER_CHAR := 0.06

var _queue: Array[String] = []
var _busy := false


func _ready() -> void:
	text = ""
	visible = false


# speaker가 빈 문자열이면 이름 없이 보여 준다 (혼잣말·내레이션)
func say(speaker: String, line: String) -> void:
	_queue.append(speaker + ": " + line if speaker != "" else line)
	if not _busy:
		_show_next()


func is_busy() -> bool:
	return _busy


func clear_queue() -> void:
	_queue.clear()


static func duration_for(line: String) -> float:
	return BASE_SECONDS + line.length() * SECONDS_PER_CHAR


func _show_next() -> void:
	if _queue.is_empty():
		_busy = false
		text = ""
		visible = false   # 빈 자막의 배경 띠가 남지 않게
		finished.emit()
		return
	_busy = true
	var line: String = _queue.pop_front()
	text = line
	visible = true
	await get_tree().create_timer(duration_for(line), false).timeout
	_show_next()
