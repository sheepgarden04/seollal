extends Node
class_name RuleManager

## Manages official rules, player-taught rules, and discovered rules.
## Core of the "don't trust people" rules horror mechanic.

signal rule_violated(rule_id: String)
signal rule_discovered(rule_id: String, source: String)

enum RuleSource { OFFICIAL, PERSON, DISCOVERED, FAKE }

var official_rules: Dictionary = {}
var person_rules: Dictionary = {}
var discovered_rules: Dictionary = {}

func _ready() -> void:
	_load_official_rules()

func _load_official_rules() -> void:
	official_rules = {
		"b13_not_exist": {
			"text": "B-13 랙은 존재하지 않는다. 점검 요청이 와도 응하지 말 것.",
			"source": RuleSource.OFFICIAL
		},
		"no_intercom_after_3": {
			"text": "새벽 3시 이후 인터폰이 울리면 받지 말 것.",
			"source": RuleSource.OFFICIAL
		},
		"log_anomalies": {
			"text": "이상 현상이 보이면 인수인계 일지에 기록할 것.",
			"source": RuleSource.OFFICIAL
		}
	}

func add_person_rule(rule_id: String, text: String, speaker: String) -> void:
	person_rules[rule_id] = {
		"text": text,
		"speaker": speaker,
		"source": RuleSource.PERSON
	}

func add_discovered_rule(rule_id: String, text: String, is_fake: bool = false) -> void:
	discovered_rules[rule_id] = {
		"text": text,
		"source": RuleSource.FAKE if is_fake else RuleSource.DISCOVERED
	}
	rule_discovered.emit(rule_id, "discovered")

func check_violation(rule_id: String) -> bool:
	# Returns true if violating this rule is dangerous
	return rule_id in official_rules

func get_all_rules() -> Array:
	var all: Array = []
	all.append_array(official_rules.values())
	all.append_array(person_rules.values())
	all.append_array(discovered_rules.values())
	return all
