extends Node
class_name IntercomSystem

## Handles intercom calls during night shifts.
## Official rule says don't answer after 3AM, but people may say otherwise.

signal intercom_ringing(caller: String)
signal intercom_answered(caller: String)
signal intercom_ignored(caller: String)

var is_ringing: bool = false
var current_caller: String = ""
var call_count_tonight: int = 0

func trigger_call(caller: String = "Unknown") -> void:
	if is_ringing:
		return
	is_ringing = true
	current_caller = caller
	call_count_tonight += 1
	intercom_ringing.emit(caller)

func answer() -> void:
	if not is_ringing:
		return
	is_ringing = false
	intercom_answered.emit(current_caller)
	current_caller = ""

func ignore() -> void:
	if not is_ringing:
		return
	is_ringing = false
	intercom_ignored.emit(current_caller)
	current_caller = ""

func reset_night() -> void:
	call_count_tonight = 0
	is_ringing = false
	current_caller = ""
