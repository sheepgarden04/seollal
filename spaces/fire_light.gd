# 아궁이 불빛. 밝기가 조금씩 흔들린다.
extends OmniLight3D

@export var base_energy := 1.6
@export var wobble := 0.35
@export var speed := 9.0

var _t := 0.0


func _process(delta: float) -> void:
	_t += delta * speed
	light_energy = base_energy + wobble * (sin(_t) * 0.5 + sin(_t * 2.3 + 1.7) * 0.3 + randf_range(-0.2, 0.2))
