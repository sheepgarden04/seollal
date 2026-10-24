# 할머니 댁 (모든 날 재사용) + 대문 앞 골목 한 구간.
# 날마다 달라지는 것은 조명 프리셋, 소품 보이기·숨기기, 인물 배치뿐이다. (노션 「프로젝트 구조 v2」)
# 자식 구성은 tools/build_scenes.gd 가 만든다:
#   WorldEnvironment, Moon, Geometry, Lights(그룹 interior_lights), Props, Markers, Zones, Audio
class_name House
extends Node3D

const PRESETS := {
	# 엷은 겨울 낮
	"day_snow": {
		"background": Color(0.72, 0.77, 0.83), "ambient": Color(0.85, 0.88, 0.92), "ambient_energy": 0.8,
		"moon_color": Color(1.0, 0.97, 0.92), "moon_energy": 1.05, "interior_lights": false, "fog_density": 0.006, "fog_color": Color(0.74, 0.78, 0.84),
	},
	# 푸른 어둠 + 안쪽 노란 불빛 (1일차 저녁)
	"dusk": {
		"background": Color(0.05, 0.07, 0.14), "ambient": Color(0.22, 0.27, 0.42), "ambient_energy": 0.35,
		"moon_color": Color(0.55, 0.62, 0.85), "moon_energy": 0.25, "interior_lights": true, "fog_density": 0.02, "fog_color": Color(0.1, 0.12, 0.2),
	},
	# 거의 검음, 달빛 반사하는 눈
	"night": {
		"background": Color(0.01, 0.012, 0.02), "ambient": Color(0.12, 0.14, 0.22), "ambient_energy": 0.18,
		"moon_color": Color(0.6, 0.66, 0.85), "moon_energy": 0.12, "interior_lights": true, "fog_density": 0.035, "fog_color": Color(0.03, 0.035, 0.06),
	},
	# 마지막 밤, 멀리 횃불
	"ritual": {
		"background": Color(0.03, 0.015, 0.01), "ambient": Color(0.3, 0.16, 0.08), "ambient_energy": 0.2,
		"moon_color": Color(0.6, 0.5, 0.45), "moon_energy": 0.08, "interior_lights": false, "fog_density": 0.03, "fog_color": Color(0.08, 0.04, 0.03),
	},
}

const AMBIENCE_BUS := "Ambience"

var current_preset := ""

# 발소리용 마루 바닥 (x0, z0, x1, z1)
const WOOD_FLOORS := [Rect2(0, -4, 14, 5), Rect2(14, 6, 4, 4)]


func _ready() -> void:
	add_to_group("house")


func floor_kind(pos: Vector3) -> String:
	for r in WOOD_FLOORS:
		if (r as Rect2).has_point(Vector2(pos.x, pos.z)):
			return "wood"
	return "snow"


# 건넛방 TV (밤에는 끈다)
func set_tv(on: bool) -> void:
	var tv := get_node_or_null("Audio/TV") as AudioStreamPlayer3D
	if tv:
		if on and not tv.playing:
			tv.play()
		elif not on:
			tv.stop()


func apply_preset(preset_name: String) -> bool:
	if not PRESETS.has(preset_name):
		push_warning("House: 없는 조명 프리셋 '%s'" % preset_name)
		return false
	var p: Dictionary = PRESETS[preset_name]
	var env: Environment = $WorldEnvironment.environment
	env.background_color = p["background"]
	env.ambient_light_color = p["ambient"]
	env.ambient_light_energy = p["ambient_energy"]
	env.fog_light_color = p["fog_color"]
	GraphicsStyle.set_base_fog(env, p["fog_density"])   # 화면 스타일의 안개 배율을 곱한다
	var moon: DirectionalLight3D = $Moon
	moon.light_color = p["moon_color"]
	moon.light_energy = p["moon_energy"]
	for light in get_tree().get_nodes_in_group("interior_lights"):
		if is_ancestor_of(light):
			light.visible = p["interior_lights"]
	current_preset = preset_name
	return true


# 두 프리셋 사이 (해가 기우는 오후: day_snow → dusk). t = 0이면 a, 1이면 b.
func apply_preset_blend(a: String, b: String, t: float) -> bool:
	if not PRESETS.has(a) or not PRESETS.has(b):
		return false
	var pa: Dictionary = PRESETS[a]
	var pb: Dictionary = PRESETS[b]
	t = clampf(t, 0.0, 1.0)
	var env: Environment = $WorldEnvironment.environment
	env.background_color = (pa["background"] as Color).lerp(pb["background"], t)
	env.ambient_light_color = (pa["ambient"] as Color).lerp(pb["ambient"], t)
	env.ambient_light_energy = lerpf(pa["ambient_energy"], pb["ambient_energy"], t)
	env.fog_light_color = (pa["fog_color"] as Color).lerp(pb["fog_color"], t)
	GraphicsStyle.set_base_fog(env, lerpf(pa["fog_density"], pb["fog_density"], t))
	var moon: DirectionalLight3D = $Moon
	moon.light_color = (pa["moon_color"] as Color).lerp(pb["moon_color"], t)
	moon.light_energy = lerpf(pa["moon_energy"], pb["moon_energy"], t)
	var lights_on: bool = pb["interior_lights"] if t >= 0.5 else pa["interior_lights"]
	for light in get_tree().get_nodes_in_group("interior_lights"):
		if is_ancestor_of(light):
			light.visible = lights_on
	current_preset = b if t >= 1.0 else (a if t <= 0.0 else "%s>%s" % [a, b])
	return true


# 그날 쓰는 조사 대상을 켠다 (2일차 물건은 1일차에 조사 안내가 뜨지 않게 꺼 두었다)
func activate_day(day: Variant) -> void:
	var tag := str(day)
	# 날짜에만 있는 풍경 (예: 3일차 잔치 준비). only_day는 "3,4"처럼 여러 날을 쓸 수 있다.
	for node in get_tree().get_nodes_in_group("day_scenery"):
		if is_ancestor_of(node):
			_set_scenery_visible(node, tag in str(node.get_meta("only_day", "")).split(","))
	for body in $Props.get_children():
		if not body.has_meta("day_interact_id"):
			continue
		var on := str(body.get_meta("day")) == tag
		if on:
			body.set_meta("interact_id", body.get_meta("day_interact_id"))
			body.set_meta("interact_label_id", body.get_meta("day_label_id"))
		else:
			if body.has_meta("interact_id"):
				body.remove_meta("interact_id")
			if body.has_meta("interact_label_id"):
				body.remove_meta("interact_label_id")
		if body.has_meta("only_day"):
			body.visible = str(body.get_meta("only_day")) == tag
			for child in body.get_children():
				if child is CollisionShape3D:
					child.set_deferred("disabled", not body.visible)


func _set_scenery_visible(node: Node3D, on: bool) -> void:
	node.visible = on
	for shape in node.find_children("*", "CollisionShape3D", true, false):
		shape.set_deferred("disabled", not on)


# 조사한 물건을 다시 조사하지 못하게 한다
func deactivate_prop(prop_name: String) -> void:
	var body := $Props.get_node_or_null(prop_name)
	if body:
		if body.has_meta("interact_id"):
			body.remove_meta("interact_id")
		if body.has_meta("interact_label_id"):
			body.remove_meta("interact_label_id")


# 플레이어가 지금 그 구역 안에 서 있나 (구역 안에서 조건이 바뀌면 들어오는 신호가 다시 오지 않는다)
func body_in_zone(zone_id: String, body: Node3D) -> bool:
	for zone in zones():
		if zone.zone_id == zone_id and (zone as Area3D).overlaps_body(body):
			return true
	return false


func marker(marker_name: String) -> Marker3D:
	return $Markers.get_node(marker_name) as Marker3D


func zones() -> Array:
	return $Zones.get_children()


func prop(prop_name: String) -> Node3D:
	return $Props.get_node(prop_name) as Node3D


# 부엌 뒷문 밖 사립문 (마지막 밤에만 연다)
func set_back_gate(open: bool) -> void:
	var gate := prop("BackGate")
	gate.visible = not open
	for child in gate.get_children():
		if child is CollisionShape3D:
			child.set_deferred("disabled", open)


# 산 입구 금줄 (3일차부터 넘을 수 있다)
func set_rope_open(open: bool) -> void:
	var block := get_node_or_null("Geometry/Village/MountainEntrance/RopeBlock")
	if block:
		for body in block.get_children():
			for shape in body.get_children():
				if shape is CollisionShape3D:
					shape.set_deferred("disabled", open)
	var rope := get_node_or_null("Geometry/Village/MountainEntrance/Rope") as Node3D
	if rope:
		rope.visible = not open


# 당집 횃불 (마지막 밤)
func set_torches(on: bool) -> void:
	for flame in get_tree().get_nodes_in_group("torch_flames"):
		if not is_ancestor_of(flame):
			continue
		var mi := flame as MeshInstance3D
		var lit := StandardMaterial3D.new()
		lit.albedo_color = Color(1.0, 0.55, 0.2)
		lit.emission_enabled = true
		lit.emission = Color(1.0, 0.5, 0.15)
		lit.emission_energy_multiplier = 3.0 if on else 0.0
		mi.material_override = lit if on else null
		var light := mi.get_node_or_null("TorchLight") as OmniLight3D
		if on and light == null:
			light = OmniLight3D.new()
			light.name = "TorchLight"
			light.light_color = Color(1.0, 0.55, 0.25)
			light.light_energy = 1.4
			light.omni_range = 7.0
			light.set_script(load("res://spaces/fire_light.gd"))
			mi.add_child(light)
		if light:
			light.visible = on


func open_gate() -> void:
	var gate := prop("Gate")
	gate.visible = false
	for child in gate.get_children():
		if child is CollisionShape3D:
			child.set_deferred("disabled", true)


func close_gate() -> void:
	var gate := prop("Gate")
	gate.visible = true
	for child in gate.get_children():
		if child is CollisionShape3D:
			child.set_deferred("disabled", false)


func gate_is_open() -> bool:
	return not prop("Gate").visible


func play_broadcast() -> void:
	var chime := get_node_or_null("Audio/Broadcast") as AudioStreamPlayer3D
	if chime and chime.stream:
		chime.play()


# 굿 소리. 끌 때는 뚝 끊는다 (소리가 그치는 순간이 무섭다).
func set_gut(on: bool) -> void:
	var gut := get_node_or_null("Audio/Gut") as AudioStreamPlayer3D
	if gut == null or gut.stream == null:
		return
	if on and not gut.playing:
		gut.play()
	elif not on:
		gut.stop()


func is_gut_playing() -> bool:
	var gut := get_node_or_null("Audio/Gut") as AudioStreamPlayer3D
	return gut != null and gut.playing


func play_bell() -> void:
	var bell: AudioStreamPlayer3D = $Audio/Bell
	if bell.stream:
		bell.play()


# 아궁이 불 소리(Fire 버스)만 남기고 배경 소리를 끊는다 — 할아버지가 돌아보는 순간
func set_ambience_muted(muted: bool) -> void:
	var index := AudioServer.get_bus_index(AMBIENCE_BUS)
	if index != -1:
		AudioServer.set_bus_mute(index, muted)


func ambience_muted() -> bool:
	var index := AudioServer.get_bus_index(AMBIENCE_BUS)
	return index != -1 and AudioServer.is_bus_mute(index)


# 문풍지 너머로 손전등 빛이 지나간다 (1일차 밤, 친구가 두 번째로 나갈 때)
func sweep_flashlight(seconds: float = 2.5) -> void:
	var light: SpotLight3D = $Lights/Flashlight
	var from := marker("Flashlight_From").global_position
	var to := marker("Flashlight_To").global_position
	light.global_position = from
	light.visible = true
	var t := create_tween()
	t.tween_property(light, "global_position", to, seconds)
	await t.finished
	light.visible = false


func set_light(light_name: String, on: bool) -> void:
	var light := get_node_or_null("Lights/" + light_name) as Light3D
	if light:
		light.visible = on


# 집 안 불이 몇 번 깜빡이다 꺼진다 (마지막 밤, 굿 소리가 그친 순간). on=true면 다시 켠다.
const HOUSE_LAMPS := ["DaecheongLamp", "AnbangLamp", "GeonneonLamp", "SarangLamp", "GateLamp"]

func flicker_house_lights(on: bool) -> Tween:
	var lamps: Array = []
	for n in HOUSE_LAMPS:
		var l := get_node_or_null("Lights/" + n) as Light3D
		if l:
			lamps.append(l)
	var t := create_tween()
	for k in (0 if on else 3):
		t.tween_callback(func() -> void: for l in lamps: l.visible = false)
		t.tween_interval(0.08 + k * 0.05)
		t.tween_callback(func() -> void: for l in lamps: l.visible = true)
		t.tween_interval(0.15)
	t.tween_callback(func() -> void: for l in lamps: l.visible = on)
	return t


# 구멍가게 주인이 커튼을 내린다
func lower_store_curtain(seconds: float = 1.2) -> Tween:
	var curtain := prop("StoreCurtain")
	curtain.visible = true
	var t := create_tween()
	t.tween_property(curtain, "scale:y", 1.0, seconds).from(0.05)
	return t
