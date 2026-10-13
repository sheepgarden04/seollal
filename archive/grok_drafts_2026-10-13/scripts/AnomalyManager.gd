extends Node
class_name AnomalyManager

## Manages progressive anomaly events in the data center.
## Anomalies should create fear, not puzzle-solving satisfaction.

signal anomaly_triggered(anomaly_id: String, intensity: float)

enum AnomalyType { VISUAL, AUDIO, LOG, INTERCOM, OBJECT }

var active_anomalies: Array = []
var night_progress: float = 0.0  # 0.0 ~ 1.0

func _ready() -> void:
	pass

func set_night_progress(progress: float) -> void:
	night_progress = clamp(progress, 0.0, 1.0)

func try_trigger_anomaly() -> void:
	# Higher progress = higher chance of anomaly
	var chance := night_progress * 0.3
	if randf() < chance:
		var anomaly := _pick_anomaly()
		if anomaly:
			_activate_anomaly(anomaly)

func _pick_anomaly() -> Dictionary:
	var pool: Array = [
		{"id": "light_flicker", "type": AnomalyType.VISUAL, "intensity": 0.3},
		{"id": "distant_footstep", "type": AnomalyType.AUDIO, "intensity": 0.4},
		{"id": "log_contradiction", "type": AnomalyType.LOG, "intensity": 0.6},
		{"id": "intercom_static", "type": AnomalyType.INTERCOM, "intensity": 0.5},
		{"id": "object_moved", "type": AnomalyType.OBJECT, "intensity": 0.7}
	]
	return pool.pick_random()

func _activate_anomaly(anomaly: Dictionary) -> void:
	active_anomalies.append(anomaly)
	anomaly_triggered.emit(anomaly.id, anomaly.intensity)
	print("Anomaly triggered: ", anomaly.id)

func clear_anomaly(anomaly_id: String) -> void:
	active_anomalies = active_anomalies.filter(func(a): return a.id != anomaly_id)
