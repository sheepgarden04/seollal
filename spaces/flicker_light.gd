# 수명이 다 된 보안등. 가끔 꺼졌다 켜진다. 🟡 (일상인데 뭔가 이상한 분위기)
extends OmniLight3D

var _base := 1.0
var _next := 3.0


func _ready() -> void:
	_base = light_energy


func _process(delta: float) -> void:
	_next -= delta
	if _next > 0.0:
		return
	_next = randf_range(2.5, 9.0)
	_flicker()


func _flicker() -> void:
	var t := create_tween()
	for i in randi_range(2, 5):
		t.tween_property(self, "light_energy", _base * randf_range(0.0, 0.25), 0.04)
		t.tween_interval(randf_range(0.03, 0.12))
		t.tween_property(self, "light_energy", _base, 0.03)
		t.tween_interval(randf_range(0.05, 0.2))
