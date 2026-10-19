# 시작 화면. 저장 파일이 손상됐으면 알리고, 플레이어가 시작하기를 눌러야만 새로 시작한다.
# 지금 만들어진 장면은 1일차뿐이라 「이어하기」는 아직 없다.
extends Control

const FIRST_SCENE := "res://scenes/day1_car.tscn"   # 차 안 → 마을 입구 → 할머니 댁 도착 → 저녁 → 밤


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var bg := ColorRect.new()
	bg.color = Color(0.03, 0.03, 0.05)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_CENTER)
	box.custom_minimum_size = Vector2(520, 0)
	box.position = Vector2(-260, -140)
	box.add_theme_constant_override("separation", 16)
	add_child(box)

	var title := Label.new()
	title.text = ProjectSettings.get_setting("application/config/name")
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 40)
	box.add_child(title)

	if GameProgress.last_load_result == GameProgress.LoadResult.BLOCKED:
		var warning := Label.new()
		warning.text = Lines.ui("title_save_blocked")
		warning.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		warning.add_theme_color_override("font_color", Color(0.9, 0.6, 0.5))
		box.add_child(warning)

	var start := Button.new()
	start.name = "Start"
	start.text = Lines.ui("title_start")
	start.custom_minimum_size = Vector2(0, 60)
	start.pressed.connect(_on_start)
	box.add_child(start)

	var quit := Button.new()
	quit.text = Lines.ui("title_quit")
	quit.custom_minimum_size = Vector2(0, 48)
	quit.pressed.connect(func() -> void: get_tree().quit())
	box.add_child(quit)
	start.grab_focus()


func _on_start() -> void:
	if not GameProgress.start_new_run():
		return
	get_tree().change_scene_to_file(FIRST_SCENE)
