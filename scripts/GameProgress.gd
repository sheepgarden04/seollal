extends Node
class_name GameProgress

## Tracks days, nights, story flags, and overall progress.

signal day_started(day: int)
signal night_started(day: int)
signal story_flag_set(flag: String)

var current_day: int = 1
var is_night: bool = false
var story_flags: Dictionary = {}
var sanity: float = 100.0

func start_day(day: int) -> void:
	current_day = day
	is_night = false
	day_started.emit(day)

func start_night() -> void:
	is_night = true
	night_started.emit(current_day)

func set_flag(flag: String, value: Variant = true) -> void:
	story_flags[flag] = value
	story_flag_set.emit(flag)

func has_flag(flag: String) -> bool:
	return story_flags.get(flag, false)

func modify_sanity(amount: float) -> void:
	sanity = clamp(sanity + amount, 0.0, 100.0)
