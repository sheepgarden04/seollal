extends Node
class_name AnomalyTriggerHelper

## Helper to check triggers for anomalies based on game state.
## Can be used by AnomalyManager or scenes.

func check_trigger(anomaly: Dictionary, game_state: Dictionary) -> bool:
	var trigger = anomaly.get("trigger", "")
	match trigger:
		"enter_server_room":
			return game_state.get("current_area", "") == "server_room"
		"near_entrance":
			return game_state.get("near_door", false)
		"look_at_monitor":
			return game_state.get("looking_at_screen", false)
		"alone_in_office":
			return game_state.get("current_area", "") == "office" and not game_state.get("someone_present", false)
		"time_3am_or_later":
			return game_state.get("hour", 0) >= 3
		"player_looks_away":
			return game_state.get("just_looked_away", false)
		_:
			return false

func get_effect_description(effect: String) -> String:
	match effect:
		"sanity_drain_slow":
			return "정신력이 천천히 감소"
		"sanity_drain_medium":
			return "정신력이 보통으로 감소"
		"curiosity":
			return "호기심 상승, 정신력 소량 감소"
		"paranoia":
			return "불안감 증가"
		_:
			return "특별한 효과 없음"
