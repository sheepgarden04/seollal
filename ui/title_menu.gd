# 시작 화면. 저장 파일이 손상됐으면 알리고, 플레이어가 시작하기를 눌러야만 새로 시작한다.
# 「이어하기」는 저장된 일차의 장면이 있을 때만 보인다 (하루가 끝날 때만 저장한다).
extends Control

const FIRST_SCENE := "res://scenes/day1_car.tscn"   # 차 안 → 마을 입구 → 할머니 댁 도착 → 저녁 → 밤
# 저장된 일차 → 그날 시작 장면. 아직 만들지 않은 날은 없다.
const DAY_SCENES := {
	2: "res://scenes/day2_village.tscn",
	3: "res://scenes/day3.tscn",
	4: "res://scenes/last_night.tscn",
}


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

	if GameProgress.last_load_result == GameProgress.LoadResult.LOADED and DAY_SCENES.has(GameProgress.day):
		var cont := Button.new()
		cont.name = "Continue"
		cont.text = Lines.ui("title_continue") % GameProgress.day
		cont.custom_minimum_size = Vector2(0, 60)
		cont.pressed.connect(_on_continue)
		box.add_child(cont)

	var start := Button.new()
	start.name = "Start"
	start.text = Lines.ui("title_start")
	start.custom_minimum_size = Vector2(0, 60)
	start.pressed.connect(_on_start)
	box.add_child(start)

	# 화면 스타일 고르기 (게임 중에도 「화면」 버튼이나 G 키로 바꿀 수 있다)
	var style_label := Label.new()
	style_label.text = Lines.ui("title_style")
	style_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(style_label)
	var row := HBoxContainer.new()
	row.name = "Styles"
	row.add_theme_constant_override("separation", 8)
	box.add_child(row)
	var group := ButtonGroup.new()
	for id in GraphicsStyle.style_ids():
		var b := Button.new()
		b.name = id
		b.text = GraphicsStyle.display_name(id)
		b.toggle_mode = true
		b.button_group = group
		b.button_pressed = id == GraphicsStyle.current
		b.custom_minimum_size = Vector2(0, 52)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(GraphicsStyle.set_style.bind(id))
		row.add_child(b)

	var settings := Button.new()
	settings.name = "Settings"
	settings.text = Lines.ui("title_settings")
	settings.custom_minimum_size = Vector2(0, 48)
	box.add_child(settings)
	var panel := SettingsPanel.new()
	add_child(panel)
	settings.pressed.connect(panel.open_panel)

	var quit := Button.new()
	quit.text = Lines.ui("title_quit")
	quit.custom_minimum_size = Vector2(0, 48)
	quit.pressed.connect(func() -> void: get_tree().quit())
	box.add_child(quit)
	start.grab_focus()


func _on_continue() -> void:
	get_tree().change_scene_to_file(DAY_SCENES[GameProgress.day])


func _on_start() -> void:
	if not GameProgress.start_new_run():
		return
	get_tree().change_scene_to_file(FIRST_SCENE)
