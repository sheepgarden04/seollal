extends CanvasLayer
class_name UIManager

## Manages HUD, rule display, log viewer, and menus.

@onready var sanity_bar: ProgressBar
@onready var rule_list: ItemList
@onready var log_viewer: Control

var is_log_open: bool = false

func _ready() -> void:
	# Connect to game systems
	var progress := get_node("/root/GameProgress") as GameProgress
	if progress:
		progress.story_flag_set.connect(_on_story_flag)

func update_sanity(value: float) -> void:
	if sanity_bar:
		sanity_bar.value = value

func show_rules(rules: Array) -> void:
	if not rule_list:
		return
	rule_list.clear()
	for rule in rules:
		rule_list.add_item(rule.get("text", ""))

func toggle_log() -> void:
	is_log_open = not is_log_open
	if log_viewer:
		log_viewer.visible = is_log_open

func _on_story_flag(flag: String) -> void:
	# Update UI based on story progression
	pass
