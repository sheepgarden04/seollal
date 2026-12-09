# 2004년 폴더폰 문자 화면. 받은 문자를 한 통씩 보여 준다.
# (노션 「스토리 원안」 데모 엔딩, 「데모 긴장 설계」 — 문자가 아침에 한꺼번에 도착한다)
class_name PhoneUI
extends PanelContainer

signal opened
signal closed
signal message_shown(index: int)
signal finished   # 마지막 문자까지 보여 줬을 때

var _list: VBoxContainer
var _scroll: ScrollContainer
var _token := 0


func _ready() -> void:
	visible = false
	# 화면 가운데 고정 크기 (내용이 늘어나도 가운데를 기준으로)
	anchor_left = 0.5
	anchor_right = 0.5
	anchor_top = 0.5
	anchor_bottom = 0.5
	offset_left = -200
	offset_right = 200
	offset_top = -320
	offset_bottom = 320
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	grow_vertical = Control.GROW_DIRECTION_BOTH
	var frame := StyleBoxFlat.new()
	frame.bg_color = Color(0.12, 0.13, 0.15)
	frame.set_corner_radius_all(28)
	frame.set_content_margin_all(22)
	add_theme_stylebox_override("panel", frame)

	var screen := PanelContainer.new()
	var screen_style := StyleBoxFlat.new()
	screen_style.bg_color = Color(0.72, 0.8, 0.82)
	screen_style.set_corner_radius_all(4)
	screen_style.set_content_margin_all(12)
	screen.add_theme_stylebox_override("panel", screen_style)
	add_child(screen)
	var column := VBoxContainer.new()
	screen.add_child(column)
	var header := Label.new()
	header.text = Lines.ui("phone_title")
	header.add_theme_font_size_override("font_size", 16)
	header.add_theme_color_override("font_color", Color(0.1, 0.15, 0.2))
	column.add_child(header)
	column.add_child(HSeparator.new())
	var scroll := ScrollContainer.new()
	_scroll = scroll
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(scroll)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 10)
	scroll.add_child(_list)


func show_messages(messages: Array, photo: Texture2D) -> void:
	_token += 1
	var token := _token
	for c in _list.get_children():
		c.queue_free()
	visible = true
	opened.emit()
	for i in messages.size():
		var m: Dictionary = messages[i]
		await get_tree().create_timer(float(m.get("delay", 1.5)), false).timeout
		if not is_inside_tree() or token != _token:
			return
		_list.add_child(_message_row(m, photo))
		message_shown.emit(i)
		_scroll_to_bottom()
	finished.emit()


# 새 문자가 오면 맨 아래로 내린다 (배치가 끝난 다음 프레임에)
func _scroll_to_bottom() -> void:
	await get_tree().process_frame
	if is_inside_tree():
		_scroll.scroll_vertical = int(_scroll.get_v_scroll_bar().max_value)


func close_phone() -> void:
	_token += 1
	if visible:
		visible = false
		closed.emit()


func shown_count() -> int:
	return _list.get_child_count()


func _message_row(m: Dictionary, photo: Texture2D) -> Control:
	var row := VBoxContainer.new()
	var meta := Label.new()
	meta.text = "%s   %s" % [m.get("from", ""), m.get("time", "")]
	meta.add_theme_font_size_override("font_size", 12)
	meta.add_theme_color_override("font_color", Color(0.25, 0.3, 0.35))
	row.add_child(meta)
	if m.get("photo", false):
		var label := Label.new()
		label.text = Lines.ui("phone_photo")
		label.add_theme_color_override("font_color", Color(0.1, 0.12, 0.15))
		row.add_child(label)
		var image := TextureRect.new()
		image.texture = photo
		image.custom_minimum_size = Vector2(176, 144) * 1.8
		image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		image.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		row.add_child(image)
	else:
		var text := Label.new()
		text.text = str(m.get("text", ""))
		text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		text.add_theme_font_size_override("font_size", 19)
		text.add_theme_color_override("font_color", Color(0.05, 0.07, 0.1))
		row.add_child(text)
	return row
