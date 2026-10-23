# 장면 진행 스크립트의 공통 부분. 각 장면의 Director(Node)가 이것을 extends 한다.
# - HUD·플레이어·조사·구역 연결을 한 곳에서 한다 (잠금 규칙이 장면마다 달라지지 않게)
# - 단계 대기는 토큰으로 무효화한다: await 뒤에는 항상 _alive(token)을 확인한다
# - next_scene이 비어 있으면(테스트) 장면이 끝날 때 끝 화면을 띄운다. 검은 화면에서 멈추지 않는다.
class_name SceneDirector
extends Node

signal step_changed(step: int)
signal finished

@export var player: Player
@export var hud: HUD
@export var debug_enabled := OS.is_debug_build()
# 비워 두면 이 장면만으로 끝난다 (테스트용)
@export_file("*.tscn") var next_scene := ""

var _token := 0


# 각 장면의 _ready()에서 맨 먼저 부른다. zone_owner: 트리거 구역을 가진 공간(House) — 없으면 null
func wire(zone_owner: Node = null) -> void:
	var interact := player.get_node_or_null("Camera3D/Interact") as PlayerInteract
	if interact:
		interact.controller = self
		interact.focus_changed.connect(hud.set_prompt)
		hud.interact_pressed.connect(interact.try_interact)
	hud.ui_lock_changed.connect(func(locked: bool) -> void: player.ui_locked = locked)
	hud.debug_pressed.connect(debug_skip)
	hud.restart_pressed.connect(_on_restart)
	if zone_owner and zone_owner.has_method("zones"):
		for zone in zone_owner.zones():
			zone.controller = self


# 조사(PlayerInteract)와 트리거 구역(TriggerZone)이 부른다. 장면이 필요하면 덮어쓴다.
func on_interact(_id: String) -> void:
	pass


func on_zone_entered(_zone_id: String) -> void:
	pass


func on_zone_exited(_zone_id: String) -> void:
	pass


func _alive(token: int) -> bool:
	return is_inside_tree() and token == _token


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds, false).timeout


# 다음 장면으로. next_scene이 비어 있으면 끝 화면.
func go_next(end_text_id := "end_prototype") -> void:
	finished.emit()
	if next_scene != "":
		get_tree().change_scene_to_file(next_scene)
		return
	hud.show_end_panel(Lines.ui(end_text_id), Lines.ui("button_restart"))


func _on_restart() -> void:
	get_tree().change_scene_to_file("res://ui/title_menu.tscn")


# ---------- 디버그 (테스트 전용) ----------

func _unhandled_input(event: InputEvent) -> void:
	if debug_enabled and event.is_action_pressed("debug_next"):
		debug_skip()


func debug_skip() -> void:
	pass
