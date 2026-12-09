# 설정 화면. 시작 화면과 일시정지 메뉴에서 연다. 값은 바꾸는 즉시 적용·저장된다 (Settings, GraphicsStyle).
class_name SettingsPanel
extends PanelContainer

signal closed

var _rows: VBoxContainer


func _ready() -> void:
	visible = false
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_preset(Control.PRESET_CENTER)
	custom_minimum_size = Vector2(620, 0)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.08, 0.08, 0.1, 0.96)
	style.set_corner_radius_all(8)
	style.set_content_margin_all(24)
	add_theme_stylebox_override("panel", style)
	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 12)
	add_child(outer)
	var title := Label.new()
	title.text = Lines.ui("settings_title")
	title.add_theme_font_size_override("font_size", 28)
	outer.add_child(title)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0, 460)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	outer.add_child(scroll)
	_rows = VBoxContainer.new()
	_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_rows.add_theme_constant_override("separation", 10)
	scroll.add_child(_rows)
	_build_rows()
	var close := Button.new()
	close.name = "Close"
	close.text = Lines.ui("settings_close")
	close.custom_minimum_size = Vector2(0, 56)
	close.pressed.connect(close_panel)
	outer.add_child(close)


func open_panel() -> void:
	visible = true
	# 가운데에 놓는다 (크기가 정해진 뒤)
	await get_tree().process_frame
	position = (get_parent_area_size() - size) * 0.5


func close_panel() -> void:
	if not visible:
		return
	visible = false
	closed.emit()


func _build_rows() -> void:
	_slider("settings_look", "camera_sensitivity", 0.4, 2.0)
	_check("settings_invert", "invert_y")
	_check("settings_bob", "head_bob")
	_options("settings_subtitle_size", Lines.ui("settings_subtitle_sizes").split(","), int(Settings.get_value("subtitle_size")),
		func(i: int) -> void: Settings.set_value("subtitle_size", i))
	_check("settings_backdrop", "subtitle_backdrop")
	_slider("settings_master", "volume_master", 0.0, 1.0)
	_slider("settings_ambience", "volume_ambience", 0.0, 1.0)
	_slider("settings_sfx", "volume_sfx", 0.0, 1.0)
	var names: Array = []
	for id in GraphicsStyle.style_ids():
		names.append(GraphicsStyle.display_name(id))
	_options("settings_style", names, GraphicsStyle.style_ids().find(GraphicsStyle.current),
		func(i: int) -> void: GraphicsStyle.set_style(GraphicsStyle.style_ids()[i]))
	_options("settings_quality", Lines.ui("settings_qualities").split(","), GraphicsStyle.QUALITIES.find(GraphicsStyle.quality),
		func(i: int) -> void: GraphicsStyle.set_quality(GraphicsStyle.QUALITIES[i]))
	_check("settings_fps", "show_fps")


func _row(label_id: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	var label := Label.new()
	label.text = Lines.ui(label_id)
	label.custom_minimum_size = Vector2(200, 0)
	label.add_theme_font_size_override("font_size", 20)
	row.add_child(label)
	_rows.add_child(row)
	return row


func _slider(label_id: String, key: String, lo: float, hi: float) -> void:
	var row := _row(label_id)
	var s := HSlider.new()
	s.name = key
	s.min_value = lo
	s.max_value = hi
	s.step = 0.05
	s.value = float(Settings.get_value(key))
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.custom_minimum_size = Vector2(0, 44)
	s.value_changed.connect(func(v: float) -> void: Settings.set_value(key, v))
	row.add_child(s)


func _check(label_id: String, key: String) -> void:
	var row := _row(label_id)
	var c := CheckButton.new()
	c.name = key
	c.button_pressed = bool(Settings.get_value(key))
	c.custom_minimum_size = Vector2(0, 44)
	c.toggled.connect(func(on: bool) -> void: Settings.set_value(key, on))
	row.add_child(c)


func _options(label_id: String, names: Array, selected: int, on_select: Callable) -> void:
	var row := _row(label_id)
	var o := OptionButton.new()
	o.name = label_id
	for n in names:
		o.add_item(str(n))
	o.selected = maxi(selected, 0)
	o.custom_minimum_size = Vector2(0, 44)
	o.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	o.item_selected.connect(on_select)
	row.add_child(o)
