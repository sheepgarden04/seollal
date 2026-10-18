# 플레이어 Camera3D 아래의 RayCast3D에 붙인다.
# 바라본 물체의 Metadata interact_id를 controller의 on_interact()로 넘긴다.
# 화면 안내 문구는 Metadata interact_label_id(lines_ko.json의 ui id) 또는 interact_label(문구 그대로)로 정한다.
class_name PlayerInteract
extends RayCast3D

signal focus_changed(label: String)

@export var controller: Node
@export var reach := 2.2

var _focus_label := ""


func _ready() -> void:
	target_position = Vector3(0, 0, -reach)
	enabled = true


func _physics_process(_delta: float) -> void:
	var label := ""
	var hit := _target()
	if hit:
		if hit.has_meta("interact_label_id"):
			label = Lines.ui(str(hit.get_meta("interact_label_id")))
		else:
			label = str(hit.get_meta("interact_label", "조사"))
	if label != _focus_label:
		_focus_label = label
		focus_changed.emit(label)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("interact"):
		try_interact()


# iPad 화면 버튼의 pressed 신호를 여기에 연결한다
func try_interact() -> void:
	var hit := _target()
	if hit == null:
		return
	if controller == null:
		push_warning("player_interact: controller가 연결되지 않았습니다.")
		return
	if not controller.has_method("on_interact"):
		push_warning("player_interact: controller에 on_interact()가 없습니다.")
		return
	controller.on_interact(str(hit.get_meta("interact_id")))


func _target() -> Object:
	if not is_colliding():
		return null
	var hit := get_collider()
	if hit and hit.has_meta("interact_id"):
		return hit
	return null
