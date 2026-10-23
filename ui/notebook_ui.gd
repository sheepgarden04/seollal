# 수첩 화면. 왼쪽은 규칙, 오른쪽은 들은 말. 항목마다 「출처 · 시점」이 붙는다.
# 부딪히는 항목에는 표시가 붙고, 새 충돌이 생기면 HUD가 「수첩에 뭔가 걸린다」를 띄운다.
# 위젯은 코드에서 만든다. (노션 「구현 초안 — 수첩 화면과 GameProgress」, 「수첩 시스템 설계」)
class_name NotebookUI
extends PanelContainer

signal opened
signal closed

var _rules_box: VBoxContainer
var _heard_box: VBoxContainer
var _seen_box: VBoxContainer


func _ready() -> void:
	visible = false
	set_anchors_preset(Control.PRESET_FULL_RECT)
	offset_left = 40
	offset_right = -40
	offset_top = 50
	offset_bottom = -50
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.93, 0.9, 0.82)
	style.set_corner_radius_all(6)
	style.set_content_margin_all(24)
	add_theme_stylebox_override("panel", style)

	var root := VBoxContainer.new()
	add_child(root)
	var header := HBoxContainer.new()
	root.add_child(header)
	header.add_child(_label(Lines.ui("notebook_title"), 26))
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(spacer)
	var close := Button.new()
	close.text = "×"
	close.custom_minimum_size = Vector2(48, 48)
	close.pressed.connect(close_notebook)
	header.add_child(close)

	var pages := HBoxContainer.new()
	pages.size_flags_vertical = Control.SIZE_EXPAND_FILL
	pages.add_theme_constant_override("separation", 32)
	root.add_child(pages)
	_rules_box = _page(pages, Lines.ui("notebook_rules"))
	_heard_box = _page(pages, Lines.ui("notebook_heard"))
	_seen_box = _page(pages, Lines.ui("notebook_seen"))
	Notebook.changed.connect(_on_notebook_changed)


func toggle() -> void:
	if visible:
		close_notebook()
	else:
		open_notebook()


func open_notebook() -> void:
	refresh()
	visible = true
	opened.emit()


func close_notebook() -> void:
	if not visible:
		return
	visible = false
	closed.emit()


func refresh() -> void:
	for box in [_rules_box, _heard_box, _seen_box]:
		for c in box.get_children():
			c.queue_free()
	if Notebook.entries.is_empty():
		_rules_box.add_child(_label(Lines.ui("notebook_empty"), 16, Color(0.4, 0.4, 0.4)))
		return
	for e in Notebook.entries:
		var box: VBoxContainer = _heard_box
		match e.get("kind", ""):
			"규칙":
				box = _rules_box
			"본 것":
				box = _seen_box
		box.add_child(_entry_row(e))


func _entry_row(e: Dictionary) -> Control:
	var row := VBoxContainer.new()
	var text := _label(e.get("text", ""), 18)
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	row.add_child(text)
	var meta := "%s · %s" % [e.get("source", ""), e.get("when", "")]
	if not Notebook.conflicts_of(e["id"]).is_empty():
		meta += "   " + Lines.ui("notebook_conflict_mark")
	var info := HBoxContainer.new()
	info.add_child(_label(meta, 13, Color(0.35, 0.3, 0.25)))
	var doubt := CheckBox.new()
	doubt.text = Lines.ui("notebook_doubt")
	doubt.button_pressed = bool(e.get("doubted", false))
	for state in ["font_color", "font_pressed_color", "font_hover_color", "font_hover_pressed_color", "font_focus_color"]:
		doubt.add_theme_color_override(state, Color(0.35, 0.3, 0.25))
	doubt.toggled.connect(func(on: bool) -> void: Notebook.set_doubted(e["id"], on))
	info.add_child(doubt)
	row.add_child(info)
	row.add_child(HSeparator.new())
	return row


func _page(parent: Container, title: String) -> VBoxContainer:
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(column)
	column.add_child(_label(title, 20, Color(0.25, 0.2, 0.15)))
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(scroll)
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(box)
	return box


func _label(text: String, font_size: int, color := Color(0.1, 0.08, 0.06)) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	return l


func _on_notebook_changed() -> void:
	if visible:
		refresh()
