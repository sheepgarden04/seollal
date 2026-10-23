# Area3D에 붙인다. 플레이어 몸체는 그룹 player에 들어 있어야 한다.
extends Area3D

@export var zone_id := "desk"
@export var controller: Node


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)


func _on_body_entered(body: Node3D) -> void:
	if not body.is_in_group("player"):
		return
	if controller == null:
		push_warning("trigger_zone: controller가 연결되지 않았습니다.")
		return
	if not controller.has_method("on_zone_entered"):
		push_warning("trigger_zone: controller에 on_zone_entered()가 없습니다.")
		return
	controller.on_zone_entered(zone_id)


# 나가는 것은 필요한 장면만 받는다 (on_zone_exited가 있을 때)
func _on_body_exited(body: Node3D) -> void:
	if body.is_in_group("player") and controller and controller.has_method("on_zone_exited"):
		controller.on_zone_exited(zone_id)
