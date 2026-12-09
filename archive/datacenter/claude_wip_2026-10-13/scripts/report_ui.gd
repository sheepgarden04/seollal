# 인수인계 일지 기록 선택 화면. CanvasLayer 아래 Control에 붙인다.
# 자식으로 Button 두 개(Choice0, Choice1)가 있어야 한다.
extends Control

signal closed

@export var controller: Node

@onready var choice0: Button = $Choice0
@onready var choice1: Button = $Choice1


func _ready() -> void:
	visible = false
	if controller == null:
		push_warning("report_ui: controller가 연결되지 않았습니다.")
		return
	controller.report_choices_requested.connect(_on_requested)
	choice0.pressed.connect(_choose.bind(0))
	choice1.pressed.connect(_choose.bind(1))


func _on_requested(choices: PackedStringArray) -> void:
	if controller.report_choice != -1:
		return
	choice0.text = choices[0]
	choice1.text = choices[1]
	choice0.disabled = false
	choice1.disabled = false
	visible = true


# 선택하지 않고 일지를 닫으면 선택지도 닫는다 (일지를 다시 열면 다시 뜬다)
func dismiss() -> void:
	if visible:
		visible = false
		closed.emit()


func _choose(index: int) -> void:
	choice0.disabled = true
	choice1.disabled = true
	visible = false
	controller.choose_report(index)
	closed.emit()
