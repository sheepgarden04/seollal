# 회색 상자 단계의 씬 파일을 코드로 만든다. 사람이 손으로 .tscn을 고쳐도 되지만,
# 배치를 크게 바꿀 때는 이 파일을 고치고 다시 실행하는 편이 안전하다.
#   godot --headless -s tools/build_scenes.gd
# 만드는 것: project.godot 설정(자동 로드·입력·메인 씬), default_bus_layout.tres,
#   characters/person.tscn, characters/grandpa.tscn, systems/player.tscn,
#   spaces/house.tscn, spaces/car.tscn, scenes/day1_car·day1_arrival·day1_evening·day1_night.tscn, ui/title_menu.tscn
# 배치 기준: 노션 「공간 설계 — 할머니 댁과 마을 (제안)」, 「프로토타입 대본 — 1일차 저녁 (제안)」
# 좌표: 1 = 1m, -Z = 북쪽(뒷산), +Z = 남쪽(대문·골목), 바닥 y = 0
extends SceneTree

const WALL_H := 2.6
const FENCE_H := 1.45   # 시골 돌담은 가슴~어깨 높이 (눈높이 1.55에서 너머가 살짝 보인다)
const ALLEY_HIGH_H := 2.0   # 골목 서쪽(무당집 마당) 담만 높다: 담장 틈으로만 들여다볼 수 있게
const T := 0.15   # 벽 두께

var _materials := {}
var _pines: Array = []   # 모아 두었다가 _flush_pines로 한 번에 그린다


func _initialize() -> void:
	# 자동 로드가 project.godot에 없으면 스크립트를 읽을 수 없으므로, 설정만 저장하고 한 번 더 실행하게 한다
	var first_run := not ProjectSettings.has_setting("autoload/GameProgress") or not ProjectSettings.has_setting("autoload/GraphicsStyle") or not ProjectSettings.has_setting("autoload/Settings")
	_setup_project()
	if first_run:
		print("build_scenes: project.godot 설정을 저장했습니다. 같은 명령을 한 번 더 실행하세요.")
		quit()
		return
	_save_bus_layout()
	_save(_build_person("res://characters/person.gd"), "res://characters/person.tscn")
	_save(_build_person("res://characters/grandpa.gd"), "res://characters/grandpa.tscn")
	_save(_build_player(), "res://systems/player.tscn")
	_save(_build_house(), "res://spaces/house.tscn")
	_save(_build_car(), "res://spaces/car.tscn")
	_save(_build_title(), "res://ui/title_menu.tscn")
	_save(_build_day1_car(), "res://scenes/day1_car.tscn")
	_save(_build_day1_arrival(), "res://scenes/day1_arrival.tscn")
	_save(_build_day1_evening(), "res://scenes/day1_evening.tscn")
	_save(_build_day1_night(), "res://scenes/day1_night.tscn")
	_save(_build_day2_village(), "res://scenes/day2_village.tscn")
	_save(_build_day2_night(), "res://scenes/day2_night.tscn")
	_save(_build_day3(), "res://scenes/day3.tscn")
	_save(_build_last_night(), "res://scenes/last_night.tscn")
	_save(_build_epilogue(), "res://scenes/epilogue.tscn")
	print("build_scenes: 완료")
	quit()


# ---------- 프로젝트 설정 ----------

func _setup_project() -> void:
	var ps := ProjectSettings
	ps.set_setting("application/config/name", "설날 규칙 괴담 (가제)")
	ps.set_setting("application/config/description", "2004년 설날, 할머니 댁과 시골 마을의 규칙 괴담")
	ps.set_setting("application/run/main_scene", "res://ui/title_menu.tscn")
	ps.set_setting("application/config/features", PackedStringArray(["4.7", "Mobile"]))
	ps.set_setting("application/config/icon", "res://icon.svg")
	ps.set_setting("rendering/renderer/rendering_method", "mobile")
	ps.set_setting("display/window/size/viewport_width", 1280)
	ps.set_setting("display/window/size/viewport_height", 720)
	ps.set_setting("display/window/stretch/mode", "canvas_items")
	ps.set_setting("display/window/stretch/aspect", "expand")
	# 한글 글꼴을 고정한다 (기기마다 다른 시스템 글꼴 대신). tools/subset_font.py로 만든다.
	ps.set_setting("gui/theme/custom_font", "res://art/fonts/NotoSansKR-Medium.ttf")   # iPad 4:3에서 검은 띠 없이
	ps.set_setting("autoload/Lines", "*res://autoload/lines.gd")
	ps.set_setting("autoload/Notebook", "*res://autoload/notebook.gd")
	ps.set_setting("autoload/GameProgress", "*res://autoload/game_progress.gd")
	ps.set_setting("autoload/GraphicsStyle", "*res://autoload/graphics_style.gd")
	ps.set_setting("autoload/Settings", "*res://autoload/settings.gd")
	ps.set_setting("autoload/AnomalyManager", "*res://autoload/anomaly_manager.gd")
	var actions := {
		"move_forward": [KEY_W, KEY_UP],
		"move_back": [KEY_S, KEY_DOWN],
		"move_left": [KEY_A, KEY_LEFT],
		"move_right": [KEY_D, KEY_RIGHT],
		"interact": [KEY_E],
		"notebook": [KEY_TAB],
		"debug_next": [KEY_F1],
		"graphics_style": [KEY_G],
		"pause": [KEY_ESCAPE, KEY_P],
	}
	for action in actions:
		var events: Array = []
		for key in actions[action]:
			var ev := InputEventKey.new()
			ev.physical_keycode = key
			events.append(ev)
		ps.set_setting("input/" + action, {"deadzone": 0.5, "events": events})
	var err := ps.save()
	if err != OK:
		push_error("project.godot 저장 실패: %s" % error_string(err))


func _save_bus_layout() -> void:
	# Ambience: 배경음 (할아버지가 돌아보는 순간 끊긴다) / Fire: 아궁이 / SFX: 방울 등
	for bus_name in ["Ambience", "Fire", "SFX"]:
		if AudioServer.get_bus_index(bus_name) == -1:
			AudioServer.add_bus()
			var i := AudioServer.bus_count - 1
			AudioServer.set_bus_name(i, bus_name)
			AudioServer.set_bus_send(i, "Master")
	ResourceSaver.save(AudioServer.generate_bus_layout(), "res://default_bus_layout.tres")


# ---------- 인물 ----------

# 최종본에 가까운 모델 부품(Blender, tools/blender/)이 있으면 기본 도형 대신 붙인다.
# 관절은 그대로라 고개 돌리기·걷기·가리키기·앉기 코드가 바뀌지 않는다.
func _attach_model_parts(root: Node3D, dir: String) -> void:
	if not ResourceLoader.exists(dir + "torso.glb"):
		return
	var j: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(dir + "joints.json"))
	var v := func(key: String) -> Vector3:
		var a: Array = j[key]
		return Vector3(a[0], a[1], a[2])
	var put := func(parent: Node, file: String, node_name := "Model") -> Node3D:
		var inst: Node3D = (load(dir + file) as PackedScene).instantiate()
		inst.name = node_name
		_add(parent, inst, root)
		return inst
	var torso_at: Vector3 = v.call("torso")
	var body: MeshInstance3D = root.get_node("Body")
	body.mesh = null
	body.position = torso_at
	put.call(body, "torso.glb")
	var head: Node3D = root.get_node("Head")
	for n in ["HeadMesh", "Face", "Neck"]:
		var old := head.get_node_or_null(n)
		if old:
			head.remove_child(old)
			old.free()
	head.position = v.call("head")
	put.call(head, "head.glb")
	for side in ["L", "R"]:
		var arm: Node3D = body.get_node("Arm" + side)
		var am := arm.get_node("Mesh")
		arm.remove_child(am)
		am.free()
		arm.rotation_degrees.z = 0.0
		arm.position = (v.call("arm_" + side.to_lower()) as Vector3) - torso_at   # 어깨 관절 (몸통 기준)
		put.call(arm, "arm_%s.glb" % side.to_lower())
		var leg: Node3D = root.get_node("Legs/Leg" + side)
		var lm := leg.get_node("Mesh")
		leg.remove_child(lm)
		lm.free()
		leg.position = v.call("leg_" + side.to_lower())   # 엉덩이 관절
		put.call(leg, "leg_%s.glb" % side.to_lower())
	var seated: Node3D = put.call(root, "seated_legs.glb", "SeatedLegs")
	seated.visible = false
	# person.gd가 자세를 바꿀 때 쓰는 관절 높이 (기본 도형 사람과 키·비율이 다르다)
	var sit: Dictionary = j["sit"]
	root.set_meta("has_model", true)
	root.set_meta("stand_body", torso_at)
	root.set_meta("stand_head", v.call("head"))
	root.set_meta("sit_body", Vector3(torso_at.x, sit["torso_above_floor"], torso_at.z))
	root.set_meta("sit_head", Vector3(torso_at.x, sit["head_above_floor"], (v.call("head") as Vector3).z))


# 뼈대·애니메이션이 든 모델 하나(Meshy)로 사람을 만든다. 기본 도형은 다 지우고 관절 노드(Body·Head·Legs)는
# 빈 노드로 남긴다(고개 돌리기·대화가 Head를 쓴다). 모델은 +Z를 보고 있어서 180도 돌려 붙인다.
func _attach_rig(root: Node3D, path: String) -> void:
	var body: MeshInstance3D = root.get_node("Body")
	body.mesh = null
	for side in ["L", "R"]:
		for joint in [body.get_node("Arm" + side), root.get_node("Legs/Leg" + side)]:
			var mesh := (joint as Node).get_node_or_null("Mesh")
			if mesh:
				joint.remove_child(mesh)
				mesh.free()
	var head: Node3D = root.get_node("Head")
	for n in ["HeadMesh", "Face", "Neck"]:
		var old := head.get_node_or_null(n)
		if old:
			head.remove_child(old)
			old.free()
	var rig: Node3D = (load(path) as PackedScene).instantiate()
	rig.name = "Rig"
	rig.rotation_degrees.y = 180.0
	_add(root, rig, root)
	root.set_meta("has_model", true)
	root.set_meta("rigged", true)


func _build_person(script_path: String) -> Node3D:
	var root := Node3D.new()
	root.name = "Grandpa" if script_path.ends_with("grandpa.gd") else "Person"
	root.set_script(load(script_path))

	var body := MeshInstance3D.new()
	body.name = "Body"   # 몸통 (서 있을 때 허리 0.55m ~ 어깨). 다리는 Legs
	var capsule := CapsuleMesh.new()
	capsule.radius = 0.24
	capsule.height = 1.0
	body.mesh = capsule
	body.position.y = 1.05
	_add(root, body, root)
	# 다리: 서 있을 때만 보인다 (앉거나 누우면 몸통·이불이 가린다). 바지 색은 person.gd가 칠한다.
	var legs := Node3D.new()
	legs.name = "Legs"
	_add(root, legs, root)
	for side in [-1, 1]:
		# 관절(엉덩이)을 축으로 흔들 수 있게: LegL(엉덩이) → Mesh(다리) → Shoe
		var leg := Node3D.new()
		leg.name = "LegL" if side < 0 else "LegR"
		leg.position = Vector3(0.11 * side, 0.69, 0)
		_add(legs, leg, root)
		var leg_mi := MeshInstance3D.new()
		leg_mi.name = "Mesh"
		var leg_mesh := CylinderMesh.new()
		leg_mesh.top_radius = 0.095
		leg_mesh.bottom_radius = 0.075
		leg_mesh.height = 0.66
		leg_mi.mesh = leg_mesh
		leg_mi.position = Vector3(0, -0.33, 0)
		_add(leg, leg_mi, root)
		var shoe := MeshInstance3D.new()
		shoe.name = "Shoe"
		var shoe_mesh := BoxMesh.new()
		shoe_mesh.size = Vector3(0.12, 0.07, 0.24)
		shoe.mesh = shoe_mesh
		shoe.position = Vector3(0, -0.33, -0.04)
		_add(leg_mi, shoe, root)

	# 팔: 몸통(Body)에 붙어 있어서 앉거나 누우면 같이 움직인다. ArmL(어깨) → Mesh(팔) → Hand. 색은 person.gd가 칠한다.
	for side in [-1, 1]:
		var arm := Node3D.new()
		arm.name = "ArmL" if side < 0 else "ArmR"
		arm.position = Vector3(0.275 * side, 0.44, 0.0)
		arm.rotation_degrees.z = 6.0 * side
		_add(body, arm, root)
		var arm_mi := MeshInstance3D.new()
		arm_mi.name = "Mesh"
		var arm_mesh := CapsuleMesh.new()
		arm_mesh.radius = 0.065
		arm_mesh.height = 0.64
		arm_mi.mesh = arm_mesh
		arm_mi.position = Vector3(0, -0.32, 0)
		_add(arm, arm_mi, root)
		var hand := MeshInstance3D.new()
		hand.name = "Hand"
		var hand_mesh := SphereMesh.new()
		hand_mesh.radius = 0.05
		hand_mesh.height = 0.11
		hand.mesh = hand_mesh
		hand.position.y = -0.34
		_add(arm_mi, hand, root)

	var head := Node3D.new()
	head.name = "Head"
	head.position.y = 1.62
	_add(root, head, root)
	var head_mesh := MeshInstance3D.new()
	head_mesh.name = "HeadMesh"
	var sphere := SphereMesh.new()
	sphere.radius = 0.135
	sphere.height = 0.3
	head_mesh.mesh = sphere
	_add(head, head_mesh, root)
	var neck := MeshInstance3D.new()
	neck.name = "Neck"
	var neck_mesh := CylinderMesh.new()
	neck_mesh.top_radius = 0.055
	neck_mesh.bottom_radius = 0.065
	neck_mesh.height = 0.14
	neck.mesh = neck_mesh
	neck.position.y = -0.16
	_add(head, neck, root)
	# 얼굴: 눈·눈썹·코·입·귀. 얼굴 방향이 멀리서도 보여야 한다 (고개 훽, 말없이 쳐다보기).
	# 일부러 단순하고 표정이 없다 — 칠라스 아트풍의 무표정 (레퍼런스: 결정 로그 2026-10-16)
	var face := Node3D.new()
	face.name = "Face"
	_add(head, face, root)
	var dark := _mat(Color(0.05, 0.04, 0.04))
	for side in [-1, 1]:
		var eye := MeshInstance3D.new()
		eye.name = "EyeL" if side < 0 else "EyeR"
		var eye_mesh := SphereMesh.new()
		eye_mesh.radius = 0.019
		eye_mesh.height = 0.03
		eye.mesh = eye_mesh
		eye.position = Vector3(0.047 * side, 0.025, -0.118)
		eye.material_override = dark
		_add(face, eye, root)
		var brow := MeshInstance3D.new()
		brow.name = "BrowL" if side < 0 else "BrowR"
		var brow_mesh := BoxMesh.new()
		brow_mesh.size = Vector3(0.05, 0.012, 0.012)
		brow.mesh = brow_mesh
		brow.position = Vector3(0.048 * side, 0.062, -0.122)
		brow.material_override = dark
		_add(face, brow, root)
		var ear := MeshInstance3D.new()
		ear.name = "EarL" if side < 0 else "EarR"
		var ear_mesh := SphereMesh.new()
		ear_mesh.radius = 0.028
		ear_mesh.height = 0.07
		ear.mesh = ear_mesh
		ear.position = Vector3(0.133 * side, 0.0, 0.0)
		ear.set_meta("skin", true)
		_add(face, ear, root)
	var nose := MeshInstance3D.new()
	nose.name = "Nose"
	var nose_mesh := PrismMesh.new()
	nose_mesh.size = Vector3(0.035, 0.06, 0.035)
	nose.mesh = nose_mesh
	nose.position = Vector3(0, -0.012, -0.13)
	nose.set_meta("skin", true)
	_add(face, nose, root)
	var mouth := MeshInstance3D.new()
	mouth.name = "Mouth"
	var mouth_mesh := BoxMesh.new()
	mouth_mesh.size = Vector3(0.055, 0.009, 0.01)
	mouth.mesh = mouth_mesh
	mouth.position = Vector3(0, -0.07, -0.12)
	mouth.material_override = _mat(Color(0.28, 0.14, 0.13))
	_add(face, mouth, root)

	var hitbox := StaticBody3D.new()
	hitbox.name = "Hitbox"
	hitbox.collision_layer = 2   # 사람: 플레이어는 지나간다(골목에서 친구에게 막히지 않게), 광선은 맞는다
	hitbox.collision_mask = 0
	_add(root, hitbox, root)
	var shape := CollisionShape3D.new()
	shape.name = "Shape"
	var cap_shape := CapsuleShape3D.new()
	cap_shape.radius = 0.3
	cap_shape.height = 1.75
	shape.shape = cap_shape
	shape.position.y = 0.875
	_add(hitbox, shape, root)
	if script_path.ends_with("grandpa.gd"):
		if ResourceLoader.exists("res://art/characters/grandpa_meshy/grandpa.glb"):
			_attach_rig(root, "res://art/characters/grandpa_meshy/grandpa.glb")
		else:
			_attach_model_parts(root, "res://art/characters/grandpa/")
	return root


# ---------- 플레이어 ----------

func _build_player() -> CharacterBody3D:
	var root := CharacterBody3D.new()
	root.name = "Player"
	root.set_script(load("res://systems/player.gd"))
	var shape := CollisionShape3D.new()
	shape.name = "Shape"
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.28
	capsule.height = 1.7
	shape.shape = capsule
	shape.position.y = 0.85
	_add(root, shape, root)
	var camera := Camera3D.new()
	camera.name = "Camera3D"
	camera.position.y = 1.55
	camera.fov = 70
	camera.near = 0.05
	_add(root, camera, root)
	var interact := RayCast3D.new()
	interact.name = "Interact"
	interact.set_script(load("res://systems/player_interact.gd"))
	_add(camera, interact, root)
	var gaze := RayCast3D.new()
	gaze.name = "GazeTalk"
	gaze.set_script(load("res://systems/gaze_talk.gd"))
	_add(camera, gaze, root)
	return root


# ---------- 할머니 댁 + 골목 ----------

func _build_house() -> Node3D:
	var root := Node3D.new()
	root.name = "House"
	root.set_script(load("res://spaces/house.gd"))

	var world := WorldEnvironment.new()
	world.name = "WorldEnvironment"
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.fog_enabled = true
	env.fog_light_color = Color(0.1, 0.12, 0.2)
	world.environment = env
	_add(root, world, root)

	var moon := DirectionalLight3D.new()
	moon.name = "Moon"
	moon.rotation_degrees = Vector3(-50, 30, 0)
	moon.shadow_enabled = true
	_add(root, moon, root)

	var geo := Node3D.new()
	geo.name = "Geometry"
	_add(root, geo, root)
	_build_geometry(geo, root)

	var lights := Node3D.new()
	lights.name = "Lights"
	_add(root, lights, root)
	_omni(lights, root, "DaecheongLamp", Vector3(7, 2.3, -2.0), Color(1.0, 0.8, 0.55), 1.4, 7.0, true)
	_omni(lights, root, "AnbangLamp", Vector3(2, 2.3, -2.0), Color(1.0, 0.78, 0.5), 0.8, 5.0, true)
	_omni(lights, root, "GeonneonLamp", Vector3(12, 2.3, -2.0), Color(1.0, 0.78, 0.5), 0.6, 5.0, true)
	_omni(lights, root, "KitchenFluorescent", Vector3(2.0, 2.4, 3.0), Color(0.85, 0.92, 1.0), 0.45, 4.5, true)
	var fire := _omni(lights, root, "KitchenFire", Vector3(0.95, 0.55, 3.0), Color(1.0, 0.5, 0.2), 1.6, 4.0, false)
	fire.set_script(load("res://spaces/fire_light.gd"))
	_omni(lights, root, "AlleyLamp", Vector3(9.0, 2.6, 21.0), Color(1.0, 0.85, 0.6), 0.7, 7.0, false)
	_omni(lights, root, "ShamanYardLamp", Vector3(3.8, 2.2, 24.0), Color(1.0, 0.7, 0.45), 0.9, 5.0, false)
	_omni(lights, root, "StoreLight", Vector3(12.8, 2.2, 33.5), Color(0.9, 0.95, 1.0), 0.8, 4.0, false)
	_omni(lights, root, "SarangLamp", Vector3(16.0, 2.2, 8.0), Color(1.0, 0.78, 0.5), 0.7, 5.0, true)
	# 대문 등: 도착 장면에서만 켠다
	var gate_lamp := _omni(lights, root, "GateLamp", Vector3(9.0, 2.5, 11.4), Color(1.0, 0.82, 0.55), 1.3, 6.0, false)
	gate_lamp.visible = false
	_build_village_lights(lights, root)
	# 1일차 밤: 문풍지 너머로 지나가는 손전등 (평소에는 꺼져 있다)
	var flashlight := SpotLight3D.new()
	flashlight.name = "Flashlight"
	flashlight.position = Vector3(12.6, 1.2, 6.2)
	flashlight.rotation_degrees.y = -90.0   # 방 안(+X)을 비춘다
	flashlight.light_color = Color(1.0, 0.95, 0.8)
	flashlight.light_energy = 2.2
	flashlight.spot_range = 9.0
	flashlight.spot_angle = 22.0
	flashlight.shadow_enabled = true   # 벽은 막고 문풍지로만 빛이 든다
	flashlight.visible = false
	_add(lights, flashlight, root)

	var props := Node3D.new()
	props.name = "Props"
	_add(root, props, root)
	_build_props(props, root)

	var markers := Node3D.new()
	markers.name = "Markers"
	_add(root, markers, root)
	var table := Vector3(7.0, 0, -2.1)
	for m in [
		["Seat_Player", Vector3(7.0, 0, -0.85), table],
		["Seat_Friend", Vector3(6.05, 0, -1.4), table],
		["Seat_Mom", Vector3(5.9, 0, -2.5), table],
		["Seat_Grandpa", Vector3(7.0, 0, -3.2), table],   # 상석
		["Seat_Grandma", Vector3(8.1, 0, -2.6), table],
		["Seat_Dad", Vector3(8.0, 0, -1.35), table],
		["Kitchen_Grandpa", Vector3(1.6, 0, 4.0), Vector3(0.55, 0, 3.0)],   # 아궁이를 보는 뒷모습
		["Kitchen_BackDoor_Out", Vector3(-1.6, 0, 4.0), Vector3(-3, 0, 4.0)],
		["Porch_Grandma", Vector3(6.0, 0, 0.6), Vector3(6.0, 0, 5.0)],    # 대청 앞 툇마루, 마당 쪽을 본다 (불빛 아래라 보인다)
		["Gate_Friend", Vector3(9.0, 0, 13.2), Vector3(9.0, 0, 20)],
		["Yard_Chief", Vector3(4.4, 0, 23.4), Vector3(3.0, 0, 24.5)],
		["Yard_Shaman", Vector3(3.0, 0, 24.5), Vector3(4.4, 0, 23.4)],
		["Store_Owner", Vector3(12.4, 0, 33.5), Vector3(10.0, 0, 33.5)],
		["Mountain_Figure", Vector3(26.0, 0, 15.0), Vector3(9.0, 0, 15.0)],
		# 1일차 밤 (🟡 나와 친구가 같은 방 = 사랑채, 바깥 화장실)
		["Sarang_PlayerBed", Vector3(16.9, 0, 7.2), Vector3(14.0, 0, 7.6)],   # 누워서 문 쪽을 본다
		["Sarang_FriendBed", Vector3(16.6, 0, 8.7), Vector3(18.0, 0, 8.7)],   # 머리는 동쪽 벽
		["Sarang_Door_Out", Vector3(13.3, 0, 8.0), Vector3(13.0, 0, 3.0)],
		["Bathroom_Front", Vector3(16.5, 0, 3.6), Vector3(16.5, 0, 2.0)],
		["Flashlight_From", Vector3(12.6, 1.2, 6.2), Vector3(12.6, 1.2, 10.0)],
		["Flashlight_To", Vector3(12.6, 1.2, 9.8), Vector3(12.6, 1.2, 12.0)],
		# 친구가 대문 앞에서 대문 너머를 찍은 자리, 그리고 남자가 선 자리
		["Photo_Camera", Vector3(9.0, 1.45, 10.4), Vector3(9.0, 1.45, 13.0)],
		["Photo_Man", Vector3(9.0, 0, 14.6), Vector3(9.0, 0, 10.4)],
		# 1일차 도착: 대문 밖에서 내려 대문 안의 할머니·할아버지와 인사
		["Arrive_Player", Vector3(9.0, 0, 14.4), Vector3(9.0, 0, 10.0)],
		["Arrive_Mom", Vector3(8.1, 0, 13.9), Vector3(8.7, 0, 10.6)],
		["Arrive_Dad", Vector3(9.9, 0, 13.9), Vector3(9.3, 0, 10.6)],
		["Arrive_Friend", Vector3(10.0, 0, 15.1), Vector3(9.0, 0, 10.6)],
		["Arrive_Grandma", Vector3(8.6, 0, 10.6), Vector3(9.0, 0, 14.4)],
		["Arrive_Grandpa", Vector3(9.6, 0, 10.9), Vector3(9.0, 0, 14.4)],
		["Yard_Walk_A", Vector3(6.8, 0, 1.6), Vector3(6.8, 0, -1.0)],
		["Yard_Walk_B", Vector3(7.6, 0, 2.2), Vector3(7.6, 0, -1.0)],
		["Yard_Walk_C", Vector3(8.4, 0, 2.0), Vector3(8.4, 0, -1.0)],
		["Yard_Walk_D", Vector3(12.8, 0, 7.6), Vector3(14.0, 0, 8.0)],
		["Yard_Walk_E", Vector3(5.4, 0, 1.4), Vector3(5.4, 0, -1.0)],
		# 2일차 (🟡 노션 「2일차 마을 탐색 구조」)
		["Jangdok_Grandpa", Vector3(-1.9, 0, 6.6), Vector3(-30.0, 0, 6.6)],   # 뒷마당 장독대 옆, 빈집 쪽(서쪽)을 본다
		["Lane_Chief", Vector3(-38.0, 0, 42.0), Vector3(-47.5, 0, 38.0)],      # 빈집에서 나오는 길목
		["Mountain_Man", Vector3(-38.5, 0, -5.0), Vector3(-38.5, 0, 10.0)],    # 금줄 너머 산길 위
		["Day2_Start", Vector3(9.0, 0, 3.0), Vector3(9.0, 0, 10.0)],
		# 2일차 밤 · 3일차 · 마지막 밤 (🟡 노션 「2·3일차와 마지막 밤 장면 상세」)
		["Sarang_Door_In", Vector3(14.6, 0, 8.0), Vector3(17.0, 0, 8.0)],
		["Forest_Ajussi", Vector3(-38.5, 0, -8.0), Vector3(-38.5, 0, 2.0)],
		["Hideout_Ajussi", Vector3(-43.5, 0, -19.0), Vector3(-39.0, 0, -19.0)],
		["Hideout_Player", Vector3(-40.5, 0, -19.0), Vector3(-44.0, 0, -20.5)],
		["Shrine_Entry", Vector3(-38.5, 0, -26.0), Vector3(-31.0, 0, -28.0)],
		["Ritual_Friend", Vector3(-31.0, 0, -28.0), Vector3(-31.0, 0, -22.0)],
		["Ritual_V1", Vector3(-33.5, 0, -25.0), Vector3(-31.0, 0, -29.0)],
		["Ritual_V2", Vector3(-31.0, 0, -24.4), Vector3(-31.0, 0, -29.0)],
		["Ritual_V3", Vector3(-28.5, 0, -25.0), Vector3(-31.0, 0, -29.0)],
		["Ritual_V4", Vector3(-34.5, 0, -27.0), Vector3(-31.0, 0, -29.0)],
		["Ritual_Chief", Vector3(-31.0, 0, -30.6), Vector3(-31.0, 0, -24.0)],
		["Escape_Fork", Vector3(-38.5, 0, -2.0), Vector3(-38.5, 0, 10.0)],
		["Entrance_Player", Vector3(20.5, 0, 92.0), Vector3(19.5, 0, 96.0)],
		["Yard_Ajussi", Vector3(6.5, 0, 4.5), Vector3(2.0, 0, -1.0)],
		["Last_Player", Vector3(7.0, 0, -0.6), Vector3(9.0, 0, 10.0)],
		# 3일차: 마을회관 앞 잔치 준비 (엄마·아빠·할머니도 거기 있다)
		["Tent_Mom", Vector3(33.4, 0, 45.9), Vector3(33.4, 0, 42.0)],
		["Tent_Grandma", Vector3(35.0, 0, 45.7), Vector3(34.0, 0, 42.0)],
		["Tent_Dad", Vector3(24.6, 0, 43.9), Vector3(26.0, 0, 45.2)],
		# 🟡 말없이 쳐다보는 마을 사람들 (골목 끝 안길, 옆집 담 너머, 마을회관 앞)
		["Watch_AlleyEnd", Vector3(8.6, 0, 42.2), Vector3(9.0, 0, 20.0)],
		["Watch_Wall", Vector3(19.0, 0, 37.6), Vector3(9.0, 0, 42.0)],
		["Watch_Hall", Vector3(31.2, 0, 46.0), Vector3(20.0, 0, 42.0)],
		["Watch_Pot", Vector3(26.9, 0, 44.2), Vector3(26.0, 0, 45.2)],
		["Watch_Tent", Vector3(32.6, 0, 46.2), Vector3(33.4, 0, 45.0)],
	]:
		var marker := Marker3D.new()
		marker.name = m[0]
		marker.position = m[1]
		marker.rotation_degrees.y = _yaw_towards(m[1], m[2])
		_add(markers, marker, root)

	var zones := Node3D.new()
	zones.name = "Zones"
	_add(root, zones, root)
	_zone(zones, root, "daecheong", Vector3(4.2, 0, -3.8), Vector3(9.8, 2, 0.6))
	_zone(zones, root, "gate", Vector3(7.0, 0, 9.0), Vector3(11.0, 2, 11.8))
	_zone(zones, root, "alley_enter", Vector3(7.6, 0, 12.4), Vector3(10.4, 2, 14.0))
	_zone(zones, root, "alley_mid", Vector3(7.6, 0, 20.0), Vector3(10.4, 2, 22.5))
	_zone(zones, root, "store", Vector3(7.6, 0, 31.8), Vector3(10.4, 2, 35.2))
	_zone(zones, root, "return", Vector3(7.6, 0, 12.4), Vector3(10.4, 2, 17.5))
	_zone(zones, root, "yard", Vector3(5.0, 0, 2.0), Vector3(13.4, 2, 11.0))
	_zone(zones, root, "porch", Vector3(4.4, 0, 0.6), Vector3(8.0, 2, 3.6))   # 할머니 앞
	# 🟡 2일차 마을 탐색용 장소 (노션 「2일차 마을 탐색 구조」). 지금 장면에서는 쓰지 않는다.
	_zone(zones, root, "village_hall", Vector3(26, 0, 44), Vector3(34, 2, 47))
	_zone(zones, root, "empty_house", Vector3(-53, 0, 24), Vector3(-42, 2, 39))
	_zone(zones, root, "mountain_rope", Vector3(-41, 0, 2), Vector3(-36, 2, 6))
	_zone(zones, root, "village_entrance", Vector3(14, 0, 96), Vector3(26, 2, 106))
	_zone(zones, root, "forest_path", Vector3(-41, 0, -12), Vector3(-36, 2, -4))
	_zone(zones, root, "hideout", Vector3(-47, 0, -23), Vector3(-41, 2, -16))
	_zone(zones, root, "shrine", Vector3(-37, 0, -34), Vector3(-24, 2, -22))
	_zone(zones, root, "sarang", Vector3(14.1, 0, 6.1), Vector3(17.8, 2, 9.9))
	_zone(zones, root, "escape_fork", Vector3(-41, 0, -4), Vector3(-36, 2, 1))

	var audio := Node3D.new()
	audio.name = "Audio"
	_add(root, audio, root)
	var room := AudioStreamPlayer.new()
	room.name = "RoomTone"
	room.stream = load("res://audio/placeholder/room_tone_loop.wav")
	room.bus = "Ambience"
	room.volume_db = -14
	room.autoplay = true
	_add(audio, room, root)
	var fire_sound := AudioStreamPlayer3D.new()
	fire_sound.name = "Fire"
	fire_sound.stream = load("res://audio/placeholder/fire_crackle_loop.wav")
	fire_sound.bus = "Fire"
	fire_sound.position = Vector3(0.8, 0.5, 3.0)
	fire_sound.unit_size = 2.0
	fire_sound.volume_db = -6
	fire_sound.autoplay = true
	_add(audio, fire_sound, root)
	var bell := AudioStreamPlayer3D.new()
	bell.name = "Bell"
	bell.stream = load("res://audio/placeholder/bell.wav")
	bell.bus = "SFX"
	bell.position = Vector3(3.5, 1.5, 24.0)
	bell.unit_size = 6.0
	_add(audio, bell, root)
	var broadcast := AudioStreamPlayer3D.new()
	broadcast.name = "Broadcast"   # 마을회관 스피커 기둥
	broadcast.stream = load("res://audio/placeholder/broadcast_chime.wav")
	broadcast.bus = "SFX"
	broadcast.position = Vector3(23.2, 6.8, 45.6)
	broadcast.unit_size = 30.0
	broadcast.max_distance = 200.0
	_add(audio, broadcast, root)
	var gut := AudioStreamPlayer3D.new()
	gut.name = "Gut"   # 뒷산 당집의 굿 (마지막 밤에만: house.set_gut)
	gut.stream = load("res://audio/placeholder/gut_drums_loop.wav")
	gut.bus = "Ambience"
	gut.position = Vector3(-31.0, 2.0, -31.5)
	gut.unit_size = 14.0
	gut.max_distance = 160.0
	gut.volume_db = -4.0
	_add(audio, gut, root)
	var wind := AudioStreamPlayer.new()
	wind.name = "Wind"
	wind.stream = load("res://audio/placeholder/wind_loop.wav")
	wind.bus = "Ambience"
	wind.volume_db = -18
	wind.autoplay = true
	_add(audio, wind, root)
	# 대청 벽시계 (Ambience 버스: 할아버지가 돌아보는 순간 같이 멈춘다)
	var clock := AudioStreamPlayer3D.new()
	clock.name = "WallClock"
	clock.stream = load("res://audio/placeholder/clock_tick_loop.wav")
	clock.bus = "Ambience"
	clock.position = Vector3(7.0, 2.0, -3.8)
	clock.unit_size = 3.0
	clock.volume_db = -10
	clock.autoplay = true
	_add(audio, clock, root)
	# 건넛방 TV: 설 특집 방송이 벽 너머로 웅얼거린다
	var tv := AudioStreamPlayer3D.new()
	tv.name = "TV"
	tv.stream = load("res://audio/placeholder/tv_murmur_loop.wav")
	tv.bus = "Ambience"
	tv.position = Vector3(12.0, 1.0, -2.6)
	tv.unit_size = 3.5
	tv.volume_db = -12
	tv.autoplay = true
	_add(audio, tv, root)
	# 자리만 잡아 둔 소리: 실제 에셋이 정해지면 stream을 넣는다
	for placeholder in ["DogBark"]:
		var p := AudioStreamPlayer.new()
		p.name = placeholder
		p.bus = "Ambience"
		if placeholder == "DogBark":
			p.stream = load("res://audio/placeholder/dog_bark.wav")
			p.volume_db = -20
		_add(audio, p, root)
	var events := Node.new()
	events.name = "AmbientEvents"
	events.set_script(load("res://spaces/ambient_events.gd"))
	_add(audio, events, root)
	return root


func _build_geometry(geo: Node3D, owner_node: Node) -> void:
	var floor_color := Color(0.33, 0.3, 0.27)
	var wall_color := Color(0.72, 0.68, 0.6)     # 흙벽·회벽
	var wood := Color(0.42, 0.3, 0.2)            # 마루
	var fence := Color(0.5, 0.47, 0.42)          # 돌담
	var dark := Color(0.08, 0.08, 0.09)

	# 바닥: 집터 + 골목 + 무당집 마당 + 가게 + 산 아래 들판
	# 땅은 _build_village가 마을 전체에 깐다
	_box(geo, owner_node, "MaruFloor", Vector3(4, 0, -4), Vector3(10, 0.02, 0), wood, false)
	_box(geo, owner_node, "Toenmaru", Vector3(0, 0, 0), Vector3(14, 0.03, 1), wood, false)

	# 안채 (x 0~14, z -4~0): 안방 / 대청마루 / 건넛방
	_wall_x(geo, owner_node, "AnchaeBack", -4, 0, 14, wall_color)
	_wall_z(geo, owner_node, "AnchaeWest", 0, -4, 0, wall_color)
	_wall_z(geo, owner_node, "AnchaeEast", 14, -4, 0, wall_color)
	_wall_x(geo, owner_node, "AnbangFrontA", 0, 0, 1.4, wall_color)
	_wall_x(geo, owner_node, "AnbangFrontB", 0, 2.4, 4, wall_color)
	_wall_x(geo, owner_node, "GeonneonFrontA", 0, 10, 11.4, wall_color)
	_wall_x(geo, owner_node, "GeonneonFrontB", 0, 12.4, 14, wall_color)
	_wall_z(geo, owner_node, "AnbangDaecheongA", 4, -4, -2.6, wall_color)
	_wall_z(geo, owner_node, "AnbangDaecheongB", 4, -1.6, 0, wall_color)
	_wall_z(geo, owner_node, "DaecheongGeonneonA", 10, -4, -2.6, wall_color)
	_wall_z(geo, owner_node, "DaecheongGeonneonB", 10, -1.6, 0, wall_color)
	# 안채 앞면: 나무 기둥, 인방, 창호지 창 (문 자리는 비워 둔다)
	var post_mat := _tmat("wood", Color(0.42, 0.33, 0.27), 1.2)
	var fz := T * 0.5
	for px in [0.0, 1.4, 2.4, 4.0, 10.0, 11.4, 12.4, 14.0]:   # 대청 앞(4~10)은 사람이 드나들어 비운다
		_solid(geo, owner_node, "AnchaePost%d" % int(px * 10), Vector3(px - 0.1, 0, fz - 0.02), Vector3(px + 0.1, WALL_H, fz + 0.12), post_mat, false)
	_solid(geo, owner_node, "AnchaeLintel", Vector3(-0.1, WALL_H - 0.22, fz - 0.02), Vector3(14.1, WALL_H, fz + 0.1), post_mat, false)
	var window_paper := _tmat("paper_door", Color(0.95, 0.93, 0.88), 1.0)
	for wx in [[2.7, 3.7], [10.3, 11.1], [0.25, 1.15], [12.7, 13.7]]:
		_solid(geo, owner_node, "AnchaeWindow%d" % int(wx[0] * 10), Vector3(wx[0], 1.0, fz), Vector3(wx[1], 1.85, fz + 0.03), window_paper, false)
		_solid(geo, owner_node, "AnchaeWindowFrame%d" % int(wx[0] * 10), Vector3(wx[0] - 0.05, 0.95, fz - 0.01), Vector3(wx[1] + 0.05, 1.9, fz + 0.015), post_mat, false)
	_box(geo, owner_node, "AnchaeRoof", Vector3(-0.3, WALL_H, -4.3), Vector3(14.3, WALL_H + 0.2, 1.3), dark, false)
	var tile := _tmat("roof_tile", Color(0.95, 0.95, 0.98), 1.8)
	_roof(geo, owner_node, "AnchaeRoofTile", Vector2(-1.0, -5.0), Vector2(15.0, 2.0), WALL_H + 0.2, 2.2, tile, true)

	# 부엌 (x 0~4, z 1~5): 마당 쪽 문, 서쪽 뒷문
	_wall_x(geo, owner_node, "KitchenNorth", 1, 0, 4, wall_color)
	_wall_x(geo, owner_node, "KitchenSouth", 5, 0, 4, wall_color)
	_wall_z(geo, owner_node, "KitchenWestA", 0, 1, 3.4, wall_color)
	_wall_z(geo, owner_node, "KitchenWestB", 0, 4.6, 5, wall_color)
	_wall_z(geo, owner_node, "KitchenEastA", 4, 1, 1.8, wall_color)
	_wall_z(geo, owner_node, "KitchenEastB", 4, 2.9, 5, wall_color)
	_box(geo, owner_node, "KitchenRoof", Vector3(-0.2, WALL_H, 0.9), Vector3(4.2, WALL_H + 0.2, 5.2), dark, false)
	_roof(geo, owner_node, "KitchenRoofTile", Vector2(-0.7, 1.0), Vector2(4.7, 5.6), WALL_H + 0.2, 1.4, tile, false)

	# 사랑채 (x 14~18, z 6~10): 마당 건너편, 서쪽 문
	_wall_x(geo, owner_node, "SarangNorth", 6, 14, 17.8, wall_color)
	_wall_x(geo, owner_node, "SarangSouth", 10, 14, 17.8, wall_color)
	_wall_z(geo, owner_node, "SarangWestA", 14, 6, 7.5, wall_color)
	_wall_z(geo, owner_node, "SarangWestB", 14, 8.5, 10, wall_color)
	_wall_z(geo, owner_node, "SarangEast", 17.75, 6, 10, wall_color)   # 방 안에서 바깥 돌담이 보이지 않게
	_box(geo, owner_node, "SarangRoof", Vector3(13.8, WALL_H, 5.8), Vector3(17.8, WALL_H + 0.2, 10.2), dark, false)
	_roof(geo, owner_node, "SarangRoofTile", Vector2(13.2, 5.3), Vector2(18.4, 10.7), WALL_H + 0.2, 1.5, tile, false)
	_box(geo, owner_node, "SarangLintel", Vector3(13.93, 2.0, 7.5), Vector3(14.07, WALL_H, 8.5), wall_color)
	# 문풍지 바른 방문: 지나갈 수 있고, 빛이 비친다
	var paper := _box(geo, owner_node, "SarangPaperDoor", Vector3(13.97, 0, 7.5), Vector3(14.03, 2.0, 8.5), Color(0.92, 0.88, 0.78), false)
	paper.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var paper_mat := StandardMaterial3D.new()
	paper_mat.albedo_color = Color(0.85, 0.82, 0.72)
	paper_mat.backlight_enabled = true   # 바깥 빛이 종이에 비친다
	paper_mat.backlight = Color(0.95, 0.88, 0.7)
	paper.material = paper_mat

	# 🟡 바깥 화장실 (x 15.2~17.8, z 0.4~3), 마당 쪽 문
	_wall_x(geo, owner_node, "BathroomNorth", 0.4, 15.2, 17.8, wall_color)
	_wall_z(geo, owner_node, "BathroomWest", 15.2, 0.4, 3.0, wall_color)
	_wall_z(geo, owner_node, "BathroomEast", 17.8, 0.4, 3.0, wall_color)
	_wall_x(geo, owner_node, "BathroomSouthA", 3.0, 15.2, 16.1, wall_color)
	_wall_x(geo, owner_node, "BathroomSouthB", 3.0, 16.9, 17.8, wall_color)
	_box(geo, owner_node, "BathroomRoof", Vector3(15.0, 2.3, 0.2), Vector3(18.0, 2.45, 3.2), dark, false)
	_roof(geo, owner_node, "BathroomRoofTin", Vector2(14.8, 0.0), Vector2(18.2, 3.4), 2.45, 0.6, _tmat("tin_roof_blue", Color(0.8, 0.8, 0.8), 2.0), true)

	# 담장: 집 둘레 (대문 x 8~10)
	_wall_x(geo, owner_node, "FenceNorth", -6, -3, 18, fence, FENCE_H)
	# 서쪽 담: 부엌 뒷문 앞에 작은 뒷문(사립문)이 있다. 평소엔 닫혀 있고 마지막 밤에만 열 수 있다.
	_wall_z(geo, owner_node, "FenceWestA", -3, -6, 3.3, fence, FENCE_H)
	_wall_z(geo, owner_node, "FenceWestB", -3, 4.7, 12, fence, FENCE_H)
	_wall_z(geo, owner_node, "FenceEast", 18, -6, 12, fence, FENCE_H)
	_wall_x(geo, owner_node, "FenceSouthA", 12, -3, 8, fence, FENCE_H)
	_wall_x(geo, owner_node, "FenceSouthB", 12, 10, 18, fence, FENCE_H)

	# 골목 (x 7.5~10.5, z 12~40)
	# 서쪽 담: 무당집 마당 쪽, z 23.7~23.95 에 사람이 지나갈 수 없는 틈
	_wall_z(geo, owner_node, "AlleyWestA", 7.5, 12, 23.7, fence, ALLEY_HIGH_H)
	_wall_z(geo, owner_node, "AlleyWestB", 7.5, 23.95, 40, fence, ALLEY_HIGH_H)
	# 동쪽 담: 산 아래 들판으로 트인 곳 z 14~16.5, 구멍가게 유리문 z 32.8~34.2
	_wall_z(geo, owner_node, "AlleyEastA", 10.5, 12, 14, fence, FENCE_H)
	_wall_z(geo, owner_node, "AlleyEastB", 10.5, 16.5, 31, fence, FENCE_H)
	_wall_z(geo, owner_node, "AlleyEastC", 10.5, 36, 40, fence, FENCE_H)
	# 골목 끝(z 40)은 마을 안길로 트여 있다
	# 산 아래 들판 쪽 낮은 경계 (어둠과 안개로 끝을 가린다)
	_wall_x(geo, owner_node, "FieldNorth", 14, 10.5, 30, fence, 0.6)
	_wall_x(geo, owner_node, "FieldSouth", 16.5, 10.5, 30, fence, 0.6)
	_wall_z(geo, owner_node, "FieldEnd", 30, 14, 16.5, fence, 0.6)
	# 산 아래: 어두운 솔숲 언덕 (산 아래 사람이 서는 곳 뒤)
	_roof(geo, owner_node, "MountainFoot", Vector2(28, 6), Vector2(46, 26), 0, 9, _tmat("snow", Color(0.3, 0.33, 0.38), 6.0), false)

	# 무당집 마당 (x 1~7.5, z 20~28)
	_wall_x(geo, owner_node, "ShamanNorth", 20, 1, 7.5, fence, ALLEY_HIGH_H)
	_wall_x(geo, owner_node, "ShamanSouth", 28, 1, 7.5, fence, ALLEY_HIGH_H)
	_wall_z(geo, owner_node, "ShamanWest", 1, 20, 28, fence, FENCE_H)

	# 구멍가게 (x 10.5~15, z 31~36), 골목 쪽 유리문
	_wall_x(geo, owner_node, "StoreNorth", 31, 10.5, 15, wall_color)
	_wall_x(geo, owner_node, "StoreSouth", 36, 10.5, 15, wall_color)
	_wall_z(geo, owner_node, "StoreEast", 15, 31, 36, wall_color)
	_wall_z(geo, owner_node, "StoreFrontA", 10.5, 31, 32.8, wall_color)
	_wall_z(geo, owner_node, "StoreFrontB", 10.5, 34.2, 36, wall_color)
	_box(geo, owner_node, "StoreRoof", Vector3(10.4, WALL_H, 30.9), Vector3(15.1, WALL_H + 0.2, 36.1), dark, false)
	_roof(geo, owner_node, "StoreRoofTin", Vector2(10.0, 30.5), Vector2(15.5, 36.5), WALL_H + 0.2, 0.9, _tmat("tin_roof_red", Color(0.85, 0.85, 0.85), 2.0), false)
	_build_village(geo, owner_node)


func _build_props(props: Node3D, owner_node: Node) -> void:
	# 대청마루의 둥근 밥상
	var table := CSGCylinder3D.new()
	table.name = "DinnerTable"
	table.radius = 0.85
	table.height = 0.32
	table.sides = 24
	table.position = Vector3(7.0, 0.16, -2.1)
	table.use_collision = true
	table.material = _mat(Color(0.35, 0.22, 0.12))
	_add(props, table, owner_node)
	# 밥그릇: 할아버지 자리에는 수저도 밥그릇도 없고, 빈 잔 하나뿐이다
	var center := Vector3(7.0, 0.36, -2.1)
	for seat in [Vector3(7.0, 0, -0.85), Vector3(6.05, 0, -1.4), Vector3(5.9, 0, -2.5), Vector3(8.1, 0, -2.6), Vector3(8.0, 0, -1.35)]:
		var bowl := CSGCylinder3D.new()
		bowl.radius = 0.07
		bowl.height = 0.07
		bowl.position = center.lerp(Vector3(seat.x, 0.36, seat.z), 0.6)
		bowl.material = _mat(Color(0.9, 0.9, 0.86))
		_add(props, bowl, owner_node)
	var cup := CSGCylinder3D.new()
	cup.name = "GrandpaEmptyCup"
	cup.radius = 0.035
	cup.height = 0.05
	cup.position = center.lerp(Vector3(7.0, 0.35, -3.2), 0.6)
	cup.material = _mat(Color(0.85, 0.85, 0.8))
	_add(props, cup, owner_node)

	# 대청 벽시계 (뒷벽)
	var clock_face := MeshInstance3D.new()
	clock_face.name = "WallClockFace"
	var disc := CylinderMesh.new()
	disc.top_radius = 0.17
	disc.bottom_radius = 0.17
	disc.height = 0.04
	clock_face.mesh = disc
	clock_face.position = Vector3(7.0, 2.0, -3.9)
	clock_face.rotation_degrees.x = 90.0
	clock_face.material_override = _mat(Color(0.88, 0.85, 0.78))
	_add(props, clock_face, owner_node)
	_solid(props, owner_node, "WallClockBox", Vector3(6.78, 1.4, -3.93), Vector3(7.22, 2.22, -3.86), _tmat("wood", Color(0.55, 0.45, 0.38), 0.6), false)
	_solid(props, owner_node, "WallClockHandH", Vector3(6.99, 2.0, -3.86), Vector3(7.01, 2.1, -3.85), _mat(Color(0.05, 0.05, 0.05)), false)
	_solid(props, owner_node, "WallClockHandM", Vector3(7.0, 1.995, -3.86), Vector3(7.13, 2.005, -3.85), _mat(Color(0.05, 0.05, 0.05)), false)

	# 사랑채 이불 두 채
	_box(props, owner_node, "BeddingPlayer", Vector3(15.9, 0, 6.75), Vector3(17.8, 0.08, 7.65), Color(0.55, 0.2, 0.22), false)
	_box(props, owner_node, "BeddingFriend", Vector3(15.6, 0, 8.25), Vector3(17.8, 0.08, 9.15), Color(0.25, 0.3, 0.5), false)
	# 베개(동쪽 머리맡)와 덮는 이불
	for b in [[6.75, 7.65, Color(0.62, 0.28, 0.3)], [8.25, 9.15, Color(0.32, 0.38, 0.58)]]:
		_solid(props, owner_node, "Pillow%d" % int(b[0] * 10), Vector3(17.25, 0.08, b[0] + 0.2), Vector3(17.65, 0.2, b[1] - 0.2), _mat(Color(0.88, 0.86, 0.8)), false)
		_solid(props, owner_node, "Quilt%d" % int(b[0] * 10), Vector3(15.65 if b[0] > 8.0 else 15.95, 0.08, b[0] + 0.02), Vector3(17.1, 0.16, b[1] - 0.02), _mat(b[2]), false)
	# 사랑채 살림: 앉은뱅이책상, 반닫이, 벽 달력(2004), 횃대에 걸린 수건
	var room_wood := _tmat("wood", Color(0.5, 0.36, 0.26), 0.8)
	_solid(props, owner_node, "SarangDesk", Vector3(14.15, 0.3, 6.12), Vector3(15.25, 0.35, 6.65), room_wood)
	for k in 4:
		var lx := 14.2 + (k % 2) * 1.0
		var lz := 6.17 + floorf(k / 2.0) * 0.43
		_solid(props, owner_node, "SarangDeskLeg%d" % k, Vector3(lx, 0, lz), Vector3(lx + 0.05, 0.3, lz + 0.05), room_wood, false)
	_solid(props, owner_node, "SarangChest", Vector3(14.12, 0, 9.3), Vector3(15.1, 0.62, 9.9), _tmat("wood", Color(0.38, 0.24, 0.16), 0.6))
	_solid(props, owner_node, "SarangChestLock", Vector3(14.5, 0.38, 9.29), Vector3(14.72, 0.5, 9.3), _mat(Color(0.75, 0.6, 0.3)), false)
	_solid(props, owner_node, "SarangCalendar", Vector3(16.2, 1.25, 6.08), Vector3(16.75, 2.0, 6.095), _mat(Color(0.92, 0.9, 0.85)), false)
	_solid(props, owner_node, "SarangCalendarRed", Vector3(16.2, 1.88, 6.096), Vector3(16.75, 2.0, 6.1), _mat(Color(0.65, 0.12, 0.1)), false)
	_strand(props, owner_node, "SarangRail", Vector3(15.9, 1.75, 9.9), Vector3(17.5, 1.75, 9.9), 0.035, room_wood)
	_solid(props, owner_node, "SarangTowel", Vector3(16.3, 1.3, 9.88), Vector3(16.75, 1.74, 9.9), _mat(Color(0.8, 0.78, 0.7)), false)

	# 부엌: 아궁이, 물동이
	_box(props, owner_node, "Agungi", Vector3(0.1, 0, 2.4), Vector3(1.0, 0.85, 3.6), Color(0.18, 0.14, 0.12))
	# 잘 보이게 크게, 조사 범위는 더 넉넉하게
	_interactable(props, owner_node, "WaterJar", "water_jar", "prompt_water", Vector3(3.1, 0.42, 4.3), Vector3(0.6, 0.85, 0.6), Color(0.3, 0.22, 0.16), Vector3(1.0, 2.0, 1.0))

	# 대문 (할머니의 규칙을 들은 뒤 열린다)
	var gate := StaticBody3D.new()
	gate.name = "Gate"
	gate.position = Vector3(9.0, 1.1, 12.0)
	_add(props, gate, owner_node)
	var gate_mesh := MeshInstance3D.new()
	var gate_box := BoxMesh.new()
	gate_box.size = Vector3(2.0, 2.2, 0.12)
	gate_mesh.mesh = gate_box
	gate_mesh.material_override = _mat(Color(0.3, 0.2, 0.12))
	_add(gate, gate_mesh, owner_node)
	var gate_shape := CollisionShape3D.new()
	var gate_col := BoxShape3D.new()
	gate_col.size = gate_box.size
	gate_shape.shape = gate_col
	_add(gate, gate_shape, owner_node)
	# 대문 기둥과 작은 기와지붕 (담보다 높은 대문이 어색하지 않게)
	var gate_wood := _tmat("wood", Color(0.42, 0.33, 0.27), 1.2)
	for gx in [7.88, 10.12]:
		_solid(props, owner_node, "GatePost%d" % int(gx * 10), Vector3(gx - 0.12, 0, 11.88), Vector3(gx + 0.12, 2.35, 12.12), gate_wood)
	_solid(props, owner_node, "GateBeam", Vector3(7.7, 2.2, 11.9), Vector3(10.3, 2.35, 12.1), gate_wood, false)
	_roof(props, owner_node, "GateRoof", Vector2(7.4, 11.45), Vector2(10.6, 12.55), 2.35, 0.55, _tmat("roof_tile", Color(0.95, 0.95, 0.98), 1.8), true)

	# 2일차에만 쓰는 조사 대상. 평소에는 조사할 수 없고(day_interact_id만 있다) house.activate_day(2)로 켠다.
	var jang := _mat(Color(0.25, 0.15, 0.1))
	for k in 3:
		_cylinder(props, owner_node, "BackJar%d" % k, Vector3(-2.3 + k * 0.45, 0, 7.6 + (k % 2) * 0.35), 0.22 - k * 0.03, 0.5 - k * 0.07, jang, 0.15)
	# 2일차 아침: 친구 자리(Seat_Friend 앞)에도 떡국 그릇이 놓여 있다
	_day_interactable(props, owner_node, "FriendBowl", "friend_bowl", "prompt_look", Vector3(6.43, 0.4, -1.68), Vector3(0.2, 0.08, 0.2), Color(0, 0, 0, 0), Vector3(0.5, 0.4, 0.5), "2", true)
	_day_interactable(props, owner_node, "FriendShoes", "friend_shoes", "prompt_look", Vector3(13.55, 0.06, 8.0), Vector3(0.3, 0.12, 0.35), Color(0.85, 0.85, 0.88), Vector3(0.9, 0.8, 0.9), "2", false)
	_day_interactable(props, owner_node, "DrinkPack", "drink_pack", "prompt_look", Vector3(9.7, 0.06, 33.0), Vector3(0.07, 0.12, 0.05), Color(0.95, 0.85, 0.3), Vector3(0.8, 0.8, 0.8), "2", true)
	_day_interactable(props, owner_node, "StoreDoor", "store_owner", "prompt_ask", Vector3(10.35, 1.1, 33.5), Vector3(0.05, 0.05, 0.05), Color(0, 0, 0, 0), Vector3(0.5, 2.2, 1.6), "2", true)
	_day_interactable(props, owner_node, "HallDoor", "hall_door", "prompt_knock", Vector3(30.0, 1.1, 46.75), Vector3(0.05, 0.05, 0.05), Color(0, 0, 0, 0), Vector3(1.8, 2.2, 0.5), "2", true)
	_day_interactable(props, owner_node, "MountainRope", "rope", "prompt_look", Vector3(-38.5, 1.4, 2.0), Vector3(0.05, 0.05, 0.05), Color(0, 0, 0, 0), Vector3(4.0, 1.4, 0.6), "2", true)
	_day_interactable(props, owner_node, "BusSign", "bus_sign", "prompt_look", Vector3(17.2, 2.2, 102.6), Vector3(0.05, 0.05, 0.05), Color(0, 0, 0, 0), Vector3(0.9, 1.0, 0.6), "2", true)
	var empty_photo := _day_interactable(props, owner_node, "EmptyPhoto", "empty_photo", "prompt_look", Vector3(-49.5, 1.5, 29.3), Vector3(0.5, 0.4, 0.04), Color(0.3, 0.27, 0.22), Vector3(0.9, 0.9, 0.5), "2", true)
	_photo_face(empty_photo, owner_node, "res://art/props/family_photo.png", Vector2(0.46, 0.345), 0.021)
	_day_interactable(props, owner_node, "EmptyTalisman", "empty_talisman", "prompt_look", Vector3(-47.5, 2.1, 29.3), Vector3(0.12, 0.35, 0.02), Color(0.85, 0.75, 0.35), Vector3(0.7, 0.8, 0.5), "2", true)
	_day_interactable(props, owner_node, "EmptyMarks", "empty_marks", "prompt_look", Vector3(-45.2, 1.0, 29.3), Vector3(0.14, 1.3, 0.04), Color(0.4, 0.3, 0.2), Vector3(0.7, 1.6, 0.5), "2", true)

	# 뒷문 (사립문): house.set_back_gate(true)로 연다
	var back_gate := StaticBody3D.new()
	back_gate.name = "BackGate"
	back_gate.position = Vector3(-3.0, 0.9, 4.0)
	_add(props, back_gate, owner_node)
	var bg_mesh := MeshInstance3D.new()
	var bg_box := BoxMesh.new()
	bg_box.size = Vector3(0.1, 1.8, 1.4)
	bg_mesh.mesh = bg_box
	bg_mesh.material_override = _tmat("wood", Color(0.5, 0.42, 0.35), 0.8)
	_add(back_gate, bg_mesh, owner_node)
	var bg_shape := CollisionShape3D.new()
	var bg_col := BoxShape3D.new()
	bg_col.size = bg_box.size
	bg_shape.shape = bg_col
	_add(back_gate, bg_shape, owner_node)

	# 2일차 밤 · 3일차 · 마지막 밤에만 조사하는 것들
	_day_interactable(props, owner_node, "ListenDoor", "listen_door", "prompt_listen", Vector3(1.9, 1.1, 0.35), Vector3(0.05, 0.05, 0.05), Color(0, 0, 0, 0), Vector3(1.0, 2.0, 0.5), "2n", true)
	_day_interactable(props, owner_node, "HideoutItems", "hideout_items", "prompt_look", Vector3(-45.0, 0.4, -21.4), Vector3(0.05, 0.05, 0.05), Color(0, 0, 0, 0), Vector3(2.6, 1.0, 1.0), "3", true)
	_day_interactable(props, owner_node, "RitualSite", "ritual_site", "prompt_look", Vector3(-31.0, 0.4, -28.0), Vector3(0.05, 0.05, 0.05), Color(0, 0, 0, 0), Vector3(2.4, 0.8, 1.4), "3", true)
	_day_interactable(props, owner_node, "FriendPhone", "friend_phone", "prompt_look", Vector3(-29.4, 0.47, -29.6), Vector3(0.07, 0.015, 0.13), Color(0.12, 0.12, 0.14), Vector3(0.7, 0.6, 0.7), "3", true)
	_day_interactable(props, owner_node, "SarangKnock", "sarang_door", "prompt_open_door", Vector3(13.85, 1.1, 8.0), Vector3(0.05, 0.05, 0.05), Color(0, 0, 0, 0), Vector3(0.6, 2.0, 1.2), "4", true)
	# 아빠 차: 마지막 밤, 마을 입구 장승 앞에서 기다린다
	var car := _day_interactable(props, owner_node, "DadCar", "dad_car", "prompt_get_in", Vector3(19.0, 0.75, 96.0), Vector3(1.75, 0.8, 4.3), Color(0.55, 0.56, 0.6), Vector3(2.0, 1.6, 4.6), "4", true)
	_solid(car, owner_node, "Cabin", Vector3(-0.8, 0.4, -1.3), Vector3(0.8, 1.05, 1.0), _mat(Color(0.15, 0.17, 0.2)), false)
	for wx in [-0.85, 0.85]:
		for wz in [-1.4, 1.4]:
			var wheel := _cylinder(car, owner_node, "Wheel%s%s" % [wx, wz], Vector3(wx, -0.75, wz), 0.33, 0.22, _mat(Color(0.05, 0.05, 0.05)))
			wheel.rotation_degrees.z = 90.0
			wheel.position.y = -0.42
	var head := SpotLight3D.new()
	head.name = "Headlights"
	head.position = Vector3(0, 0.0, 2.2)
	head.rotation_degrees = Vector3(-8, 180, 0)
	head.spot_range = 22.0
	head.spot_angle = 35.0
	head.light_energy = 2.5
	head.light_color = Color(1.0, 0.95, 0.85)
	_add(car, head, owner_node)
	# 에필로그: 대청 벽의 영정 사진 (평소에는 없다)
	var portrait := Node3D.new()
	portrait.name = "FuneralPortrait"
	portrait.position = Vector3(5.6, 1.7, -3.9)
	portrait.visible = false
	_add(props, portrait, owner_node)
	_solid(portrait, owner_node, "Frame", Vector3(-0.28, -0.36, -0.02), Vector3(0.28, 0.36, 0.02), _mat(Color(0.08, 0.06, 0.05)), false)
	var photo := MeshInstance3D.new()
	photo.name = "Photo"
	var quad := QuadMesh.new()
	quad.size = Vector2(0.44, 0.6)
	photo.mesh = quad
	photo.position = Vector3(0, 0, 0.025)
	var photo_mat := StandardMaterial3D.new()
	photo_mat.albedo_color = Color(0.35, 0.35, 0.35)
	if ResourceLoader.exists("res://art/props/grandpa_portrait.png"):
		photo_mat.albedo_texture = load("res://art/props/grandpa_portrait.png")
		photo_mat.albedo_color = Color(1, 1, 1)
	photo.material_override = photo_mat
	_add(portrait, photo, owner_node)
	_solid(portrait, owner_node, "Ribbon", Vector3(-0.29, 0.22, 0.026), Vector3(0.29, 0.26, 0.03), _mat(Color(0.02, 0.02, 0.02)), false)

	# 담장 틈: 지나갈 수는 없고 들여다볼 수만 있다
	_interactable(props, owner_node, "WallGap", "wall_gap", "prompt_wall_gap", Vector3(7.5, 1.2, 23.82), Vector3(0.2, 2.4, 0.25), Color(0, 0, 0, 0))

	# 구멍가게 유리문과 커튼
	var glass := StaticBody3D.new()
	glass.name = "StoreGlass"
	glass.position = Vector3(10.5, 1.1, 33.5)
	_add(props, glass, owner_node)
	var glass_mesh := MeshInstance3D.new()
	var glass_box := BoxMesh.new()
	glass_box.size = Vector3(0.05, 2.2, 1.4)
	glass_mesh.mesh = glass_box
	var glass_mat := _mat(Color(0.6, 0.75, 0.8, 0.25))
	glass_mesh.material_override = glass_mat
	_add(glass, glass_mesh, owner_node)
	var glass_shape := CollisionShape3D.new()
	var glass_col := BoxShape3D.new()
	glass_col.size = glass_box.size
	glass_shape.shape = glass_col
	_add(glass, glass_shape, owner_node)
	# 커튼: 위쪽 끝(피벗)을 기준으로 아래로 내려온다
	var curtain := Node3D.new()
	curtain.name = "StoreCurtain"
	curtain.position = Vector3(10.65, 2.2, 33.5)
	curtain.scale.y = 0.05
	curtain.visible = false
	_add(props, curtain, owner_node)
	var curtain_mesh := MeshInstance3D.new()
	var curtain_box := BoxMesh.new()
	curtain_box.size = Vector3(0.04, 2.0, 1.35)
	curtain_mesh.mesh = curtain_box
	curtain_mesh.material_override = _mat(Color(0.45, 0.2, 0.18))
	curtain_mesh.position.y = -1.0
	_add(curtain, curtain_mesh, owner_node)


# ---------- 장면: 1일차 저녁 ----------

func _build_day1_evening() -> Node3D:
	var root := Node3D.new()
	root.name = "Day1Evening"
	var house: Node3D = load("res://spaces/house.tscn").instantiate()
	house.name = "House"
	_add(root, house, root)

	var chars := Node3D.new()
	chars.name = "Characters"
	_add(root, chars, root)
	var person_scene: PackedScene = load("res://characters/person.tscn")
	var people := {}
	for p in [
		["Mom", "mom", Color(0.55, 0.3, 0.32)],
		["Dad", "dad", Color(0.24, 0.29, 0.4)],
		["Grandma", "grandma", Color(0.5, 0.44, 0.36)],
		["Friend", "friend", Color(0.3, 0.45, 0.32)],
		["Chief", "", Color(0.36, 0.33, 0.25)],        # 이장
		["Shaman", "", Color(0.78, 0.77, 0.72)],       # 무당집 사람
		["StoreOwner", "", Color(0.3, 0.3, 0.3)],
		["Figure", "", Color(0.03, 0.03, 0.03)],      # 산 아래 어둠 속의 사람
	]:
		var person: Node3D = person_scene.instantiate()
		person.name = p[0]
		person.set("speaker_id", p[1])
		person.set("outfit_color", p[2])
		_style_person(person, p[0])
		_add(chars, person, root)
		people[p[0]] = person
	var follow := Node.new()
	follow.name = "Follow"
	follow.set_script(load("res://systems/follow_target.gd"))
	_add(people["Friend"], follow, root)
	var grandpa: Node3D = load("res://characters/grandpa.tscn").instantiate()
	grandpa.name = "Grandpa"
	grandpa.set("speaker_id", "grandpa")
	grandpa.set("outfit_color", Color(0.42, 0.4, 0.36))
	_style_person(grandpa, "Grandpa")
	_add(chars, grandpa, root)

	var player: Node3D = load("res://systems/player.tscn").instantiate()
	player.name = "Player"
	_add(root, player, root)

	var hud := CanvasLayer.new()
	hud.name = "HUD"
	hud.set_script(load("res://ui/hud.gd"))
	_add(root, hud, root)

	var director := Node.new()
	director.name = "Director"
	director.set_script(load("res://scenes/day1_evening.gd"))
	_add(root, director, root)
	director.set("house", house)
	director.set("player", player)
	director.set("hud", hud)
	director.set("mom", people["Mom"])
	director.set("dad", people["Dad"])
	director.set("grandma", people["Grandma"])
	director.set("friend", people["Friend"])
	director.set("grandpa", grandpa)
	director.set("chief", people["Chief"])
	director.set("shaman", people["Shaman"])
	director.set("store_owner", people["StoreOwner"])
	director.set("figure", people["Figure"])
	_add_watchers(root, ["Watch_AlleyEnd", "Watch_Wall", "Watch_Hall"])
	return root


# ---------- 차 (오프닝) ----------

func _build_car() -> Node3D:
	var root := Node3D.new()
	root.name = "Car"
	root.set_script(load("res://spaces/car.gd"))

	var world := WorldEnvironment.new()
	world.name = "WorldEnvironment"
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.62, 0.66, 0.73)   # 흐린 겨울 오후
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.82, 0.85, 0.9)
	env.ambient_light_energy = 0.8
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.fog_enabled = true
	env.fog_light_color = Color(0.7, 0.73, 0.78)
	env.fog_density = 0.02
	world.environment = env
	_add(root, world, root)
	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	sun.rotation_degrees = Vector3(-18, -60, 0)   # 낮게 깔린 늦은 오후 해
	sun.light_color = Color(1.0, 0.88, 0.75)
	sun.light_energy = 0.9
	sun.shadow_enabled = true
	_add(root, sun, root)

	# 차 안: 충돌 없음 (앉아서 시점만 돌린다)
	var interior := Node3D.new()
	interior.name = "Interior"
	_add(root, interior, root)
	var body := Color(0.16, 0.17, 0.2)
	var seat := Color(0.28, 0.26, 0.24)
	_box(interior, root, "Floor", Vector3(-0.85, 0.2, -2.0), Vector3(0.85, 0.3, 2.0), body, false)
	_box(interior, root, "Roof", Vector3(-0.85, 1.55, -1.1), Vector3(0.85, 1.62, 1.6), body, false)
	_box(interior, root, "Dashboard", Vector3(-0.85, 0.3, -1.9), Vector3(0.85, 0.95, -1.35), body, false)
	_box(interior, root, "Windshield", Vector3(-0.85, 0.95, -1.5), Vector3(0.85, 1.55, -1.45), Color(0.7, 0.8, 0.85, 0.15), false)
	_box(interior, root, "RearWall", Vector3(-0.85, 0.3, 1.55), Vector3(0.85, 1.55, 1.6), body, false)
	for side in [-1.0, 1.0]:
		var x: float = side * 0.85
		_box(interior, root, "Door%d" % int(side), Vector3(x - 0.03, 0.3, -1.4), Vector3(x + 0.03, 0.85, 1.55), body, false)
		for z in [-1.4, -0.05, 1.5]:
			_box(interior, root, "Pillar%d_%d" % [int(side), int(z * 10)], Vector3(x - 0.04, 0.85, z - 0.05), Vector3(x + 0.04, 1.55, z + 0.05), body, false)
	for s in [[-0.42, -0.35], [0.42, -0.35], [-0.42, 0.95], [0.42, 0.95]]:
		_box(interior, root, "Seat_%d_%d" % [int(s[0] * 100), int(s[1] * 100)], Vector3(s[0] - 0.3, 0.3, s[1] - 0.25), Vector3(s[0] + 0.3, 0.55, s[1] + 0.25), seat, false)
		# 앞좌석 등받이는 낮게 (뒷좌석에서 앞 유리가 보이게)
		var back_top: float = 0.92 if s[1] < 0.0 else 1.15
		_box(interior, root, "SeatBack_%d_%d" % [int(s[0] * 100), int(s[1] * 100)], Vector3(s[0] - 0.28, 0.55, s[1] + 0.2), Vector3(s[0] + 0.28, back_top, s[1] + 0.28), seat, false)
	var wheel := MeshInstance3D.new()
	wheel.name = "SteeringWheel"
	var torus := TorusMesh.new()
	torus.inner_radius = 0.14
	torus.outer_radius = 0.18
	wheel.mesh = torus
	wheel.position = Vector3(-0.42, 0.95, -1.2)
	wheel.rotation_degrees = Vector3(70, 0, 0)
	wheel.material_override = _mat(Color(0.1, 0.1, 0.1))
	_add(interior, wheel, root)

	# 바깥: 눈 덮인 들판과 길 (움직이지 않음)
	_box(root, root, "Snowfield", Vector3(-120, -0.1, -200), Vector3(120, 0, 200), Color(0.86, 0.88, 0.92), false)
	_box(root, root, "Road", Vector3(-3.0, 0.0, -200), Vector3(3.0, 0.02, 200), Color(0.36, 0.36, 0.38), false)
	for hill in [[-70, -140, 30], [60, -160, 40], [-110, -60, 25], [100, 20, 35]]:
		var h := MeshInstance3D.new()
		var sphere := SphereMesh.new()
		sphere.radius = hill[2]
		sphere.height = hill[2] * 1.2
		h.mesh = sphere
		h.position = Vector3(hill[0], -hill[2] * 0.25, hill[1])
		h.material_override = _mat(Color(0.5, 0.53, 0.56))
		_add(root, h, root)

	# 흘러가는 풍경: 나무와 전봇대 (Car가 Z로 움직이고 되풀이한다)
	var scenery := Node3D.new()
	scenery.name = "Scenery"
	_add(root, scenery, root)
	var rng := RandomNumberGenerator.new()
	rng.seed = 2004
	for i in 36:
		var side := -1.0 if i % 2 == 0 else 1.0
		var tree := Node3D.new()
		tree.name = "Tree%d" % i
		tree.position = Vector3(side * rng.randf_range(5.0, 22.0), 0, -60.0 + i * (120.0 / 36.0) + rng.randf_range(-1.0, 1.0))
		_add(scenery, tree, root)
		var trunk := MeshInstance3D.new()
		var trunk_mesh := CylinderMesh.new()
		trunk_mesh.top_radius = 0.12
		trunk_mesh.bottom_radius = 0.16
		trunk_mesh.height = 1.6
		trunk.mesh = trunk_mesh
		trunk.position.y = 0.8
		trunk.material_override = _mat(Color(0.25, 0.2, 0.16))
		_add(tree, trunk, root)
		var crown := MeshInstance3D.new()
		var cone := CylinderMesh.new()
		cone.top_radius = 0.0
		cone.bottom_radius = rng.randf_range(1.0, 1.6)
		cone.height = rng.randf_range(3.0, 4.5)
		crown.mesh = cone
		crown.position.y = 1.6 + cone.height * 0.5
		crown.material_override = _mat(Color(0.2, 0.28, 0.24))
		_add(tree, crown, root)
	for i in 8:
		var pole := MeshInstance3D.new()
		pole.name = "Pole%d" % i
		var pole_mesh := CylinderMesh.new()
		pole_mesh.top_radius = 0.1
		pole_mesh.bottom_radius = 0.12
		pole_mesh.height = 7.0
		pole.mesh = pole_mesh
		pole.position = Vector3(3.8, 3.5, -60.0 + i * 15.0)
		pole.material_override = _mat(Color(0.35, 0.33, 0.3))
		_add(scenery, pole, root)

	# 마을 입구: 장승 두 개 (차가 멈췄을 때 오른쪽 창 밖)
	var gate := Node3D.new()
	gate.name = "Gate"
	_add(root, gate, root)
	for z in [-1.2, 1.9]:
		var totem := MeshInstance3D.new()
		var totem_mesh := CylinderMesh.new()
		totem_mesh.top_radius = 0.22
		totem_mesh.bottom_radius = 0.26
		totem_mesh.height = 2.8
		totem.mesh = totem_mesh
		totem.position = Vector3(3.2, 1.4, z)
		totem.material_override = _mat(Color(0.35, 0.25, 0.18))
		_add(gate, totem, root)
		var face := MeshInstance3D.new()
		var face_box := BoxMesh.new()
		face_box.size = Vector3(0.05, 0.12, 0.3)
		face.mesh = face_box
		face.position = Vector3(2.96, 2.3, z)
		face.material_override = _mat(Color(0.6, 0.15, 0.12))
		_add(gate, face, root)

	var markers := Node3D.new()
	markers.name = "Markers"
	_add(root, markers, root)
	for m in [
		["Seat_Player", Vector3(0.42, 0.3, 0.95), Vector3(0.42, 0.3, -5.0)],
		["Seat_Friend", Vector3(-0.42, 0.3, 0.95), Vector3(-0.42, 0.3, -5.0)],
		["Seat_Dad", Vector3(-0.42, 0.3, -0.35), Vector3(-0.42, 0.3, -5.0)],   # 운전석
		["Seat_Mom", Vector3(0.42, 0.3, -0.35), Vector3(0.42, 0.3, -5.0)],
		["Chief_Window", Vector3(1.55, 0, 0.6), Vector3(0.0, 0, 0.6)],   # 오른쪽 뒷문 창 밖
	]:
		var marker := Marker3D.new()
		marker.name = m[0]
		marker.position = m[1]
		marker.rotation_degrees.y = _yaw_towards(m[1], m[2])
		_add(markers, marker, root)

	var audio := Node3D.new()
	audio.name = "Audio"
	_add(root, audio, root)
	var hum := AudioStreamPlayer.new()
	hum.name = "EngineHum"
	hum.stream = load("res://audio/placeholder/room_tone_loop.wav")
	hum.pitch_scale = 0.6
	hum.volume_db = -10
	hum.autoplay = true
	_add(audio, hum, root)
	return root


func _build_day1_car() -> Node3D:
	var root := Node3D.new()
	root.name = "Day1Car"
	var car: Node3D = load("res://spaces/car.tscn").instantiate()
	car.name = "Car"
	_add(root, car, root)
	var people := _add_people(root, [
		["Mom", "mom", Color(0.55, 0.3, 0.32)],
		["Dad", "dad", Color(0.24, 0.29, 0.4)],
		["Friend", "friend", Color(0.3, 0.45, 0.32)],
		["Chief", "", Color(0.36, 0.33, 0.25)],
	])
	var player := _add_player(root)
	var hud := _add_hud(root)
	var director := _add_director(root, "res://scenes/day1_car.gd")
	director.set("car", car)
	director.set("player", player)
	director.set("hud", hud)
	director.set("mom", people["Mom"])
	director.set("dad", people["Dad"])
	director.set("friend", people["Friend"])
	director.set("chief", people["Chief"])
	return root


func _build_day1_arrival() -> Node3D:
	var root := Node3D.new()
	root.name = "Day1Arrival"
	var house: Node3D = load("res://spaces/house.tscn").instantiate()
	house.name = "House"
	_add(root, house, root)
	var people := _add_people(root, [
		["Mom", "mom", Color(0.55, 0.3, 0.32)],
		["Dad", "dad", Color(0.24, 0.29, 0.4)],
		["Friend", "friend", Color(0.3, 0.45, 0.32)],
		["Grandma", "grandma", Color(0.5, 0.44, 0.36)],
	])
	var grandpa: Node3D = load("res://characters/grandpa.tscn").instantiate()
	grandpa.name = "Grandpa"
	grandpa.set("speaker_id", "grandpa")
	grandpa.set("outfit_color", Color(0.42, 0.4, 0.36))
	_style_person(grandpa, "Grandpa")
	_add(root.get_node("Characters"), grandpa, root)
	var player := _add_player(root)
	var hud := _add_hud(root)
	var director := _add_director(root, "res://scenes/day1_arrival.gd")
	director.set("house", house)
	director.set("player", player)
	director.set("hud", hud)
	director.set("mom", people["Mom"])
	director.set("dad", people["Dad"])
	director.set("friend", people["Friend"])
	director.set("grandma", people["Grandma"])
	director.set("grandpa", grandpa)
	_add_watchers(root, ["Watch_AlleyEnd"])
	return root


# ---------- 장면: 2일차 (🟡) ----------

func _build_day2_village() -> Node3D:
	var root := Node3D.new()
	root.name = "Day2Village"
	var house: Node3D = load("res://spaces/house.tscn").instantiate()
	house.name = "House"
	_add(root, house, root)
	var people := _add_people(root, [
		["Mom", "mom", Color(0.55, 0.3, 0.32)],
		["Dad", "dad", Color(0.24, 0.29, 0.4)],
		["Grandma", "grandma", Color(0.5, 0.44, 0.36)],
		["Chief", "", Color(0.36, 0.33, 0.25)],
		["Shaman", "", Color(0.78, 0.77, 0.72)],
		["StoreOwner", "", Color(0.3, 0.3, 0.3)],
		["Figure", "", Color(0.03, 0.03, 0.03)],
	])
	var grandpa: Node3D = load("res://characters/grandpa.tscn").instantiate()
	grandpa.name = "Grandpa"
	grandpa.set("speaker_id", "grandpa")
	grandpa.set("outfit_color", Color(0.42, 0.4, 0.36))
	_style_person(grandpa, "Grandpa")
	_add(root.get_node("Characters"), grandpa, root)
	var player := _add_player(root)
	var hud := _add_hud(root)
	var director := _add_director(root, "res://scenes/day2_village.gd")
	for key in ["house", "player", "hud"]:
		director.set(key, {"house": house, "player": player, "hud": hud}[key])
	director.set("mom", people["Mom"])
	director.set("dad", people["Dad"])
	director.set("grandma", people["Grandma"])
	director.set("grandpa", grandpa)
	director.set("chief", people["Chief"])
	director.set("shaman", people["Shaman"])
	director.set("store_owner", people["StoreOwner"])
	director.set("man", people["Figure"])
	_add_watchers(root, ["Watch_AlleyEnd", "Watch_Wall", "Watch_Hall"])
	var snow := CPUParticles3D.new()
	snow.name = "Snowfall"
	snow.set_script(load("res://systems/snowfall.gd"))
	_add(root, snow, root)
	director.set("snowfall", snow)
	return root


# ---------- 장면: 2일차 밤 · 3일차 · 마지막 밤 · 에필로그 (🟡) ----------

func _story_scene(root_name: String, script_path: String, people_list: Array, with_grandpa: bool) -> Array:
	var root := Node3D.new()
	root.name = root_name
	var house: Node3D = load("res://spaces/house.tscn").instantiate()
	house.name = "House"
	_add(root, house, root)
	var people := _add_people(root, people_list)
	var grandpa: Node3D = null
	if with_grandpa:
		grandpa = load("res://characters/grandpa.tscn").instantiate()
		grandpa.name = "Grandpa"
		grandpa.set("speaker_id", "grandpa")
		grandpa.set("outfit_color", Color(0.42, 0.4, 0.36))
		_style_person(grandpa, "Grandpa")
		_add(root.get_node("Characters"), grandpa, root)
	var player := _add_player(root)
	var hud := _add_hud(root)
	var director := _add_director(root, script_path)
	director.set("house", house)
	director.set("player", player)
	director.set("hud", hud)
	if grandpa:
		director.set("grandpa", grandpa)
	return [root, people, director]


func _build_day2_night() -> Node3D:
	var made := _story_scene("Day2Night", "res://scenes/day2_night.gd", [], true)
	return made[0]


func _build_day3() -> Node3D:
	var made := _story_scene("Day3", "res://scenes/day3.gd", [
		["Mom", "mom", Color(0.55, 0.3, 0.32)],
		["Dad", "dad", Color(0.24, 0.29, 0.4)],
		["Grandma", "grandma", Color(0.5, 0.44, 0.36)],
		["Ajussi", "", Color(0.2, 0.18, 0.15)],
	], true)
	var people: Dictionary = made[1]
	var director: Node = made[2]
	for key in ["Mom", "Dad", "Grandma", "Ajussi"]:
		director.set(key.to_lower(), people[key])
	_add_watchers(made[0], ["Watch_AlleyEnd", "Watch_Hall", "Watch_Pot", "Watch_Tent"])
	return made[0]


func _build_last_night() -> Node3D:
	var made := _story_scene("LastNight", "res://scenes/last_night.gd", [
		["Mom", "mom", Color(0.55, 0.3, 0.32)],
		["Dad", "dad", Color(0.24, 0.29, 0.4)],
		["Grandma", "grandma", Color(0.5, 0.44, 0.36)],
		["Friend", "friend", Color(0.3, 0.45, 0.32)],
		["Chief", "", Color(0.36, 0.33, 0.25)],
		["Ajussi", "", Color(0.2, 0.18, 0.15)],
		["RitualV1", "", Color(0.24, 0.23, 0.26)],    # 겨울 점퍼·누빔옷 (횃불 아래서 살색으로 보이지 않게 어둡게)
		["RitualV2W", "", Color(0.32, 0.22, 0.2)],
		["RitualV3", "", Color(0.2, 0.22, 0.28)],
		["RitualV4W", "", Color(0.34, 0.3, 0.24)],
	], true)
	var people: Dictionary = made[1]
	var director: Node = made[2]
	for key in ["Mom", "Dad", "Grandma", "Friend", "Chief", "Ajussi"]:
		director.set(key.to_lower(), people[key])
	var follow := Node.new()
	follow.name = "Follow"
	follow.set_script(load("res://systems/follow_target.gd"))
	_add(people["Friend"], follow, made[0])
	return made[0]


func _build_epilogue() -> Node3D:
	var made := _story_scene("Epilogue", "res://scenes/epilogue.gd", [
		["Mom", "", Color(0.55, 0.3, 0.32)],
		["Dad", "", Color(0.24, 0.29, 0.4)],
		["Grandma", "", Color(0.5, 0.44, 0.36)],
		["Friend", "", Color(0.3, 0.45, 0.32)],
		["Ajussi", "", Color(0.2, 0.18, 0.15)],
		["NewFriend", "", Color(0.6, 0.45, 0.2)],
	], true)
	var people: Dictionary = made[1]
	var director: Node = made[2]
	for key in ["Mom", "Dad", "Grandma", "Friend", "Ajussi"]:
		director.set(key.to_lower(), people[key])
	director.set("new_friend", people["NewFriend"])
	var cam := Camera3D.new()
	cam.name = "EpilogueCamera"
	cam.fov = 60.0
	cam.far = 400.0
	_add(made[0], cam, made[0])
	director.set("camera", cam)
	return made[0]


# 인물 생김새: [피부, 머리 색, 머리 모양]. 🟡 임시 — 2004년 시골 명절 기준
const LOOKS := {
	"Mom": [Color(0.84, 0.7, 0.6), Color(0.1, 0.07, 0.06), "long"],
	"Dad": [Color(0.76, 0.6, 0.48), Color(0.06, 0.06, 0.06), "short"],
	"Friend": [Color(0.8, 0.66, 0.55), Color(0.09, 0.07, 0.06), "short"],
	"Grandma": [Color(0.74, 0.6, 0.5), Color(0.5, 0.49, 0.47), "bun"],
	"Grandpa": [Color(0.7, 0.57, 0.47), Color(0.56, 0.55, 0.53), "short"],
	"Chief": [Color(0.66, 0.5, 0.4), Color(0.25, 0.22, 0.2), "cap"],
	"Shaman": [Color(0.78, 0.66, 0.58), Color(0.5, 0.5, 0.5), "long"],
	"StoreOwner": [Color(0.72, 0.58, 0.48), Color(0.15, 0.13, 0.12), "short"],
	"Figure": [Color(0.12, 0.1, 0.09), Color(0.02, 0.02, 0.02), "short"],
	"Villager": [Color(0.68, 0.54, 0.44), Color(0.35, 0.33, 0.3), "cap"],
	"Ajussi": [Color(0.55, 0.42, 0.34), Color(0.12, 0.11, 0.1), "long"],      # 산에서 사는 남자: 볕에 그을리고 머리가 길다
	"NewFriend": [Color(0.82, 0.68, 0.58), Color(0.12, 0.09, 0.07), "short"],
	"VillagerWoman": [Color(0.72, 0.58, 0.48), Color(0.55, 0.55, 0.53), "bun"],
}


# Meshy 인물 모델: [경로, 키(m), 색 보정]. 🟡 공포 톤 — 밤 장면에서 너무 깨끗해 보이지 않게 조금 탁하게,
# 어둠 속의 남자(Figure)는 거의 실루엣만 보이게 아주 어둡게.
const MODELS := {
	"Mom": ["res://art/characters/mother/mother.glb", 1.60, Color(0.9, 0.88, 0.86)],
	"Dad": ["res://art/characters/father/father.glb", 1.74, Color(0.9, 0.88, 0.86)],
	"Grandma": ["res://art/characters/grandma/grandma.glb", 1.48, Color(0.88, 0.86, 0.84)],
	"Friend": ["res://art/characters/friend/friend.glb", 1.55, Color(0.92, 0.9, 0.88)],
	"Chief": ["res://art/characters/village_head/village_head.glb", 1.68, Color(0.85, 0.83, 0.8)],
	"Ajussi": ["res://art/characters/ajussi/ajussi.glb", 1.72, Color(0.8, 0.78, 0.76)],
	"Figure": ["res://art/characters/ajussi/ajussi.glb", 1.72, Color(0.12, 0.12, 0.13)],
}


func _style_person(person: Node3D, person_name: String) -> void:
	var key := person_name
	if not LOOKS.has(key):
		key = "VillagerWoman" if person_name.ends_with("W") else "Villager"
	var look: Array = LOOKS[key]
	person.set("skin_color", look[0])
	person.set("hair_color", look[1])
	person.set("hair_style", look[2])
	if MODELS.has(person_name) and ResourceLoader.exists(MODELS[person_name][0]):
		person.set("model_path", MODELS[person_name][0])
		person.set("model_height", MODELS[person_name][1])
		person.set("model_tint", MODELS[person_name][2])


# 말없이 쳐다보는 마을 사람들 (systems/watcher.gd). 위치는 집 마커와 같은 좌표.
const WATCHERS := {
	"Watch_AlleyEnd": [Vector3(8.6, 0, 42.2), Vector3(9.0, 0, 20.0), Color(0.3, 0.28, 0.26), "Villager"],
	"Watch_Wall": [Vector3(19.0, 0, 37.6), Vector3(9.0, 0, 42.0), Color(0.42, 0.36, 0.4), "VillagerW"],
	"Watch_Hall": [Vector3(31.2, 0, 46.0), Vector3(20.0, 0, 42.0), Color(0.24, 0.26, 0.3), "Villager"],
	# 3일차 잔치 준비: 솥 옆, 천막 아래 (일하다가 손을 멈추고 쳐다본다)
	"Watch_Pot": [Vector3(26.9, 0, 44.2), Vector3(26.0, 0, 45.2), Color(0.3, 0.24, 0.2), "VillagerW"],
	"Watch_Tent": [Vector3(32.6, 0, 46.2), Vector3(33.4, 0, 45.0), Color(0.28, 0.3, 0.27), "VillagerW"],
}


func _add_watchers(root: Node3D, spots: Array) -> void:
	var chars := root.get_node("Characters")
	var person_scene: PackedScene = load("res://characters/person.tscn")
	for spot in spots:
		var w: Array = WATCHERS[spot]
		var person: Node3D = person_scene.instantiate()
		person.name = String(spot).replace("Watch_", "Villager")
		person.set("outfit_color", w[2])
		_style_person(person, w[3])
		person.position = w[0]
		person.rotation_degrees.y = _yaw_towards(w[0], w[1])
		_add(chars, person, root)
		var watcher := Node.new()
		watcher.name = "Watcher"
		watcher.set_script(load("res://systems/watcher.gd"))
		_add(person, watcher, root)


func _add_people(root: Node3D, list: Array) -> Dictionary:
	var chars := Node3D.new()
	chars.name = "Characters"
	_add(root, chars, root)
	var person_scene: PackedScene = load("res://characters/person.tscn")
	var people := {}
	for p in list:
		var person: Node3D = person_scene.instantiate()
		person.name = p[0]
		person.set("speaker_id", p[1])
		person.set("outfit_color", p[2])
		_style_person(person, p[0])
		_add(chars, person, root)
		people[p[0]] = person
	return people


func _add_player(root: Node3D) -> Node3D:
	var player: Node3D = load("res://systems/player.tscn").instantiate()
	player.name = "Player"
	_add(root, player, root)
	return player


func _add_hud(root: Node3D) -> CanvasLayer:
	var hud := CanvasLayer.new()
	hud.name = "HUD"
	hud.set_script(load("res://ui/hud.gd"))
	_add(root, hud, root)
	return hud


func _add_director(root: Node3D, script_path: String) -> Node:
	var director := Node.new()
	director.name = "Director"
	director.set_script(load(script_path))
	_add(root, director, root)
	return director


func _build_day1_night() -> Node3D:
	var root := Node3D.new()
	root.name = "Day1Night"
	var house: Node3D = load("res://spaces/house.tscn").instantiate()
	house.name = "House"
	_add(root, house, root)
	var chars := Node3D.new()
	chars.name = "Characters"
	_add(root, chars, root)
	var person_scene: PackedScene = load("res://characters/person.tscn")
	var friend: Node3D = person_scene.instantiate()
	friend.name = "Friend"
	friend.set("speaker_id", "friend")
	friend.set("outfit_color", Color(0.3, 0.45, 0.32))
	_style_person(friend, "Friend")
	_add(chars, friend, root)
	var man: Node3D = person_scene.instantiate()
	man.name = "Man"
	man.set("outfit_color", Color(0.03, 0.03, 0.03))
	_style_person(man, "Figure")
	_add(chars, man, root)
	var player: Node3D = load("res://systems/player.tscn").instantiate()
	player.name = "Player"
	_add(root, player, root)
	var hud := CanvasLayer.new()
	hud.name = "HUD"
	hud.set_script(load("res://ui/hud.gd"))
	_add(root, hud, root)
	var director := Node.new()
	director.name = "Director"
	director.set_script(load("res://scenes/day1_night.gd"))
	_add(root, director, root)
	director.set("house", house)
	director.set("player", player)
	director.set("hud", hud)
	director.set("friend", friend)
	director.set("man", man)
	return root


func _build_title() -> Control:
	var root := Control.new()
	root.name = "TitleMenu"
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.set_script(load("res://ui/title_menu.gd"))
	return root


# ---------- 도우미 ----------

func _add(parent: Node, child: Node, owner_node: Node) -> void:
	parent.add_child(child)
	if child != owner_node:
		child.owner = owner_node


func _save(root: Node, path: String) -> void:
	var packed := PackedScene.new()
	var err := packed.pack(root)
	if err == OK:
		err = ResourceSaver.save(packed, path)
	if err != OK:
		push_error("%s 저장 실패: %s" % [path, error_string(err)])
	else:
		print("saved ", path)
	root.free()


func _mat(color: Color) -> StandardMaterial3D:
	var key := color.to_html()
	if _materials.has(key):
		return _materials[key]
	var tex := _texture_for(color)
	if not tex.is_empty():
		_materials[key] = _tmat(tex[0], tex[1], tex[2])
		return _materials[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.9
	if color.a < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_materials[key] = m
	return m


# from~to 모서리로 상자를 만든다
func _box(parent: Node, owner_node: Node, box_name: String, from: Vector3, to: Vector3, color: Color, collide := true) -> CSGBox3D:
	var b := CSGBox3D.new()
	b.name = box_name
	var lo := Vector3(minf(from.x, to.x), minf(from.y, to.y), minf(from.z, to.z))
	var hi := Vector3(maxf(from.x, to.x), maxf(from.y, to.y), maxf(from.z, to.z))
	b.size = (hi - lo).max(Vector3(0.02, 0.02, 0.02))
	b.position = (lo + hi) * 0.5
	b.use_collision = collide
	b.material = _mat(color)
	_add(parent, b, owner_node)
	return b


# z 위치에 x1~x2로 뻗은 벽
func _wall_x(parent: Node, owner_node: Node, wall_name: String, z: float, x1: float, x2: float, color: Color, height := WALL_H) -> void:
	_box(parent, owner_node, wall_name, Vector3(x1, 0, z - T * 0.5), Vector3(x2, height, z + T * 0.5), color)


# x 위치에 z1~z2로 뻗은 벽
func _wall_z(parent: Node, owner_node: Node, wall_name: String, x: float, z1: float, z2: float, color: Color, height := WALL_H) -> void:
	_box(parent, owner_node, wall_name, Vector3(x - T * 0.5, 0, z1), Vector3(x + T * 0.5, height, z2), color)


func _omni(parent: Node, owner_node: Node, light_name: String, pos: Vector3, color: Color, energy: float, light_range: float, interior: bool) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.name = light_name
	l.position = pos
	l.light_color = color
	l.light_energy = energy
	l.omni_range = light_range
	l.shadow_enabled = true
	if interior:
		l.add_to_group("interior_lights", true)
	_add(parent, l, owner_node)
	return l


func _zone(parent: Node, owner_node: Node, zone_id: String, from: Vector3, to: Vector3) -> void:
	var area := Area3D.new()
	area.name = "Zone_" + zone_id
	area.set_script(load("res://systems/trigger_zone.gd"))
	area.set("zone_id", zone_id)
	var lo := Vector3(minf(from.x, to.x), minf(from.y, to.y), minf(from.z, to.z))
	var hi := Vector3(maxf(from.x, to.x), maxf(from.y, to.y), maxf(from.z, to.z))
	area.position = (lo + hi) * 0.5
	_add(parent, area, owner_node)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = hi - lo
	shape.shape = box
	_add(area, shape, owner_node)


# collision_size를 주면 보이는 크기보다 조사 범위를 넓힌다
func _interactable(parent: Node, owner_node: Node, node_name: String, interact_id: String, label_id: String, pos: Vector3, size: Vector3, color: Color, collision_size := Vector3.ZERO) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = node_name
	body.position = pos
	body.set_meta("interact_id", interact_id)
	body.set_meta("interact_label_id", label_id)
	_add(parent, body, owner_node)
	if color.a > 0.0:
		var mesh := MeshInstance3D.new()
		var box_mesh := BoxMesh.new()
		box_mesh.size = size
		mesh.mesh = box_mesh
		mesh.material_override = _mat(color)
		_add(body, mesh, owner_node)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = collision_size if collision_size != Vector3.ZERO else size
	shape.shape = box
	_add(body, shape, owner_node)
	return body


# 그날에만 조사할 수 있는 물건. 평소에는 메타가 day_interact_id로만 있어 조사 안내가 뜨지 않는다.
# day_tag: "2"(2일차), "2n"(2일차 밤), "3", "4"(마지막 밤) … house.activate_day(tag)가 켠다.
# hidden이면 그날에만 보이고 부딪힌다.
func _day_interactable(parent: Node, owner_node: Node, node_name: String, interact_id: String, label_id: String, pos: Vector3, size: Vector3, color: Color, collision_size: Vector3, day_tag: String, hidden: bool) -> StaticBody3D:
	var body := _interactable(parent, owner_node, node_name, interact_id, label_id, pos, size, color, collision_size)
	body.remove_meta("interact_id")
	body.remove_meta("interact_label_id")
	body.set_meta("day_interact_id", interact_id)
	body.set_meta("day_label_id", label_id)
	body.set_meta("day", day_tag)
	if hidden:
		body.set_meta("only_day", day_tag)
		body.visible = false
		for child in body.get_children():
			if child is CollisionShape3D:
				child.disabled = true
	body.add_to_group("day_props", true)
	return body


# 액자 앞면에 사진을 붙인다 (+Z 쪽). 사진 파일이 없으면 아무것도 하지 않는다.
func _photo_face(parent: Node3D, owner_node: Node, path: String, size: Vector2, z: float) -> void:
	if not ResourceLoader.exists(path):
		return
	var photo := MeshInstance3D.new()
	photo.name = "Photo"
	var quad := QuadMesh.new()
	quad.size = size
	photo.mesh = quad
	photo.position = Vector3(0, 0, z)
	var m := StandardMaterial3D.new()
	m.albedo_texture = load(path)
	m.roughness = 0.6
	photo.material_override = m
	_add(parent, photo, owner_node)


# -Z(앞쪽)가 target을 향하게 하는 y 회전(도)
func _yaw_towards(from: Vector3, target: Vector3) -> float:
	var d := target - from
	return rad_to_deg(atan2(-d.x, -d.z))


# ---------- 재질 (텍스처) ----------

# 회색 상자 색 → [텍스처, 색조, 한 장이 덮는 크기(m)]. 텍스처는 tools/gen_textures.py가 만든다.
func _texture_for(color: Color) -> Array:
	var table := [
		[Color(0.72, 0.68, 0.6), "plaster", Color(0.95, 0.93, 0.9), 2.0],     # 흙벽·회벽
		[Color(0.5, 0.47, 0.42), "stone_wall", Color(0.74, 0.73, 0.72), 2.4], # 돌담
		[Color(0.42, 0.3, 0.2), "wood", Color(0.78, 0.72, 0.66), 1.6],        # 마루
		[Color(0.55, 0.56, 0.58), "snow", Color(0.9, 0.91, 0.94), 4.0],       # 눈 덮인 땅
		[Color(0.3, 0.2, 0.12), "wood", Color(0.7, 0.62, 0.55), 1.2],         # 대문
		[Color(0.33, 0.3, 0.27), "road", Color(0.6, 0.58, 0.55), 2.0],        # 부엌 흙바닥
	]
	for row in table:
		if color.is_equal_approx(row[0]):
			return [row[1], row[2], row[3]]
	return []


func _tmat(kind: String, tint := Color(1, 1, 1), tile_m := 2.0, emission := Color(0, 0, 0)) -> StandardMaterial3D:
	var key := "%s|%s|%s|%s" % [kind, tint.to_html(), tile_m, emission.to_html()]
	if _materials.has(key):
		return _materials[key]
	var m := StandardMaterial3D.new()
	m.albedo_texture = load("res://art/textures/%s.jpg" % kind)
	m.albedo_color = tint
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3.ONE / tile_m
	m.roughness = 0.55 if kind.begins_with("tin_roof") else 0.92
	if kind.begins_with("tin_roof"):
		m.metallic = 0.3
	if emission != Color(0, 0, 0):
		m.emission_enabled = true
		m.emission = emission
		m.emission_energy_multiplier = 1.0
		m.emission_texture = m.albedo_texture
		m.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
	_materials[key] = m
	return m


# ---------- 마을 도우미 ----------

# 메시 상자 (CSG보다 가볍다). collide면 StaticBody를 붙인다.
func _solid(parent: Node, owner_node: Node, solid_name: String, from: Vector3, to: Vector3, mat: Material, collide := true) -> MeshInstance3D:
	var lo := Vector3(minf(from.x, to.x), minf(from.y, to.y), minf(from.z, to.z))
	var hi := Vector3(maxf(from.x, to.x), maxf(from.y, to.y), maxf(from.z, to.z))
	var m := MeshInstance3D.new()
	m.name = solid_name
	var bm := BoxMesh.new()
	bm.size = (hi - lo).max(Vector3(0.02, 0.02, 0.02))
	m.mesh = bm
	m.position = (lo + hi) * 0.5
	m.material_override = mat
	_add(parent, m, owner_node)
	if collide:
		_collider(m, owner_node, bm.size)
	return m


func _collider(parent: Node, owner_node: Node, size: Vector3) -> void:
	var body := StaticBody3D.new()
	body.name = "Col"
	_add(parent, body, owner_node)
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = size
	cs.shape = sh
	_add(body, cs, owner_node)


func _smoke(parent: Node, owner_node: Node, smoke_name: String, pos: Vector3, thickness: float, tint := Color(0.78, 0.78, 0.8, 0.55)) -> void:
	var p := CPUParticles3D.new()
	p.name = smoke_name
	p.position = pos
	p.set_script(load("res://systems/smoke_plume.gd"))
	p.set("thickness", thickness)
	p.set("tint", tint)
	_add(parent, p, owner_node)


# 보이지 않는 충돌 상자 (다리 달린 평상처럼 모양과 충돌이 다른 물건)
func _collider_box(parent: Node, owner_node: Node, body_name: String, center: Vector3, size: Vector3) -> void:
	var body := StaticBody3D.new()
	body.name = body_name
	body.position = center
	_add(parent, body, owner_node)
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = size
	cs.shape = sh
	_add(body, cs, owner_node)


# 보이지 않는 벽 (마을 경계)
func _invisible_wall(parent: Node, owner_node: Node, wall_name: String, from: Vector3, to: Vector3) -> void:
	var lo := Vector3(minf(from.x, to.x), minf(from.y, to.y), minf(from.z, to.z))
	var hi := Vector3(maxf(from.x, to.x), maxf(from.y, to.y), maxf(from.z, to.z))
	var holder := Node3D.new()
	holder.name = wall_name
	holder.position = (lo + hi) * 0.5
	_add(parent, holder, owner_node)
	_collider(holder, owner_node, hi - lo)


# 맞배지붕: lo~hi(x,z) 바닥 위 base_y에서 height만큼 솟는다. ridge_x면 용마루가 x 방향.
func _roof(parent: Node, owner_node: Node, roof_name: String, lo: Vector2, hi: Vector2, base_y: float, height: float, mat: Material, ridge_x := true, sag := 0.0) -> MeshInstance3D:
	# 기와지붕은 한옥처럼 처마가 휘고 네 귀가 들린다. 내려앉은 지붕(sag)·함석·슬레이트는 그대로 삼각 지붕.
	if sag == 0.0 and _is_tile(mat):
		return _hanok_roof(parent, owner_node, roof_name, lo, hi, base_y, height, mat, ridge_x)
	var m := MeshInstance3D.new()
	m.name = roof_name
	var prism := PrismMesh.new()
	var w := hi.x - lo.x
	var d := hi.y - lo.y
	# PrismMesh는 x-y 삼각형을 z로 민 모양이라, 용마루가 z 방향이다
	prism.size = Vector3(d, height, w) if ridge_x else Vector3(w, height, d)
	m.mesh = prism
	m.position = Vector3((lo.x + hi.x) * 0.5, base_y + height * 0.5, (lo.y + hi.y) * 0.5)
	m.rotation_degrees = Vector3(0, 90.0 if ridge_x else 0.0, sag)
	m.material_override = mat
	_add(parent, m, owner_node)
	return m


func _is_tile(mat: Material) -> bool:
	var sm := mat as StandardMaterial3D
	return sm != null and sm.albedo_texture != null and sm.albedo_texture.resource_path.ends_with("roof_tile.jpg")


# 한옥 기와지붕: 용마루에서 처마까지 오목하게 휘고, 양 끝(추녀)이 위로 들린다. 앞뒷면 모두 그린다(처마 밑에서 올려다봐도 보이게).
func _hanok_roof(parent: Node, owner_node: Node, roof_name: String, lo: Vector2, hi: Vector2, base_y: float, height: float, mat: Material, ridge_x: bool) -> MeshInstance3D:
	var length := (hi.x - lo.x) if ridge_x else (hi.y - lo.y)
	var depth := (hi.y - lo.y) if ridge_x else (hi.x - lo.x)
	const NU := 14
	const NV := 6
	var curve := height * 0.16     # 지붕면이 오목한 정도
	var lift := minf(0.55, height * 0.28)   # 추녀가 들리는 높이
	var point := func(u: float, v: float, side: float) -> Vector3:
		var e := absf(u * 2.0 - 1.0)
		var y := height * (1.0 - v) - curve * sin(PI * v) + lift * pow(e, 5.0) * v * v
		var x := (u - 0.5) * length * (1.0 + 0.025 * v * v * e)
		return Vector3(x, y, side * v * depth * 0.5 * (1.0 + 0.04 * pow(e, 4.0)))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var quad := func(a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
		for tri in [[a, c, b], [a, d, c]]:
			for p in tri:
				st.add_vertex(p)
	for side in [-1.0, 1.0]:
		for i in NU:
			for j in NV:
				var u0 := float(i) / NU
				var u1 := float(i + 1) / NU
				var v0 := float(j) / NV
				var v1 := float(j + 1) / NV
				quad.call(point.call(u0, v0, side), point.call(u1, v0, side), point.call(u1, v1, side), point.call(u0, v1, side))
	# 박공(양 끝 삼각형): 처마 높이 아래로는 막지 않는다
	for u in [0.0, 1.0]:
		var bottom := Vector3((u - 0.5) * length, height * 0.08, 0)
		for j in NV:
			for side in [-1.0, 1.0]:
				var a: Vector3 = point.call(u, float(j) / NV, side)
				var b: Vector3 = point.call(u, float(j + 1) / NV, side)
				for p in ([a, bottom, b] if (side > 0.0) == (u > 0.5) else [a, b, bottom]):
					st.add_vertex(p)
	st.index()
	st.generate_normals()
	var m := MeshInstance3D.new()
	m.name = roof_name
	m.mesh = st.commit()
	# 처마 밑에서 올려다봐도 보이게 양면으로 그린다
	var key := "twosided|" + str(mat.get_instance_id())
	if not _materials.has(key):
		var two := (mat as StandardMaterial3D).duplicate() as StandardMaterial3D
		two.cull_mode = BaseMaterial3D.CULL_DISABLED
		_materials[key] = two
	mat = _materials[key]
	m.position = Vector3((lo.x + hi.x) * 0.5, base_y, (lo.y + hi.y) * 0.5)
	m.rotation_degrees.y = 0.0 if ridge_x else 90.0
	m.material_override = mat
	_add(parent, m, owner_node)
	# 용마루: 짙은 기와를 한 줄 올린다
	var ridge := MeshInstance3D.new()
	ridge.name = "Ridge"
	var rb := BoxMesh.new()
	rb.size = Vector3(length * 1.01, 0.16, 0.26)
	ridge.mesh = rb
	ridge.position = Vector3(0, height + 0.02, 0)
	ridge.material_override = _mat(Color(0.16, 0.16, 0.17))
	_add(m, ridge, owner_node)
	return m


func _cylinder(parent: Node, owner_node: Node, cyl_name: String, pos: Vector3, radius: float, height: float, mat: Material, top_radius := -1.0, collide := false) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.name = cyl_name
	var cm := CylinderMesh.new()
	cm.bottom_radius = radius
	cm.top_radius = radius if top_radius < 0.0 else top_radius
	cm.height = height
	cm.radial_segments = 10
	m.mesh = cm
	m.position = pos + Vector3(0, height * 0.5, 0)
	m.material_override = mat
	_add(parent, m, owner_node)
	if collide:
		_collider(m, owner_node, Vector3(radius * 1.6, height, radius * 1.6))
	return m


# a에서 b로 잇는 가는 막대 (전깃줄, 금줄)
func _strand(parent: Node, owner_node: Node, strand_name: String, a: Vector3, b: Vector3, thickness: float, mat: Material) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.name = strand_name
	var bm := BoxMesh.new()
	bm.size = Vector3(thickness, thickness, a.distance_to(b))
	m.mesh = bm
	var up := Vector3.UP if absf((b - a).normalized().y) < 0.99 else Vector3.FORWARD   # 수직 줄
	m.transform = Transform3D(Basis.looking_at(b - a, up), (a + b) * 0.5)
	m.material_override = mat
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_add(parent, m, owner_node)
	return m


# 시골집 한 채: 마당을 두른 담 + 남향 본채 + 지붕 + 장독대.
# x0~x1, z0~z1은 담 안쪽 마당. gate_south면 대문이 남쪽 담(z1)에, 아니면 북쪽 담(z0)에 난다.
func _village_house(geo: Node, owner_node: Node, house_name: String, x0: float, z0: float, x1: float, z1: float, gate_south: bool, roof_kind: String, lit: bool, wall_kind := "stone", collapsed := false) -> void:
	var node := Node3D.new()
	node.name = house_name
	_add(geo, node, owner_node)
	var wall_mat := _tmat("stone_wall", Color(0.74, 0.73, 0.72), 2.4) if wall_kind == "stone" else _tmat("concrete", Color(0.82, 0.82, 0.8), 2.0)
	var wh := 1.25 if wall_kind == "stone" else 1.4
	var gx := (x0 + x1) * 0.5
	var gate_z := z1 if gate_south else z0
	var back_z := z0 if gate_south else z1
	_solid(node, owner_node, "WallBack", Vector3(x0, 0, back_z - 0.2), Vector3(x1, wh, back_z + 0.2), wall_mat)
	if collapsed:
		# 무너진 담: 서쪽 담 가운데가 허물어져 낮은 돌무더기만 남았다
		var mid := (z0 + z1) * 0.5
		_solid(node, owner_node, "WallWestA", Vector3(x0 - 0.2, 0, z0), Vector3(x0 + 0.2, wh, mid - 1.5), wall_mat)
		_solid(node, owner_node, "WallWestB", Vector3(x0 - 0.2, 0, mid + 1.5), Vector3(x0 + 0.2, wh, z1), wall_mat)
		_solid(node, owner_node, "Rubble", Vector3(x0 - 0.6, 0, mid - 1.5), Vector3(x0 + 0.5, 0.35, mid + 1.5), wall_mat, false)
	else:
		_solid(node, owner_node, "WallWest", Vector3(x0 - 0.2, 0, z0), Vector3(x0 + 0.2, wh, z1), wall_mat)
	_solid(node, owner_node, "WallEast", Vector3(x1 - 0.2, 0, z0), Vector3(x1 + 0.2, wh, z1), wall_mat)
	_solid(node, owner_node, "WallFrontA", Vector3(x0, 0, gate_z - 0.2), Vector3(gx - 0.9, wh, gate_z + 0.2), wall_mat)
	_solid(node, owner_node, "WallFrontB", Vector3(gx + 0.9, 0, gate_z - 0.2), Vector3(x1, wh, gate_z + 0.2), wall_mat)
	# 본채: 마당 뒤쪽 (남향)
	var bw := (x1 - x0) * 0.68
	var bx0 := gx - bw * 0.5
	var bz0: float
	var bz1: float
	if gate_south:
		bz0 = z0 + 1.0
		bz1 = bz0 + 4.2
	else:
		bz1 = z1 - 1.2
		bz0 = bz1 - 4.2
	var stone_base := _tmat("stone_wall", Color(0.8, 0.8, 0.8), 1.2)
	var plaster := _tmat("plaster", Color(0.92, 0.9, 0.86) if not collapsed else Color(0.6, 0.58, 0.55), 2.0)
	_solid(node, owner_node, "Base", Vector3(bx0 - 0.3, 0, bz0 - 0.3), Vector3(bx0 + bw + 0.3, 0.35, bz1 + 0.3), stone_base)
	_solid(node, owner_node, "Body", Vector3(bx0, 0.35, bz0), Vector3(bx0 + bw, 2.75, bz1), plaster)
	# 마당 쪽 창호: 불이 켜진 집은 한지에 불빛이 비친다
	var front_z := bz1 + 0.03 if gate_south else bz0 - 0.03
	var paper := _tmat("paper_door", Color(1, 1, 1), 1.0, Color(1.0, 0.72, 0.4) if lit else Color(0, 0, 0))
	if not lit:
		paper = _tmat("paper_door", Color(0.55, 0.52, 0.48), 1.0)
	if collapsed:
		paper = _tmat("paper_door", Color(0.25, 0.23, 0.2), 1.0)
	var doors := 3
	for i in doors:
		var cx := bx0 + bw * (i + 0.5) / doors
		_solid(node, owner_node, "Door%d" % i, Vector3(cx - 0.55, 0.75, front_z - 0.03), Vector3(cx + 0.55, 2.35, front_z + 0.03), paper, false)
	# 앞면 나무 기둥과 인방(가로 나무): 흰 벽만 있으면 한옥처럼 안 보인다
	var post_mat := _tmat("wood", Color(0.45, 0.36, 0.3) if not collapsed else Color(0.3, 0.27, 0.25), 1.2)
	var pz0 := front_z - (0.08 if gate_south else -0.02)
	for k in doors + 1:
		var px := bx0 + bw * k / doors
		_solid(node, owner_node, "Post%d" % k, Vector3(px - 0.09, 0.35, pz0 - 0.03), Vector3(px + 0.09, 2.75, pz0 + 0.09), post_mat, false)
	_solid(node, owner_node, "Lintel", Vector3(bx0 - 0.05, 2.45, pz0 - 0.02), Vector3(bx0 + bw + 0.05, 2.62, pz0 + 0.08), post_mat, false)
	_solid(node, owner_node, "Sill", Vector3(bx0 - 0.05, 0.62, pz0 - 0.02), Vector3(bx0 + bw + 0.05, 0.72, pz0 + 0.08), post_mat, false)
	# 툇마루
	var tz0 := bz1 if gate_south else bz0 - 0.9
	_solid(node, owner_node, "Toenmaru", Vector3(bx0, 0.35, tz0), Vector3(bx0 + bw, 0.5, tz0 + 0.9), _tmat("wood", Color(0.85, 0.8, 0.75), 1.2))
	# 지붕
	var roof_mat: Material
	var roof_h := 1.7
	match roof_kind:
		"tile":
			roof_mat = _tmat("roof_tile", Color(0.95, 0.95, 0.98), 1.8)
		"blue":
			roof_mat = _tmat("tin_roof_blue", Color(0.9, 0.9, 0.9), 2.5)
			roof_h = 1.1
		"red":
			roof_mat = _tmat("tin_roof_red", Color(0.9, 0.9, 0.9), 2.5)
			roof_h = 1.1
		_:
			roof_mat = _tmat("concrete", Color(0.45, 0.45, 0.47), 2.5)   # 슬레이트
			roof_h = 1.0
	_roof(node, owner_node, "Roof", Vector2(bx0 - 0.8, bz0 - 0.9), Vector2(bx0 + bw + 0.8, bz1 + 0.9), 2.7, roof_h, roof_mat, true, 7.0 if collapsed else 0.0)
	# 장독대: 마당 구석
	var jar_mat := _mat(Color(0.25, 0.15, 0.1))
	var jx := x1 - 1.6
	var jz := z1 - 1.6 if gate_south else z0 + 1.6
	_solid(node, owner_node, "JangdokBase", Vector3(jx - 0.9, 0, jz - 0.7), Vector3(jx + 0.9, 0.25, jz + 0.7), stone_base)
	for k in 4:
		var jp := Vector3(jx - 0.6 + (k % 2) * 1.2, 0.25, jz - 0.3 + floorf(k / 2.0) * 0.6)
		_cylinder(node, owner_node, "Jar%d" % k, jp, 0.26 - k * 0.03, 0.55 - k * 0.06, jar_mat, 0.18)
	# 대문 옆 연탄재 (2004년 시골)
	var ash := _mat(Color(0.62, 0.6, 0.58))
	for k in 3:
		_cylinder(node, owner_node, "Briquette%d" % k, Vector3(gx + 1.3 + k * 0.32, 0, gate_z + (0.45 if gate_south else -0.45)), 0.075, 0.15 * (1 + k % 2), ash)
	# 사는 집 티: 빨랫줄, 장작, 빈 개집, 평상, 고무대야, 연통, TV 안테나, 경운기 (집마다 조금씩 다르다)
	var yard_near := bz1 + 0.9 if gate_south else bz0 - 0.9
	_house_details(node, owner_node, house_name, x0, x1, gx, yard_near, gate_z, gate_south, bx0, bw, bz0, bz1, 2.7 + roof_h, collapsed, lit)


# 마당 물건. d는 툇마루 끝에서 대문 쪽으로 잰 거리(m).
func _house_details(node: Node3D, owner_node: Node, house_name: String, x0: float, x1: float, gx: float, yard_near: float, gate_z: float, gate_south: bool, bx0: float, bw: float, bz0: float, bz1: float, ridge_y: float, collapsed: bool, lit: bool) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(house_name)
	var dir := 1.0 if gate_south else -1.0
	var depth := absf(gate_z - yard_near) - 0.3
	var at := func(d: float) -> float: return yard_near + dir * d
	var wood := _tmat("wood", Color(0.7, 0.62, 0.55) if not collapsed else Color(0.45, 0.42, 0.4), 1.0)
	var dark := _mat(Color(0.05, 0.045, 0.04))
	var metal := _mat(Color(0.35, 0.36, 0.38))

	# 장작더미: 서쪽 담에 붙여 쌓는다
	if depth > 2.6:
		var h := 0.5 if collapsed else rng.randf_range(0.9, 1.25)
		_solid(node, owner_node, "Firewood", Vector3(x0 + 0.25, 0, at.call(0.3)), Vector3(x0 + 0.8, h, at.call(2.3)), wood)
		_solid(node, owner_node, "FirewoodCover", Vector3(x0 + 0.2, h, at.call(0.25)), Vector3(x0 + 0.85, h + 0.04, at.call(2.35)), _mat(Color(0.15, 0.2, 0.35)), false)

	# 빨랫줄: 겨울이라 내복과 수건이 얼어 있다
	if not collapsed and depth > 4.0 and rng.randf() < 0.7:
		var lz: float = at.call(depth * 0.55)
		var la := Vector3(x0 + 1.3, 1.85, lz)
		var lb := Vector3(gx - 1.2, 1.85, lz)
		_cylinder(node, owner_node, "LinePostA", Vector3(la.x, 0, lz), 0.04, 1.9, metal)
		_cylinder(node, owner_node, "LinePostB", Vector3(lb.x, 0, lz), 0.04, 1.9, metal)
		_strand(node, owner_node, "Line", la, lb, 0.012, dark)
		var cloth_colors := [Color(0.85, 0.82, 0.75), Color(0.55, 0.2, 0.18), Color(0.2, 0.25, 0.4), Color(0.75, 0.7, 0.55)]
		var n := rng.randi_range(2, 4)
		for k in n:
			var cx := lerpf(la.x + 0.4, lb.x - 0.4, (k + 0.5) / n)
			var ch := rng.randf_range(0.4, 0.75)
			_solid(node, owner_node, "Cloth%d" % k, Vector3(cx - 0.22, 1.84 - ch, lz - 0.01), Vector3(cx + 0.22, 1.84, lz + 0.01), _mat(cloth_colors[rng.randi() % cloth_colors.size()]), false)

	# 개집: 대문 안쪽. 마을 어디에도 개는 없다 (짖는 소리는 멀리서만 들린다)
	if depth > 3.0 and (collapsed or rng.randf() < 0.55):
		var dx := gx - 2.3
		var dz: float = at.call(depth - 1.1)
		_solid(node, owner_node, "DogHouse", Vector3(dx - 0.4, 0, dz - 0.35), Vector3(dx + 0.4, 0.65, dz + 0.35), wood)
		_solid(node, owner_node, "DogHouseRoof", Vector3(dx - 0.48, 0.65, dz - 0.43), Vector3(dx + 0.48, 0.71, dz + 0.43), _mat(Color(0.3, 0.12, 0.1)), false)
		_solid(node, owner_node, "DogHouseHole", Vector3(dx - 0.18, 0.05, dz - dir * 0.36), Vector3(dx + 0.18, 0.45, dz - dir * 0.355), dark, false)
		_strand(node, owner_node, "DogChain", Vector3(dx, 0.04, dz - dir * 0.36), Vector3(dx + 0.6, 0.02, dz - dir * 1.3), 0.02, metal)
		_cylinder(node, owner_node, "DogBowl", Vector3(dx + 0.65, 0, dz - dir * 1.0), 0.12, 0.06, _mat(Color(0.6, 0.6, 0.62)), 0.14)

	# 평상: 동쪽, 툇마루 앞
	if not collapsed and depth > 3.5 and rng.randf() < 0.45:
		var px0 := x1 - 3.0
		_solid(node, owner_node, "Pyeongsang", Vector3(px0, 0.38, at.call(0.4)), Vector3(px0 + 1.8, 0.45, at.call(1.6)), wood)
		for k in 4:
			var lx := px0 + 0.1 + (k % 2) * 1.6
			var lzz: float = at.call(0.5 + floorf(k / 2.0) * 1.0)
			_solid(node, owner_node, "PyeongsangLeg%d" % k, Vector3(lx - 0.04, 0, lzz - 0.04), Vector3(lx + 0.04, 0.38, lzz + 0.04), wood, false)
		_collider_box(node, owner_node, "PyeongsangCol", Vector3(px0 + 0.9, 0.22, at.call(1.0)), Vector3(1.8, 0.45, 1.2))

	# 빨간 고무대야
	if depth > 3.0 and rng.randf() < 0.6:
		_cylinder(node, owner_node, "Basin", Vector3(x0 + 1.4, 0, at.call(2.8)), 0.34, 0.24, _mat(Color(0.62, 0.12, 0.1) if not collapsed else Color(0.35, 0.12, 0.1)), 0.4)

	# 연통: 아궁이 쪽 벽에서 나와 위로
	var cz := (bz0 + bz1) * 0.5
	_solid(node, owner_node, "FluePipeH", Vector3(bx0 - 0.9, 0.95, cz - 0.07), Vector3(bx0, 1.09, cz + 0.07), metal, false)
	_cylinder(node, owner_node, "FluePipeV", Vector3(bx0 - 0.97, 0.95, cz), 0.075, 2.4, metal)
	_cylinder(node, owner_node, "FlueCap", Vector3(bx0 - 0.97, 3.35, cz), 0.16, 0.08, metal, 0.02)
	if lit:   # 사람이 사는 집: 연통에서 연기가 난다 (그런데 밖에는 아무도 없다)
		_smoke(node, owner_node, "FlueSmoke", Vector3(bx0 - 0.97, 3.5, cz), 1.0)

	# TV 안테나 (지붕 마루 위)
	if not collapsed and rng.randf() < 0.75:
		var axp := bx0 + bw * rng.randf_range(0.65, 0.85)
		_cylinder(node, owner_node, "AntennaPole", Vector3(axp, ridge_y - 0.1, cz), 0.025, 1.4, metal)
		for k in 3:
			var ay := ridge_y + 0.7 + k * 0.22
			var half := 0.55 - k * 0.12
			_strand(node, owner_node, "AntennaBar%d" % k, Vector3(axp - half, ay, cz), Vector3(axp + half, ay, cz), 0.02, metal)
		_strand(node, owner_node, "AntennaCable", Vector3(axp, ridge_y + 0.1, cz), Vector3(bx0 + bw + 0.1, 1.2, bz1 if gate_south else bz0), 0.012, dark)

	# 경운기: 넓은 마당에만
	if not collapsed and depth > 5.5 and rng.randf() < 0.35:
		var tx := gx + 1.6
		var tz: float = at.call(depth * 0.45)
		var blue := _mat(Color(0.2, 0.32, 0.55))
		_solid(node, owner_node, "TillerEngine", Vector3(tx - 0.3, 0.35, tz - 0.45), Vector3(tx + 0.3, 0.85, tz + 0.25), blue)
		_solid(node, owner_node, "TillerBed", Vector3(tx - 0.55, 0.45, tz + 0.3), Vector3(tx + 0.55, 0.75, tz + 1.6), _mat(Color(0.36, 0.24, 0.17)))
		for side in [-1, 1]:
			var w := _cylinder(node, owner_node, "TillerWheel%d" % (side + 1), Vector3(tx + side * 0.38, 0.32, tz - 0.1), 0.32, 0.14, dark)
			w.rotation_degrees.z = 90
		_strand(node, owner_node, "TillerHandleL", Vector3(tx - 0.2, 0.85, tz - 0.45), Vector3(tx - 0.35, 1.1, tz - 1.5 * dir), 0.04, metal)
		_strand(node, owner_node, "TillerHandleR", Vector3(tx + 0.2, 0.85, tz - 0.45), Vector3(tx + 0.35, 1.1, tz - 1.5 * dir), 0.04, metal)


func _pine(_parent: Node, _owner_node: Node, _tree_name: String, pos: Vector3, h: float) -> void:
	# 소나무는 한꺼번에 MultiMesh로 그린다 (iPad: 그리기 호출 수백 개 → 4개). _flush_pines가 만든다.
	if pos.y == 0.0:
		pos.y = TerrainHeight.height(pos.x, pos.z)   # 언덕 위에 심는다
	_pines.append([pos, h])


func _flush_pines(parent: Node, owner_node: Node) -> void:
	if _pines.is_empty():
		return
	var forest := Node3D.new()
	forest.name = "PineForest"
	forest.set_script(load("res://spaces/pine_forest.gd"))
	var positions := PackedVector3Array()
	var heights := PackedFloat32Array()
	for p in _pines:
		positions.append(p[0])
		heights.append(p[1])
	forest.set("positions", positions)
	forest.set("heights", heights)
	forest.set("bark", _tmat("bark", Color(0.8, 0.8, 0.8), 1.0))
	forest.set("needles", _mat(Color(0.1, 0.16, 0.12)))
	forest.set("snowy", _mat(Color(0.72, 0.76, 0.8)))
	_add(parent, forest, owner_node)
	_pines.clear()


func _bare_tree(parent: Node, owner_node: Node, tree_name: String, pos: Vector3, h: float, rng: RandomNumberGenerator) -> void:
	pos.y += TerrainHeight.height(pos.x, pos.z)
	var bark := _tmat("bark", Color(0.7, 0.7, 0.7), 1.0)
	_cylinder(parent, owner_node, tree_name + "Trunk", pos, 0.12 * h / 5.0 + 0.05, h * 0.6, bark, 0.06 * h / 5.0 + 0.03)
	for i in 4:
		var a := rng.randf() * TAU
		var start := pos + Vector3(0, h * (0.45 + 0.1 * i), 0)
		var tip := start + Vector3(cos(a) * h * 0.3, h * 0.28, sin(a) * h * 0.3)
		_strand(parent, owner_node, "%sBranch%d" % [tree_name, i], start, tip, 0.07, bark)


# 전봇대 (2004년 시멘트 전봇대) — 꼭대기 위치를 돌려준다
func _pole(parent: Node, owner_node: Node, pole_name: String, pos: Vector3) -> Vector3:
	var concrete := _tmat("concrete", Color(0.7, 0.7, 0.68), 1.5)
	_cylinder(parent, owner_node, pole_name, pos, 0.16, 8.0, concrete, 0.11, true)
	_solid(parent, owner_node, pole_name + "Arm", pos + Vector3(-0.7, 7.3, -0.06), pos + Vector3(0.7, 7.42, 0.06), concrete, false)
	return pos + Vector3(0, 7.4, 0)


# ---------- 마을 (🟡 제안: 배산임수 집촌 — 뒷산 아래 집들, 앞에 개울과 논, 마을 입구에 장승·당산나무·정자) ----------
# 참고: 실제 한국 농촌 마을 지도의 일반적인 구조(마을 안길 + 고샅, 돌담, 마을회관, 앞 개울, 들판,
#   입구의 당산나무와 장승, 뒷산 당집). 실제 마을을 그대로 옮긴 것은 아니다.
# 좌표: 할머니 댁(x -3~18, z -6~12)과 골목(x 7.5~10.5, z 12~40)은 그대로 두고 그 둘레로 넓힌다.
#   마을 안길: z 40~44 (동서). 마을 입구 길: x 18~22 (남북, z 44~110). 개울: z 66~70.
func _build_village(geo: Node3D, owner_node: Node) -> void:
	var village := Node3D.new()
	village.name = "Village"
	_add(geo, village, owner_node)
	var rng := RandomNumberGenerator.new()
	rng.seed = 2004
	var snow := _tmat("snow", Color(0.9, 0.91, 0.94), 4.0)
	var road := _tmat("road", Color(0.85, 0.83, 0.8), 3.0)
	var concrete := _tmat("concrete", Color(0.75, 0.75, 0.73), 2.0)
	var wood := _tmat("wood", Color(0.8, 0.75, 0.7), 1.2)

	# 땅: 개울 자리만 비운다
	_solid(village, owner_node, "GroundNorth", Vector3(-62, -0.2, -34), Vector3(76, 0, 66), snow)
	_solid(village, owner_node, "GroundSouth", Vector3(-62, -0.2, 70), Vector3(76, 0, 114), snow)
	# 빈 땅의 높낮이 (systems/terrain_height.gd). 메시·충돌은 실행할 때 만든다.
	var terrain := Node3D.new()
	terrain.name = "Terrain"
	terrain.set_script(load("res://systems/terrain.gd"))
	terrain.set("material", snow)
	_add(village, terrain, owner_node)
	_solid(village, owner_node, "StreamBed", Vector3(-62, -1.1, 66), Vector3(76, -0.9, 70), _tmat("stone_wall", Color(0.4, 0.4, 0.42), 1.2))
	var water := StandardMaterial3D.new()
	water.albedo_color = Color(0.08, 0.1, 0.12)
	water.metallic = 0.6
	water.roughness = 0.08
	_solid(village, owner_node, "StreamWater", Vector3(-62, -0.62, 66), Vector3(76, -0.6, 70), water, false)
	_solid(village, owner_node, "StreamIceN", Vector3(-62, -0.6, 66), Vector3(76, -0.55, 66.6), _mat(Color(0.75, 0.8, 0.86)), false)
	_solid(village, owner_node, "StreamIceS", Vector3(-62, -0.6, 69.4), Vector3(76, -0.55, 70), _mat(Color(0.75, 0.8, 0.86)), false)
	# 개울가에 빠지지 않게 (다리 자리만 비운다)
	_invisible_wall(village, owner_node, "StreamGuardNW", Vector3(-62, 0, 65.6), Vector3(17.8, 2, 66))
	_invisible_wall(village, owner_node, "StreamGuardNE", Vector3(22.2, 0, 65.6), Vector3(76, 2, 66))
	_invisible_wall(village, owner_node, "StreamGuardSW", Vector3(-62, 0, 70), Vector3(17.8, 2, 70.4))
	_invisible_wall(village, owner_node, "StreamGuardSE", Vector3(22.2, 0, 70), Vector3(76, 2, 70.4))
	# 시멘트 다리 + 낮은 난간
	_solid(village, owner_node, "Bridge", Vector3(17.6, -0.3, 65.2), Vector3(22.4, 0.02, 70.8), concrete)
	_solid(village, owner_node, "BridgeRailW", Vector3(17.6, 0, 65.4), Vector3(17.9, 0.6, 70.6), concrete)
	_solid(village, owner_node, "BridgeRailE", Vector3(22.1, 0, 65.4), Vector3(22.4, 0.6, 70.6), concrete)

	# 길: 마을 안길, 입구 길, 골목 바닥, 산 입구 길
	_solid(village, owner_node, "MainLane", Vector3(-56, 0.0, 40), Vector3(72, 0.03, 44), road, false)
	_solid(village, owner_node, "EntranceRoad", Vector3(18, 0.0, 44), Vector3(22, 0.03, 112), road, false)
	_solid(village, owner_node, "AlleyFloor", Vector3(7.5, 0.0, 12), Vector3(10.5, 0.03, 40), road, false)
	_solid(village, owner_node, "MountainPath", Vector3(-40, 0.0, -6), Vector3(-37, 0.03, 40), road, false)

	# 길 북쪽 집들 (대문은 남쪽, 안길 쪽)
	_village_house(village, owner_node, "HouseW1", -22, 25, -10, 39, true, "blue", true)
	_village_house(village, owner_node, "HouseW2", -35, 26, -24, 39, true, "tile", false)
	_village_house(village, owner_node, "HouseW0", -9.5, 30, -0.5, 39, true, "red", false, "cement")
	_village_house(village, owner_node, "HouseE1", 17, 26, 28, 39, true, "red", true)
	_village_house(village, owner_node, "HouseE2", 30, 26, 42, 39, true, "tile", true)
	_village_house(village, owner_node, "HouseE3", 44, 24, 56, 39, true, "slate", false, "cement")
	# 마을 끝 빈집 (원안: 이장·할머니가 들어가지 말라고 한 곳). 담이 허물어져 있고 지붕이 내려앉았다.
	_village_house(village, owner_node, "EmptyHouse", -53, 24, -42, 39, true, "tile", false, "stone", true)
	# 길 남쪽 집들 (대문은 북쪽, 안길 쪽)
	_village_house(village, owner_node, "HouseS1", -6, 45, 6, 57, false, "blue", false)
	_village_house(village, owner_node, "HouseS2", -20, 45, -8, 57, false, "tile", true)
	_village_house(village, owner_node, "HouseS3", 40, 45, 52, 56, false, "red", false, "cement")

	# 마을회관 (원안 장소 목록: 명절인데 유독 신발이 많다)
	var hall := Node3D.new()
	hall.name = "VillageHall"
	_add(village, hall, owner_node)
	_solid(hall, owner_node, "Body", Vector3(24, 0, 47), Vector3(36, 3.2, 55), concrete)
	_solid(hall, owner_node, "RoofSlab", Vector3(23.6, 3.2, 46.6), Vector3(36.4, 3.45, 55.4), _tmat("concrete", Color(0.5, 0.5, 0.5), 2.0))
	_solid(hall, owner_node, "Sign", Vector3(27.5, 2.55, 46.9), Vector3(32.5, 3.05, 46.97), _mat(Color(0.85, 0.85, 0.8)), false)
	var fluorescent := _mat(Color(0.75, 0.85, 0.95))
	fluorescent.emission_enabled = true
	fluorescent.emission = Color(0.75, 0.88, 1.0)
	fluorescent.emission_energy_multiplier = 1.4
	for i in 3:
		var wx := 25.0 + i * 4.0 if i < 2 else 33.0
		_solid(hall, owner_node, "Window%d" % i, Vector3(wx, 1.1, 46.92), Vector3(wx + 2.0, 2.2, 46.97), fluorescent, false)
	_solid(hall, owner_node, "Door", Vector3(29.2, 0, 46.9), Vector3(30.8, 2.2, 46.97), _mat(Color(0.18, 0.2, 0.22)), false)
	# 문 앞에 신발이 잔뜩
	var shoe_colors := [Color(0.1, 0.1, 0.1), Color(0.35, 0.3, 0.25), Color(0.6, 0.6, 0.62), Color(0.2, 0.22, 0.3)]
	for i in 12:
		var sx := 28.6 + (i % 6) * 0.48 + rng.randf_range(-0.08, 0.08)
		var sz := 46.2 + floorf(i / 6.0) * 0.35
		_solid(hall, owner_node, "Shoe%d" % i, Vector3(sx, 0, sz), Vector3(sx + 0.13, 0.1, sz + 0.28), _mat(shoe_colors[i % 4]), false)
	# 마을 방송 스피커 기둥
	var speaker_top := _pole(hall, owner_node, "SpeakerPole", Vector3(23.2, 0, 45.6))
	for k in 2:
		var horn := _cylinder(hall, owner_node, "Horn%d" % k, speaker_top + Vector3(0, -0.6, 0), 0.32, 0.6, _mat(Color(0.72, 0.72, 0.7)), 0.06)
		horn.rotation_degrees = Vector3(90, 0, 90.0 + k * 180.0)

	_build_feast_prep(village, owner_node)

	# 공동 우물 (안길 남쪽 공터): 돌 테두리, 나무 뚜껑, 두레박
	var well := Node3D.new()
	well.name = "Well"
	_add(village, well, owner_node)
	var well_stone := _tmat("stone_wall", Color(0.75, 0.74, 0.72), 1.0)
	_cylinder(well, owner_node, "Ring", Vector3(12.0, 0, 49.0), 0.85, 0.75, well_stone, -1.0, true)
	_cylinder(well, owner_node, "Lid", Vector3(12.0, 0.75, 49.0), 0.8, 0.06, _tmat("wood", Color(0.6, 0.52, 0.45), 0.8))
	for side in [-1.0, 1.0]:
		_cylinder(well, owner_node, "Post%d" % int(side), Vector3(12.0 + side * 0.95, 0, 49.0), 0.07, 2.0, wood)
	_strand(well, owner_node, "Beam", Vector3(11.0, 1.95, 49.0), Vector3(13.0, 1.95, 49.0), 0.09, wood)
	_strand(well, owner_node, "BucketRope", Vector3(12.0, 1.95, 49.0), Vector3(12.0, 1.15, 49.0), 0.015, rope_mat_early())
	_cylinder(well, owner_node, "Bucket", Vector3(12.0, 0.95, 49.0), 0.13, 0.2, _mat(Color(0.35, 0.3, 0.26)), 0.15)
	# 빨래터: 개울가 넓적한 돌 (겨울이라 아무도 없다)
	for k in 5:
		var bx := -12.0 + k * 1.3
		_solid(village, owner_node, "LaundryStone%d" % k, Vector3(bx, -0.55, 65.7), Vector3(bx + 1.0, -0.35, 66.5), _tmat("stone_wall", Color(0.6, 0.6, 0.62), 0.8), false)

	# 마을 입구: 장승 한 쌍, 당산나무(금줄), 정자, 버스 정류장
	var entrance := Node3D.new()
	entrance.name = "Entrance"
	_add(village, entrance, owner_node)
	var bark := _tmat("bark", Color(0.85, 0.82, 0.78), 1.0)
	for side in [-1, 1]:
		var jx := 20.0 + float(side) * 3.0
		var post := _cylinder(entrance, owner_node, "Jangseung%s" % ("W" if side < 0 else "E"), Vector3(jx, 0, 100), 0.26, 2.7, bark, 0.24, true)
		var face_mat := _mat(Color(0.05, 0.04, 0.04))
		for e in [-1, 1]:
			_solid(entrance, owner_node, "JangseungEye%d%d" % [side, e], Vector3(jx + e * 0.1 - 0.05, 2.25, 100.22), Vector3(jx + e * 0.1 + 0.05, 2.33, 100.28), face_mat, false)
		_solid(entrance, owner_node, "JangseungMouth%d" % side, Vector3(jx - 0.12, 1.95, 100.22), Vector3(jx + 0.12, 2.0, 100.28), face_mat, false)
		_cylinder(entrance, owner_node, "JangseungHat%d" % side, Vector3(jx, 2.7, 100), 0.3, 0.35, _mat(Color(0.1, 0.1, 0.1)), 0.18)
		post.set_meta("note", "장승")
	# 당산나무 + 금줄 (흰 종이가 매달린 새끼줄)
	_cylinder(entrance, owner_node, "DangsanTrunk", Vector3(30, 0, 96), 0.95, 4.5, bark, 0.7, true)
	for i in 7:
		var a := TAU * i / 7.0 + 0.3
		var start := Vector3(30, 3.6 + (i % 3) * 0.4, 96)
		var tip := start + Vector3(cos(a) * 4.5, 2.5 + (i % 2), sin(a) * 4.5)
		_strand(entrance, owner_node, "DangsanBranch%d" % i, start, tip, 0.22, bark)
		_strand(entrance, owner_node, "DangsanTwig%d" % i, tip, tip + Vector3(cos(a + 0.6) * 1.8, 1.2, sin(a + 0.6) * 1.8), 0.08, bark)
	var rope := _mat(Color(0.7, 0.62, 0.45))
	var paper_strip := _mat(Color(0.95, 0.94, 0.9))
	for i in 10:
		var a0 := TAU * i / 10.0
		var a1 := TAU * (i + 1) / 10.0
		var p0 := Vector3(30 + cos(a0) * 0.98, 1.5, 96 + sin(a0) * 0.98)
		var p1 := Vector3(30 + cos(a1) * 0.98, 1.5, 96 + sin(a1) * 0.98)
		_strand(entrance, owner_node, "Geumjul%d" % i, p0, p1, 0.05, rope)
		_solid(entrance, owner_node, "GeumjulPaper%d" % i, p0 + Vector3(-0.04, -0.3, -0.04), p0 + Vector3(0.04, 0, 0.04), paper_strip, false)
	# 정자
	_solid(entrance, owner_node, "PavilionFloor", Vector3(32, 0, 100), Vector3(36.5, 0.55, 104.5), wood)
	for cx in [32.2, 36.3]:
		for cz in [100.2, 104.3]:
			_cylinder(entrance, owner_node, "PavilionPost%s%s" % [cx, cz], Vector3(cx, 0.55, cz), 0.12, 2.3, wood, -1.0, true)
	_roof(entrance, owner_node, "PavilionRoof", Vector2(31.3, 99.3), Vector2(37.2, 105.2), 2.85, 1.3, _tmat("roof_tile", Color(0.95, 0.95, 0.98), 1.8), true)
	# 버스 정류장 (하루 몇 번 다니는 군내버스)
	_solid(entrance, owner_node, "BusStopBack", Vector3(13.4, 0, 103.8), Vector3(16.6, 2.3, 104.0), concrete)
	_solid(entrance, owner_node, "BusStopRoof", Vector3(13.2, 2.3, 102.6), Vector3(16.8, 2.42, 104.1), _tmat("tin_roof_blue", Color(0.9, 0.9, 0.9), 2.0), false)
	_solid(entrance, owner_node, "BusStopBench", Vector3(13.8, 0.4, 103.2), Vector3(16.2, 0.48, 103.7), wood)
	_cylinder(entrance, owner_node, "BusSignPole", Vector3(17.2, 0, 102.6), 0.04, 2.4, _mat(Color(0.6, 0.6, 0.6)))
	_solid(entrance, owner_node, "BusSign", Vector3(16.95, 2.0, 102.58), Vector3(17.45, 2.5, 102.62), _mat(Color(0.2, 0.35, 0.7)), false)

	# 산 입구: 마을 끝 빈집 옆으로 뒷산 오르는 길, 금줄로 막혀 있다 (원안: 3일차 아저씨와 접촉)
	var mountain_gate := Node3D.new()
	mountain_gate.name = "MountainEntrance"
	_add(village, mountain_gate, owner_node)
	_cylinder(mountain_gate, owner_node, "RopePostW", Vector3(-40.6, 0, 2), 0.1, 1.8, bark, -1.0, true)
	_cylinder(mountain_gate, owner_node, "RopePostE", Vector3(-36.4, 0, 2), 0.1, 1.8, bark, -1.0, true)
	_strand(mountain_gate, owner_node, "Rope", Vector3(-40.6, 1.45, 2), Vector3(-36.4, 1.5, 2), 0.05, rope)
	for i in 6:
		var px := -40.2 + i * 0.75
		_solid(mountain_gate, owner_node, "RopePaper%d" % i, Vector3(px - 0.05, 1.12, 1.98), Vector3(px + 0.05, 1.45, 2.02), paper_strip, false)
	_invisible_wall(mountain_gate, owner_node, "RopeBlock", Vector3(-41, 0, 1.4), Vector3(-36, 3, 1.8))
	# 금줄 너머 숲길, 아저씨의 움막, 뒷산 당집 (3일차·마지막 밤)
	_build_forest(village, owner_node, rope, paper_strip)

	# 논 (눈 덮인 그루터기, 논둑) — 개울 북쪽 한 줄, 남쪽 세 줄
	var paddy := _tmat("paddy", Color(0.95, 0.95, 0.97), 3.0)
	var bank := _tmat("snow", Color(0.85, 0.86, 0.9), 3.0)
	for row in [[58.5, 65.0], [72.0, 79.5], [80.5, 88.0], [89.0, 96.0]]:
		for x in range(-54, 72, 12):
			if x + 12 > 16 and x < 24:
				continue   # 입구 길 자리
			_solid(village, owner_node, "Paddy%d_%d" % [x, int(row[0])], Vector3(x + 0.3, -0.08, row[0]), Vector3(x + 11.7, 0.0, row[1]), paddy, false)
			_solid(village, owner_node, "Bank%d_%d" % [x, int(row[0])], Vector3(x, 0, row[1]), Vector3(x + 12, 0.28, row[1] + 0.45), bank, false)
	# 비닐하우스 두 동
	var vinyl := StandardMaterial3D.new()
	vinyl.albedo_color = Color(0.85, 0.88, 0.9, 0.55)
	vinyl.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	vinyl.roughness = 0.3
	for i in 2:
		var gh := MeshInstance3D.new()
		gh.name = "Greenhouse%d" % i
		var half := CylinderMesh.new()
		half.top_radius = 2.6
		half.bottom_radius = 2.6
		half.height = 14.0
		half.radial_segments = 14
		gh.mesh = half
		gh.position = Vector3(48 + i * 7, 0.0, 81)
		gh.rotation_degrees = Vector3(90, 0, 0)
		gh.material_override = vinyl
		_add(village, gh, owner_node)
		_collider(gh, owner_node, Vector3(5.2, 14, 5.2))

	# 전봇대와 전깃줄: 안길 남쪽 가장자리, 입구 길 동쪽 가장자리
	var wire := _mat(Color(0.05, 0.05, 0.05))
	var tops: Array[Vector3] = []
	for x in range(-48, 70, 14):
		tops.append(_pole(village, owner_node, "PoleLane%d" % x, Vector3(x, 0, 44.6)))
	for i in range(tops.size() - 1):
		_strand(village, owner_node, "WireLane%d" % i, tops[i], tops[i + 1], 0.025, wire)
	var road_tops: Array[Vector3] = []
	for z in range(50, 110, 14):
		road_tops.append(_pole(village, owner_node, "PoleRoad%d" % z, Vector3(22.8, 0, z)))
	for i in range(road_tops.size() - 1):
		_strand(village, owner_node, "WireRoad%d" % i, road_tops[i], road_tops[i + 1], 0.025, wire)
	# 보안등 갓 (불빛은 _build_village_lights)
	for p in [Vector3(-20, 0, 44.6), Vector3(22, 0, 44.6), Vector3(22.8, 0, 92), Vector3(-48, 0, 44.6)]:
		_solid(village, owner_node, "LampHead%d" % int(p.x * 10 + p.z), p + Vector3(-0.5, 5.6, -0.18), p + Vector3(0.0, 5.75, 0.18), _mat(Color(0.3, 0.3, 0.3)), false)

	# 나무: 뒷산 소나무, 마을 사이 감나무·잡목
	for i in 70:
		var px := rng.randf_range(-58, 72)
		var pz := rng.randf_range(-33, -8)
		if px > -6 and px < 20 and pz > -8:
			continue
		if px > -50 and px < -20 and pz < -6:
			continue   # 숲길·움막·당집 자리는 따로 심는다
		_pine(village, owner_node, "Pine%d" % i, Vector3(px, 0, pz), rng.randf_range(5, 9))
	for p in [Vector3(-14, 0, 22), Vector3(-29, 0, 23), Vector3(13, 0, 22), Vector3(46, 0, 21), Vector3(-46, 0, 21),
			Vector3(2, 0, 60), Vector3(-30, 0, 60), Vector3(38, 0, 61), Vector3(60, 0, 50), Vector3(-50, 0, 50), Vector3(25, 0, 22)]:
		_bare_tree(village, owner_node, "Tree%d" % int(p.x * 100 + p.z), p, rng.randf_range(4, 6.5), rng)

	# 둘레 산 (안개 너머 실루엣)
	var hill := _tmat("snow", Color(0.32, 0.35, 0.42), 14.0)
	_roof(village, owner_node, "RidgeNorth", Vector2(-110, -100), Vector2(130, -34), 0, 42, hill, true)
	_roof(village, owner_node, "RidgeWest", Vector2(-130, -40), Vector2(-62, 130), 0, 30, hill, false)
	_roof(village, owner_node, "RidgeEast", Vector2(76, -40), Vector2(140, 130), 0, 34, hill, false)
	_roof(village, owner_node, "RidgeSouth", Vector2(-110, 114), Vector2(130, 170), 0, 22, hill, true)
	# 봉우리들: 산 능선이 한 줄로 보이지 않게
	for i in 14:
		var cx := rng.randf_range(-100, 120)
		var cz := rng.randf_range(-90, -45)
		var w := rng.randf_range(30, 60)
		var peak := _roof(village, owner_node, "Peak%d" % i, Vector2(cx - w * 0.5, cz - w * 0.4), Vector2(cx + w * 0.5, cz + w * 0.4), 0, rng.randf_range(35, 60), hill, rng.randf() > 0.5)
		peak.rotation_degrees.y += rng.randf_range(-25, 25)
	for i in 8:
		var side := -1.0 if i % 2 == 0 else 1.0
		var cx := 100.0 * side + rng.randf_range(-10, 10)
		var cz := rng.randf_range(-20, 120)
		_roof(village, owner_node, "SidePeak%d" % i, Vector2(cx - 25, cz - 20), Vector2(cx + 25, cz + 20), 0, rng.randf_range(28, 45), hill, false)
	# 산 아래 솔숲 (언덕 위)
	for i in 16:
		var px := rng.randf_range(31, 44)
		var pz := rng.randf_range(8, 24)
		_pine(village, owner_node, "FootPine%d" % i, Vector3(px, (1.0 - absf(px - 37.0) / 9.0) * 8.0 - 0.5, pz), rng.randf_range(4, 7))

	_flush_pines(village, owner_node)
	# iPad 성능: 작은 물건은 멀리서 그리지 않고, 아주 작은 것은 그림자도 만들지 않는다
	_cull_small(village)

	# 마을 경계 (보이지 않는 벽)
	_invisible_wall(village, owner_node, "BoundW", Vector3(-58.5, 0, -34), Vector3(-58, 4, 114))
	_invisible_wall(village, owner_node, "BoundE", Vector3(72, 0, -34), Vector3(72.5, 4, 114))
	# 북쪽 경계: 금줄 너머 숲(x -48~-22)만 더 들어갈 수 있다
	_invisible_wall(village, owner_node, "BoundN_W", Vector3(-58, 0, -12), Vector3(-48, 4, -11.5))
	_invisible_wall(village, owner_node, "BoundN_E", Vector3(-22, 0, -12), Vector3(72, 4, -11.5))
	_invisible_wall(village, owner_node, "BoundForestW", Vector3(-48.5, 0, -36), Vector3(-48, 4, -11.5))
	_invisible_wall(village, owner_node, "BoundForestE", Vector3(-22, 0, -36), Vector3(-21.5, 4, -11.5))
	_invisible_wall(village, owner_node, "BoundForestN", Vector3(-48, 0, -36.5), Vector3(-22, 4, -36))
	_invisible_wall(village, owner_node, "BoundS", Vector3(-58, 0, 110), Vector3(72, 4, 110.5))


# 금줄 너머: 숲길(x -40~-37) → 왼쪽 움막(아저씨) / 끝에 당집 공터. 소나무가 빽빽하다.
# 3일차·마지막 밤: 마을회관 앞 잔치 준비 (흰 천막, 가마솥 두 개, 전 부치는 상, 장작).
# 원안: 「오늘은 다들 마을 일 도와야 돼」. 날짜 태그 "3,4" — house.activate_day가 보이고 숨긴다.
func _build_feast_prep(village: Node, owner_node: Node) -> void:
	var prep := Node3D.new()
	prep.name = "FeastPrep"
	prep.set_meta("only_day", "3,4")
	prep.add_to_group("day_scenery", true)
	prep.visible = false
	_add(village, prep, owner_node)
	var canvas := _mat(Color(0.9, 0.9, 0.88))
	var metal := _mat(Color(0.5, 0.5, 0.52))
	# 천막
	for k in 4:
		var px := 32.2 + (k % 2) * 4.0
		var pz := 43.9 + floorf(k / 2.0) * 2.8
		_cylinder(prep, owner_node, "TentPole%d" % k, Vector3(px, 0, pz), 0.03, 2.3, metal)
	_solid(prep, owner_node, "TentTop", Vector3(32.0, 2.3, 43.7), Vector3(36.4, 2.38, 46.9), canvas, false)
	_roof(prep, owner_node, "TentPeak", Vector2(32.0, 43.7), Vector2(36.4, 46.9), 2.38, 0.35, canvas, true)
	# 상 위에 전 부친 쟁반
	var table := _mat(Color(0.55, 0.42, 0.3))
	_solid(prep, owner_node, "Table", Vector3(32.6, 0.7, 44.6), Vector3(35.8, 0.75, 45.4), table)
	_solid(prep, owner_node, "TableLegs", Vector3(32.7, 0, 44.7), Vector3(35.7, 0.7, 45.3), _mat(Color(0.3, 0.3, 0.32)), false)
	for k in 4:
		var tx := 33.0 + k * 0.75
		_cylinder(prep, owner_node, "Tray%d" % k, Vector3(tx, 0.75, 45.0), 0.3, 0.03, _mat(Color(0.75, 0.75, 0.78)))
		for j in 5:
			var a := j * TAU / 5.0
			_cylinder(prep, owner_node, "Jeon%d_%d" % [k, j], Vector3(tx + cos(a) * 0.15, 0.78, 45.0 + sin(a) * 0.15), 0.07, 0.015, _mat(Color(0.85, 0.65, 0.25)))
	_cylinder(prep, owner_node, "Griddle", Vector3(35.3, 0, 46.2), 0.35, 0.55, _mat(Color(0.15, 0.15, 0.16)), 0.4)
	_cylinder(prep, owner_node, "Basin", Vector3(32.7, 0, 46.3), 0.4, 0.3, _mat(Color(0.62, 0.12, 0.1)), 0.46)
	# 가마솥 두 개: 시멘트 블록 아궁이 위, 불빛
	var block := _tmat("concrete", Color(0.7, 0.7, 0.68), 1.0)
	var iron := _mat(Color(0.08, 0.08, 0.08))
	var ember := _mat(Color(1.0, 0.45, 0.15))
	ember.emission_enabled = true
	ember.emission = Color(1.0, 0.45, 0.15)
	ember.emission_energy_multiplier = 2.0
	for k in 2:
		var cx := 25.2 + k * 1.8
		_solid(prep, owner_node, "Stove%d" % k, Vector3(cx - 0.55, 0, 44.9), Vector3(cx + 0.55, 0.55, 45.9), block)
		_solid(prep, owner_node, "Ember%d" % k, Vector3(cx - 0.25, 0.05, 44.88), Vector3(cx + 0.25, 0.3, 44.9), ember, false)
		_cylinder(prep, owner_node, "Cauldron%d" % k, Vector3(cx, 0.5, 45.4), 0.45, 0.45, iron, 0.6)
		_cylinder(prep, owner_node, "CauldronLid%d" % k, Vector3(cx, 0.95, 45.4), 0.55, 0.06, _mat(Color(0.45, 0.32, 0.2)), 0.5)
		_smoke(prep, owner_node, "Steam%d" % k, Vector3(cx, 1.05, 45.4), 2.2, Color(0.95, 0.95, 0.96, 0.7))
	_solid(prep, owner_node, "Firewood", Vector3(24.2, 0, 46.2), Vector3(28.0, 0.5, 46.8), _tmat("wood", Color(0.7, 0.62, 0.55), 1.0))
	var glow := OmniLight3D.new()
	glow.name = "StoveGlow"
	glow.position = Vector3(26.1, 0.6, 44.6)
	glow.light_color = Color(1.0, 0.55, 0.25)
	glow.light_energy = 0.8
	glow.omni_range = 4.0
	glow.set_script(load("res://spaces/fire_light.gd"))
	_add(prep, glow, owner_node)
	# 다른 날에는 보이지도 막히지도 않는다
	for shape in prep.find_children("*", "CollisionShape3D", true, false):
		shape.disabled = true


func _build_forest(village: Node, owner_node: Node, rope: Material, paper_strip: Material) -> void:
	var forest := Node3D.new()
	forest.name = "Forest"
	_add(village, forest, owner_node)
	var rng := RandomNumberGenerator.new()
	rng.seed = 1984
	_solid(forest, owner_node, "ForestPath", Vector3(-40, 0.0, -30), Vector3(-37, 0.03, -6), _tmat("road", Color(0.55, 0.5, 0.45), 3.0), false)
	_solid(forest, owner_node, "HideoutTrail", Vector3(-44, 0.0, -20), Vector3(-40, 0.03, -18), _tmat("road", Color(0.55, 0.5, 0.45), 3.0), false)
	# 빽빽한 솔숲 (길과 공터는 비운다)
	for i in 70:
		var px := rng.randf_range(-48, -22)
		var pz := rng.randf_range(-35, -7)
		if px > -41.5 and px < -35.5:
			continue
		if px > -47 and px < -40 and pz > -23 and pz < -15:
			continue   # 움막
		if px > -37 and px < -24 and pz > -34 and pz < -23:
			continue   # 당집 공터
		_pine(forest, owner_node, "ForestPine%d" % i, Vector3(px, 0, pz), rng.randf_range(6, 10))
	# 아저씨의 움막 (나무 벽 + 짚 지붕)
	var hut := Node3D.new()
	hut.name = "Hideout"
	_add(forest, hut, owner_node)
	var plank := _tmat("wood", Color(0.45, 0.4, 0.36), 1.0)
	_solid(hut, owner_node, "Back", Vector3(-46.5, 0, -22.2), Vector3(-42.5, 2.3, -22.0), plank)
	_solid(hut, owner_node, "West", Vector3(-46.7, 0, -22.2), Vector3(-46.5, 2.3, -18.5), plank)
	_solid(hut, owner_node, "East", Vector3(-42.5, 0, -22.2), Vector3(-42.3, 2.3, -20.2), plank)
	_roof(hut, owner_node, "Thatch", Vector2(-47.2, -22.8), Vector2(-41.8, -17.8), 2.3, 1.0, _tmat("paddy", Color(0.55, 0.45, 0.32), 1.5), true, 4.0)
	for k in 4:
		_solid(hut, owner_node, "Bag%d" % k, Vector3(-46.2 + k * 0.5, 0, -21.9), Vector3(-45.8 + k * 0.5, 0.35 + (k % 2) * 0.1, -21.55), _mat([Color(0.2, 0.25, 0.35), Color(0.4, 0.2, 0.15), Color(0.15, 0.15, 0.15), Color(0.3, 0.35, 0.25)][k]), false)
	_solid(hut, owner_node, "Shoe", Vector3(-44.0, 0, -21.0), Vector3(-43.7, 0.1, -20.7), _mat(Color(0.85, 0.85, 0.88)), false)
	_solid(hut, owner_node, "Fire", Vector3(-44.6, 0, -19.4), Vector3(-44.0, 0.08, -18.8), _mat(Color(0.12, 0.1, 0.09)), false)
	# 뒷산 당집: 공터 한가운데, 새끼줄을 두른 마당
	var shrine := Node3D.new()
	shrine.name = "Shrine"
	_add(forest, shrine, owner_node)
	var old_wood := _tmat("wood", Color(0.35, 0.28, 0.24), 1.0)
	_solid(shrine, owner_node, "Base", Vector3(-33.4, 0, -33.2), Vector3(-28.6, 0.45, -29.8), _tmat("stone_wall", Color(0.6, 0.6, 0.6), 1.0))
	_solid(shrine, owner_node, "Body", Vector3(-33, 0.45, -33), Vector3(-29, 2.6, -30.2), old_wood)
	_solid(shrine, owner_node, "Door", Vector3(-31.6, 0.6, -30.18), Vector3(-30.4, 2.3, -30.12), _tmat("paper_door", Color(0.7, 0.65, 0.6), 0.8), false)
	_roof(shrine, owner_node, "Roof", Vector2(-33.8, -33.8), Vector2(-28.2, -29.4), 2.6, 1.2, _tmat("roof_tile", Color(0.7, 0.7, 0.72), 1.8), true)
	# 새끼줄과 흰 천 (굿 준비)
	var corners := [Vector3(-35.5, 0, -29), Vector3(-26.5, 0, -29), Vector3(-26.5, 0, -24.5), Vector3(-35.5, 0, -24.5)]
	for k in 4:
		_cylinder(shrine, owner_node, "RopePost%d" % k, corners[k], 0.07, 1.3, old_wood)
		var a: Vector3 = corners[k] + Vector3(0, 1.2, 0)
		var b: Vector3 = corners[(k + 1) % 4] + Vector3(0, 1.2, 0)
		_strand(shrine, owner_node, "Saekki%d" % k, a, b, 0.04, rope)
		for j in 5:
			var t := (j + 0.5) / 5.0
			var pp: Vector3 = a.lerp(b, t)
			_solid(shrine, owner_node, "Paper%d_%d" % [k, j], pp + Vector3(-0.04, -0.3, -0.04), pp + Vector3(0.04, 0, 0.04), paper_strip, false)
	var white := _mat(Color(0.92, 0.92, 0.9))
	_solid(shrine, owner_node, "ClothL", Vector3(-34.2, 0.2, -29.9), Vector3(-34.1, 2.4, -29.1), white, false)
	_solid(shrine, owner_node, "ClothR", Vector3(-27.9, 0.2, -29.9), Vector3(-27.8, 2.4, -29.1), white, false)
	_solid(shrine, owner_node, "AltarSpot", Vector3(-32, 0, -28.6), Vector3(-30, 0.05, -27.4), _mat(Color(0.3, 0.12, 0.1)), false)
	# 횃불 (마지막 밤에만 켠다: house.set_torches)
	for k in 6:
		var ang := TAU * k / 6.0
		var tp := Vector3(-31 + cos(ang) * 4.2, 0, -27 + sin(ang) * 3.2)
		var torch := _cylinder(shrine, owner_node, "TorchPost%d" % k, tp, 0.05, 1.8, old_wood)
		torch.add_to_group("torch_posts", true)
		var flame := _cylinder(shrine, owner_node, "TorchFlame%d" % k, tp + Vector3(0, 1.8, 0), 0.1, 0.3, _mat(Color(0.2, 0.1, 0.05)), 0.02)
		flame.add_to_group("torch_flames", true)


func _cull_small(node: Node) -> void:
	for child in node.get_children():
		if child is MeshInstance3D and (child as MeshInstance3D).mesh:
			var mi := child as MeshInstance3D
			var size := mi.mesh.get_aabb().size.length()
			if size < 1.2:
				mi.visibility_range_end = 40.0
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			elif size < 5.0:
				mi.visibility_range_end = 90.0
		_cull_small(child)


func rope_mat_early() -> StandardMaterial3D:
	return _mat(Color(0.7, 0.62, 0.45))


func _build_village_lights(lights: Node3D, owner_node: Node) -> void:
	# 나트륨 보안등 (주황빛). 마을 끝 빈집 쪽 하나는 깜빡인다.
	var sodium := Color(1.0, 0.6, 0.28)
	for p in [Vector3(-20, 5.5, 44.6), Vector3(22, 5.5, 44.6), Vector3(22.8, 5.5, 92)]:
		var l := _omni(lights, owner_node, "StreetLamp%d" % int(p.x * 10 + p.z), p + Vector3(-0.25, 0, 0), sodium, 1.3, 11.0, false)
		l.shadow_enabled = false
	var flicker := _omni(lights, owner_node, "StreetLampFlicker", Vector3(-48.25, 5.5, 44.6), sodium, 1.1, 10.0, false)
	flicker.shadow_enabled = false
	flicker.set_script(load("res://spaces/flicker_light.gd"))
	var hall := _omni(lights, owner_node, "HallLight", Vector3(30, 2.4, 45.6), Color(0.8, 0.9, 1.0), 0.9, 6.0, false)
	hall.shadow_enabled = false
