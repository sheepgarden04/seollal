# 자동 로드 이름: Settings
# 조작·자막·소리 설정. user://settings.cfg 에 저장한다 (진행 저장과 별개, 화면 스타일과 같은 파일).
# 화면 스타일과 품질은 GraphicsStyle이 맡는다.
extends Node

signal changed

const DEFAULTS := {
	"camera_sensitivity": 1.0,   # 0.4 ~ 2.0 배
	"invert_y": false,
	"head_bob": true,
	"subtitle_size": 1,        # 0 작게 / 1 보통 / 2 크게
	"subtitle_backdrop": true, # 자막 뒤 반투명 띠
	"volume_master": 0.9,
	"volume_ambience": 0.8,
	"volume_sfx": 0.9,
	"show_fps": false,
}
const SUBTITLE_SIZES := [20, 26, 34]

var settings_path := "user://settings.cfg"   # 테스트는 다른 파일을 쓴다
var values: Dictionary = DEFAULTS.duplicate()


func _ready() -> void:
	load_settings()


func load_settings() -> void:
	values = DEFAULTS.duplicate()
	var cfg := ConfigFile.new()
	if cfg.load(settings_path) == OK:
		for key in DEFAULTS:
			var v: Variant = cfg.get_value("settings", key, DEFAULTS[key])
			if typeof(v) == typeof(DEFAULTS[key]) or (typeof(DEFAULTS[key]) == TYPE_FLOAT and typeof(v) == TYPE_INT):
				values[key] = v
	_apply_audio()
	changed.emit()


func get_value(key: String) -> Variant:
	return values.get(key, DEFAULTS.get(key))


func set_value(key: String, value: Variant, save := true) -> void:
	if not DEFAULTS.has(key):
		push_warning("Settings: 없는 설정 '%s'" % key)
		return
	if typeof(DEFAULTS[key]) == TYPE_FLOAT:
		value = float(value)
	elif typeof(DEFAULTS[key]) == TYPE_INT:
		value = int(value)
	values[key] = value
	_apply_audio()
	if save:
		var cfg := ConfigFile.new()
		cfg.load(settings_path)
		cfg.set_value("settings", key, value)
		cfg.save(settings_path)
	changed.emit()


func subtitle_font_size() -> int:
	return SUBTITLE_SIZES[clampi(int(get_value("subtitle_size")), 0, SUBTITLE_SIZES.size() - 1)]


func _apply_audio() -> void:
	for pair in [["Master", "volume_master"], ["Ambience", "volume_ambience"], ["Fire", "volume_ambience"], ["SFX", "volume_sfx"]]:
		var bus := AudioServer.get_bus_index(pair[0])
		if bus != -1:
			var v: float = clampf(float(values[pair[1]]), 0.0, 1.0)
			AudioServer.set_bus_volume_db(bus, linear_to_db(maxf(v, 0.0001)))
