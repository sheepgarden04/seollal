extends Node
class_name LogSystem

## Manages the handover log that can contain contradictions.
## Players record anomalies, but logs can conflict with reality.

signal log_entry_added(entry: Dictionary)
signal contradiction_found(entry_id: String)

var entries: Array = []
var next_id: int = 1

func add_entry(text: String, is_anomaly: bool = false, day: int = 1) -> void:
	var entry := {
		"id": next_id,
		"text": text,
		"is_anomaly": is_anomaly,
		"day": day,
		"timestamp": Time.get_datetime_string_from_system()
	}
	entries.append(entry)
	next_id += 1
	log_entry_added.emit(entry)

func get_entries_for_day(day: int) -> Array:
	return entries.filter(func(e): return e.day == day)

func check_contradiction(entry_id: int, actual_text: String) -> bool:
	for entry in entries:
		if entry.id == entry_id and entry.text != actual_text:
			contradiction_found.emit(str(entry_id))
			return true
	return false
