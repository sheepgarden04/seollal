# 마을의 먼 소리. House/Audio 아래에 둔다. 🟡 (일상인데 뭔가 이상한 분위기)
# 멀리서 개가 짖는다. 가끔은 짖다가 뚝 그친다 — 무엇이 개를 조용하게 했는지는 말하지 않는다.
extends Node

@export var min_gap := 25.0
@export var max_gap := 55.0

var _next := 12.0


func _process(delta: float) -> void:
	_next -= delta
	if _next > 0.0:
		return
	_next = randf_range(min_gap, max_gap)
	var dog := get_parent().get_node_or_null("DogBark") as AudioStreamPlayer
	if dog == null or dog.stream == null:
		return
	dog.pitch_scale = randf_range(0.9, 1.08)
	dog.play()
	if randf() < 0.3:
		await get_tree().create_timer(0.3, false).timeout
		if is_inside_tree():
			dog.stop()
