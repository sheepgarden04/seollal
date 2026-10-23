# 장면 공통 화면: 자막, 조사 안내, 알림, 선택지, 암전, 제목 자막, 수첩, 터치 버튼.
# CanvasLayer에 붙인다. 위젯은 코드에서 만든다.
class_name HUD
extends CanvasLayer

signal choice_made(index: int)
signal interact_pressed
signal debug_pressed
signal restart_pressed
signal ui_lock_changed(locked: bool)   # 수첩·선택지가 열리면 true

var subtitles: Subtitles
var notebook_ui: NotebookUI

var _prompt: Label
var _objective: Label
var _interact_button: Button
var _crosshair: ColorRect
var _bar: HBoxContainer
var _stick: Control
var _pause: VBoxContainer
var _fps: Label
var settings_panel: SettingsPanel
var _toast: Label
var _toast_token := 0
var _choices: VBoxContainer
var _fade: ColorRect
var _title: Label
var _end_panel: VBoxContainer
var _end_label: Label
var _end_button: Button
var _lid_top: ColorRect
var _lid_bottom: ColorRect
var phone: PhoneUI


func _ready() -> void:
	layer = 10
	add_to_group("hud")
	process_mode = Node.PROCESS_MODE_ALWAYS   # 일시정지 중에도 메뉴는 움직인다
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	_crosshair = ColorRect.new()
	_crosshair.color = Color(1, 1, 1, 0.45)
	_crosshair.size = Vector2(6, 6)
	_crosshair.set_anchors_preset(Control.PRESET_CENTER)
	_crosshair.position -= Vector2(3, 3)
	_crosshair.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_crosshair)

	# 터치 이동 조이스틱 (손가락을 댄 자리에 나타난다)
	_stick = Control.new()
	_stick.set_anchors_preset(Control.PRESET_FULL_RECT)
	_stick.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stick.draw.connect(_draw_stick)
	root.add_child(_stick)

	_prompt = _make_label(root, 26, Control.PRESET_CENTER)
	_prompt.position += Vector2(-200, 28)
	_prompt.size = Vector2(400, 40)
	_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt.add_theme_color_override("font_color", Color(1.0, 0.92, 0.6))

	# 지금 할 일 (왼쪽 위)
	_objective = _make_label(root, 20, Control.PRESET_TOP_LEFT)
	_objective.offset_left = 24
	_objective.offset_top = 24
	_objective.offset_right = 520
	_objective.offset_bottom = 60
	_objective.visible = false

	subtitles = Subtitles.new()
	subtitles.add_theme_font_size_override("font_size", 24)
	subtitles.add_theme_color_override("font_outline_color", Color.BLACK)
	subtitles.add_theme_constant_override("outline_size", 6)
	subtitles.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitles.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	subtitles.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	subtitles.offset_top = -130
	subtitles.offset_bottom = -40
	subtitles.offset_left = 120
	subtitles.offset_right = -120
	subtitles.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(subtitles)

	_toast = _make_label(root, 17, Control.PRESET_TOP_RIGHT)
	_toast.offset_left = -460
	_toast.offset_right = -24
	_toast.offset_top = 24
	_toast.offset_bottom = 90
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_toast.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_toast.visible = false

	_choices = VBoxContainer.new()
	_choices.set_anchors_preset(Control.PRESET_CENTER)
	_choices.position += Vector2(-220, 60)
	_choices.custom_minimum_size = Vector2(440, 0)
	_choices.add_theme_constant_override("separation", 10)
	_choices.visible = false
	root.add_child(_choices)

	_add_touch_buttons(root)

	notebook_ui = NotebookUI.new()
	root.add_child(notebook_ui)
	notebook_ui.opened.connect(_update_lock)
	notebook_ui.closed.connect(_update_lock)

	_title = _make_label(root, 40, Control.PRESET_FULL_RECT)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_title.visible = false

	# 눈꺼풀: 반쯤 잠든 시점 (위아래 검은 막)
	_lid_top = _make_lid(root, true)
	_lid_bottom = _make_lid(root, false)
	set_eyelids(1.0, 0.0)

	phone = PhoneUI.new()
	root.add_child(phone)
	phone.opened.connect(_update_lock)
	phone.closed.connect(_update_lock)

	_fade = ColorRect.new()
	_fade.color = Color(0, 0, 0, 0)
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_fade)
	root.move_child(_title, -1)

	_build_pause_menu(root)
	settings_panel = SettingsPanel.new()
	root.add_child(settings_panel)
	settings_panel.closed.connect(_on_settings_closed)
	_fps = _make_label(root, 14, Control.PRESET_TOP_RIGHT)
	_fps.offset_left = -120
	_fps.offset_right = -12
	_fps.offset_top = 4
	_fps.offset_bottom = 24
	_fps.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	Settings.changed.connect(_apply_settings)
	_apply_settings()

	_end_panel = VBoxContainer.new()
	_end_panel.set_anchors_preset(Control.PRESET_CENTER)
	_end_panel.position += Vector2(-200, 40)
	_end_panel.custom_minimum_size = Vector2(400, 0)
	_end_panel.visible = false
	root.add_child(_end_panel)
	_end_label = Label.new()
	_end_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_end_label.add_theme_font_size_override("font_size", 20)
	_end_panel.add_child(_end_label)
	_end_button = Button.new()
	_end_button.custom_minimum_size = Vector2(0, 56)
	_end_button.pressed.connect(func() -> void: restart_pressed.emit())
	_end_panel.add_child(_end_button)


func _input(event: InputEvent) -> void:
	if not event.is_action_pressed("pause"):
		return
	get_viewport().set_input_as_handled()
	if settings_panel.visible:
		settings_panel.close_panel()
	elif notebook_ui.visible:
		notebook_ui.close_notebook()
	elif _pause.visible:
		resume()
	elif not _end_panel.visible:
		open_pause()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("graphics_style"):
		_on_style_button()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("notebook") and not _choices.visible and not _end_panel.visible and not phone.visible:
		notebook_ui.toggle()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_cancel") and notebook_ui.visible:
		notebook_ui.close_notebook()
		get_viewport().set_input_as_handled()


# ---------- 자막 ----------

func say(line_id: String) -> void:
	subtitles.say(Lines.speaker(line_id), Lines.text(line_id))


func say_text(speaker: String, line: String) -> void:
	subtitles.say(speaker, line)


# ---------- 안내 / 알림 ----------

# 조사할 수 있는 것을 보고 있으면 안내가 뜨고, 터치 버튼에도 같은 말이 뜬다
func set_prompt(label: String) -> void:
	_prompt.text = label
	if _interact_button:
		_interact_button.text = label if label != "" else Lines.ui("button_interact")
		_interact_button.modulate = Color(1.0, 0.85, 0.35) if label != "" else Color(1, 1, 1, 0.7)
	# 조사할 수 있는 것을 보고 있으면 가운데 점이 커지고 노래진다
	var focused := label != ""
	_crosshair.color = Color(1.0, 0.85, 0.4, 0.9) if focused else Color(1, 1, 1, 0.45)
	_crosshair.size = Vector2(10, 10) if focused else Vector2(6, 6)
	_crosshair.position = _crosshair.get_parent_area_size() * 0.5 - _crosshair.size * 0.5


# 버튼·선택지·휴대폰·수첩 위에서 시작한 터치는 시점·이동으로 쓰지 않는다 (player.gd가 묻는다)
func blocks_touch(pos: Vector2) -> bool:
	if _bar and _bar.visible and _bar.get_global_rect().grow(8).has_point(pos):
		return true
	for panel in [_choices, _end_panel]:
		if panel.visible and panel.get_global_rect().has_point(pos):
			return true
	return notebook_ui.visible or phone.visible


func _process(_delta: float) -> void:
	_stick.queue_redraw()
	if _fps.visible:
		_fps.text = "%d FPS" % Engine.get_frames_per_second()


func _draw_stick() -> void:
	var player := get_tree().get_first_node_in_group("player")
	if player == null or not player.has_method("move_stick"):
		return
	var s: Dictionary = player.move_stick()
	if not s["active"]:
		return
	var origin: Vector2 = s["origin"]
	var radius: float = s["radius"]
	var knob: Vector2 = origin + (s["pos"] - origin).limit_length(radius)
	_stick.draw_arc(origin, radius, 0.0, TAU, 48, Color(1, 1, 1, 0.25), 3.0, true)
	_stick.draw_circle(knob, 26.0, Color(1, 1, 1, 0.3))


func prompt_text() -> String:
	return _prompt.text


# 빈 문자열이면 숨긴다
func set_objective(text: String) -> void:
	_objective.text = ("▸ " + text) if text != "" else ""
	_objective.visible = text != ""


func objective_text() -> String:
	return _objective.text if _objective.visible else ""


func show_toast(text: String, seconds: float = 2.0) -> void:
	_toast_token += 1
	var token := _toast_token
	_toast.text = text
	_toast.visible = true
	await get_tree().create_timer(seconds).timeout
	if token == _toast_token:
		_toast.visible = false


# ---------- 선택지 ----------

func show_choices(options: Array) -> void:
	for c in _choices.get_children():
		c.queue_free()
	for i in options.size():
		var b := Button.new()
		b.text = str(options[i])
		b.custom_minimum_size = Vector2(0, 52)
		b.pressed.connect(_on_choice.bind(i))
		_choices.add_child(b)
	_choices.visible = true
	_update_lock()


func is_choosing() -> bool:
	return _choices.visible


func _on_choice(index: int) -> void:
	for c in _choices.get_children():
		(c as Button).disabled = true
	_choices.visible = false
	_update_lock()
	choice_made.emit(index)


# ---------- 암전 / 제목 / 끝 ----------

func fade_to_black(seconds: float) -> Tween:
	var t := create_tween()
	t.tween_property(_fade, "color:a", 1.0, seconds)
	return t


func fade_from_black(seconds: float) -> Tween:
	var t := create_tween()
	t.tween_property(_fade, "color:a", 0.0, seconds)
	return t


# openness: 1 = 눈을 다 뜸, 0 = 감음
func set_eyelids(openness: float, seconds: float) -> Tween:
	var half := clampf(1.0 - openness, 0.0, 1.0) * 0.5
	var t := create_tween().set_parallel(true)
	t.tween_property(_lid_top, "anchor_bottom", half, maxf(seconds, 0.001))
	t.tween_property(_lid_bottom, "anchor_top", 1.0 - half, maxf(seconds, 0.001))
	return t


func eyelid_openness() -> float:
	return 1.0 - _lid_top.anchor_bottom * 2.0


func _make_lid(parent: Control, top: bool) -> ColorRect:
	var lid := ColorRect.new()
	lid.color = Color.BLACK
	lid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lid.anchor_left = 0.0
	lid.anchor_right = 1.0
	lid.anchor_top = 0.0 if top else 1.0
	lid.anchor_bottom = 0.0 if top else 1.0
	parent.add_child(lid)
	return lid


func hide_title() -> void:
	_title.visible = false


func show_title(text: String) -> void:
	_title.text = text
	_title.visible = true


func show_end_panel(text: String, button_text: String) -> void:
	_end_label.text = text
	_end_button.text = button_text
	_end_panel.visible = true
	root_move_to_top(_end_panel)
	_update_lock()


func root_move_to_top(node: Control) -> void:
	node.get_parent().move_child(node, -1)


func is_ui_locked() -> bool:
	return notebook_ui.visible or _choices.visible or _end_panel.visible or phone.visible or _pause.visible or settings_panel.visible


# ---------- 일시정지 ----------

func _build_pause_menu(root: Control) -> void:
	_pause = VBoxContainer.new()
	_pause.name = "Pause"
	_pause.set_anchors_preset(Control.PRESET_CENTER)
	_pause.position += Vector2(-180, -120)
	_pause.custom_minimum_size = Vector2(360, 0)
	_pause.add_theme_constant_override("separation", 12)
	_pause.visible = false
	root.add_child(_pause)
	var title := Label.new()
	title.text = Lines.ui("pause_title")
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 30)
	_pause.add_child(title)
	for pair in [["pause_resume", resume], ["pause_settings", _open_settings], ["pause_title_screen", _to_title]]:
		var b := Button.new()
		b.text = Lines.ui(pair[0])
		b.custom_minimum_size = Vector2(0, 56)
		b.pressed.connect(pair[1])
		_pause.add_child(b)


func open_pause() -> void:
	_pause.visible = true
	get_tree().paused = true
	subtitles.modulate.a = 0.0   # 메뉴 뒤로 자막이 비치지 않게
	_update_lock()


func resume() -> void:
	settings_panel.close_panel()
	_pause.visible = false
	get_tree().paused = false
	subtitles.modulate.a = 1.0
	_update_lock()


func is_paused() -> bool:
	return _pause.visible


func _open_settings() -> void:
	_pause.visible = false
	settings_panel.open_panel()
	_update_lock()


func _on_settings_closed() -> void:
	if get_tree().paused:
		_pause.visible = true   # 일시정지 메뉴로 돌아간다
	_update_lock()


func _to_title() -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file("res://ui/title_menu.tscn")


func _apply_settings() -> void:
	subtitles.add_theme_font_size_override("font_size", Settings.subtitle_font_size())
	if Settings.get_value("subtitle_backdrop"):
		var box := StyleBoxFlat.new()
		box.bg_color = Color(0, 0, 0, 0.45)
		box.set_content_margin_all(10)
		box.set_corner_radius_all(4)
		subtitles.add_theme_stylebox_override("normal", box)
	else:
		subtitles.remove_theme_stylebox_override("normal")
	_fps.visible = bool(Settings.get_value("show_fps"))


func _update_lock() -> void:
	ui_lock_changed.emit(is_ui_locked())


# ---------- 터치 버튼 (iPad) ----------

func _add_touch_buttons(root: Control) -> void:
	var bar := HBoxContainer.new()
	bar.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	bar.offset_left = -760
	bar.offset_top = -100
	bar.offset_right = -24
	bar.offset_bottom = -24
	bar.alignment = BoxContainer.ALIGNMENT_END
	_bar = bar
	bar.add_theme_constant_override("separation", 12)
	root.add_child(bar)
	if OS.is_debug_build():
		bar.add_child(_touch_button(Lines.ui("button_skip"), func() -> void: debug_pressed.emit()))
	bar.add_child(_touch_button(Lines.ui("button_menu"), open_pause))
	bar.add_child(_touch_button(Lines.ui("button_style"), _on_style_button))
	bar.add_child(_touch_button(Lines.ui("button_notebook"), _on_notebook_button))
	_interact_button = _touch_button(Lines.ui("button_interact"), func() -> void: interact_pressed.emit())
	_interact_button.custom_minimum_size = Vector2(150, 72)
	_interact_button.modulate = Color(1, 1, 1, 0.7)
	bar.add_child(_interact_button)
	bar.visible = DisplayServer.is_touchscreen_available()


# 화면 스타일을 다음 것으로 바꾼다 (기본 → 레트로 → 캠코더 → 영화)
func _on_style_button() -> void:
	var id: String = GraphicsStyle.cycle()
	show_toast(Lines.ui("toast_style") % GraphicsStyle.display_name(id), 1.5)


func _on_notebook_button() -> void:
	if not _choices.visible:
		notebook_ui.toggle()


func _touch_button(text: String, callback: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(96, 72)
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(callback)
	return b


func _make_label(parent: Control, font_size: int, preset: int) -> Label:
	var l := Label.new()
	l.set_anchors_preset(preset)
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 4)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l
