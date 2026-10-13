extends Node
class_name DialogueManager

## Manages dialogue with NPCs who may give conflicting rules.
## Supports the "don't trust people" premise.

signal dialogue_started(speaker: String)
signal dialogue_line(speaker: String, text: String)
signal dialogue_ended(speaker: String)

var current_speaker: String = ""
var is_in_dialogue: bool = false

func start_dialogue(speaker: String, lines: Array) -> void:
	current_speaker = speaker
	is_in_dialogue = true
	dialogue_started.emit(speaker)
	for line in lines:
		dialogue_line.emit(speaker, line)
	# In real implementation, this would be sequential with player input
	end_dialogue()

func end_dialogue() -> void:
	is_in_dialogue = false
	dialogue_ended.emit(current_speaker)
	current_speaker = ""

func give_rule(speaker: String, rule_id: String, rule_text: String) -> void:
	# Called when an NPC teaches a rule that may conflict with official rules
	var rule_manager := get_node("/root/RuleManager") as RuleManager
	if rule_manager:
		rule_manager.add_person_rule(rule_id, rule_text, speaker)
