# 3D 리메이크 화면. 게임 규칙은 main.gd가 224x256 좌표로 그대로 돌리고,
# 이 노드는 매 프레임 그 상태를 읽어 3D로 그린다 (실사 비행기·바다·섬·구름·폭발).
# 좌표: 화면 (x, y) → 월드 ((x - 112) * U, 높이, (y - 128) * U). 카메라는 위에서 수직으로 내려다보는 직교 카메라.
extends Node3D

const U := 0.1
const W := 224
const H := 256
const PLANE_Y := 3.0
const CLOUD_Y := 7.5

# 모델 파일과 맞춤값: 날개폭(월드 단위), 기수 방향 보정(라디안). Meshy 모델은 기수가 -X라서 -90도 돌려 -Z(화면 위)로 맞춘다
const MODELS := {
	"p38": {"path": "res://models/p38.glb", "span": 2.9, "yaw": -PI / 2.0},
	"zero": {"path": "res://models/zero.glb", "span": 2.1, "yaw": -PI / 2.0},
	"bomber": {"path": "res://models/bomber.glb", "span": 4.3, "yaw": -PI / 2.0},
	"boss": {"path": "res://models/boss.glb", "span": 9.0, "yaw": -PI / 2.0},
}

const CARRIER := {"path": "res://models/carrier.glb", "length": 17.0, "yaw": PI / 2.0}   # 뱃머리가 +X인 모델

var main: Node
var cam: Camera3D
var ocean_mat: ShaderMaterial
var protos := {}            # 모델 이름 → 맞춘 Node3D 원본
var vis := {}               # 논리 노드 id → 3D 노드
var island_meshes: Array = []
var island_vis := {}        # 섬 id → MeshInstance3D
var cloud_texs: Array = []
var cloud_vis := {}
var carrier: Node3D
var bullet_mesh: Mesh
var ebullet_mesh: Mesh
var bullet_mat: StandardMaterial3D
var ebullet_mat: StandardMaterial3D
var red_tint: StandardMaterial3D
var seen_booms := {}
var last_flash := {}
var bank := {}
var shake := 0.0


func setup(m: Node) -> void:
	main = m
	_env()
	_ocean()
	_load_models()
	_bullets()
	for i in 6:
		island_meshes.append(_island_mesh(100 + i * 17, 56 + i * 14, 48 + i * 11))
	for i in 4:
		cloud_texs.append(_cloud_tex(500 + i * 31, 128 + i * 24, 64 + i * 10))
	carrier = _carrier_model() if ResourceLoader.exists(CARRIER["path"]) else _carrier()
	_add_wake(carrier)
	add_child(carrier)


func to3(p: Vector2, h: float) -> Vector3:
	return Vector3((p.x - W / 2.0) * U, h, (p.y - H / 2.0) * U)


# ---------------- 환경 ----------------

func _env() -> void:
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.03, 0.12, 0.3)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.55, 0.68, 0.9)
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.05
	env.glow_enabled = true
	env.glow_intensity = 1.0
	env.glow_bloom = 0.08
	env.glow_hdr_threshold = 0.9
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.12
	env.adjustment_contrast = 1.06
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-58, -32, 0)
	sun.light_energy = 1.35
	sun.light_color = Color(1.0, 0.96, 0.88)
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 60.0
	sun.shadow_bias = 0.08
	sun.shadow_normal_bias = 1.5
	add_child(sun)
	cam = Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = H * U
	cam.keep_aspect = Camera3D.KEEP_HEIGHT
	cam.position = Vector3(0, 40, 0)
	cam.rotation_degrees = Vector3(-90, 0, 0)
	cam.far = 100.0
	add_child(cam)
	cam.make_current()


func _normal_tex(seed: int, freq: float) -> NoiseTexture2D:
	var n := FastNoiseLite.new()
	n.seed = seed
	n.frequency = freq
	n.fractal_octaves = 4
	var t := NoiseTexture2D.new()
	t.width = 256
	t.height = 256
	t.seamless = true
	t.as_normal_map = true
	t.bump_strength = 6.0
	t.noise = n
	return t


func _ocean() -> void:
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(60, 60)
	pm.subdivide_width = 4
	pm.subdivide_depth = 4
	mi.mesh = pm
	ocean_mat = ShaderMaterial.new()
	ocean_mat.shader = load("res://ocean.gdshader")
	ocean_mat.set_shader_parameter("wave_a", _normal_tex(3, 0.012))
	ocean_mat.set_shader_parameter("wave_b", _normal_tex(9, 0.02))
	var fn := FastNoiseLite.new()
	fn.frequency = 0.03
	var ft := NoiseTexture2D.new()
	ft.seamless = true
	ft.noise = fn
	ocean_mat.set_shader_parameter("foam_noise", ft)
	mi.material_override = ocean_mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


# ---------------- 모델 ----------------

func _load_models() -> void:
	for key in MODELS:
		var spec: Dictionary = MODELS[key]
		var holder := Node3D.new()
		if ResourceLoader.exists(spec["path"]):
			var inst: Node3D = (load(spec["path"]) as PackedScene).instantiate()
			var pivot := Node3D.new()
			pivot.add_child(inst)
			# 모델 크기·중심 맞추기
			var aabb := _aabb(inst, Transform3D.IDENTITY)
			var span := maxf(aabb.size.x, aabb.size.z)
			var s: float = spec["span"] / maxf(span, 0.001)
			inst.position = -aabb.get_center()
			pivot.scale = Vector3.ONE * s
			pivot.rotation.y = spec["yaw"]
			holder.add_child(pivot)
		else:
			var box := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(spec["span"], 0.3, spec["span"] * 0.8)
			box.mesh = bm
			holder.add_child(box)
		protos[key] = holder
	red_tint = StandardMaterial3D.new()
	red_tint.albedo_color = Color(0.85, 0.12, 0.1)
	red_tint.metallic = 0.3
	red_tint.roughness = 0.45


func _aabb(n: Node, xf: Transform3D) -> AABB:
	var out := AABB()
	var first := true
	var t := xf
	if n is Node3D:
		t = xf * (n as Node3D).transform
	if n is MeshInstance3D and (n as MeshInstance3D).mesh:
		var a := t * (n as MeshInstance3D).mesh.get_aabb()
		out = a
		first = false
	for c in n.get_children():
		var ca := _aabb(c, t)
		if ca.size != Vector3.ZERO:
			out = ca if first else out.merge(ca)
			first = false
	return out


func _make_plane(key: String, red := false) -> Node3D:
	var n: Node3D = (protos[key] as Node3D).duplicate()
	if red:
		for mi in n.find_children("*", "MeshInstance3D", true, false):
			(mi as MeshInstance3D).material_overlay = _red_overlay()
	add_child(n)
	return n


var _red_ov: StandardMaterial3D

func _red_overlay() -> StandardMaterial3D:
	if _red_ov == null:
		_red_ov = StandardMaterial3D.new()
		_red_ov.albedo_color = Color(0.9, 0.06, 0.04, 0.6)   # 빨간 편대 (다 잡으면 POW)
		_red_ov.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_red_ov.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return _red_ov


func _bullets() -> void:
	var cm := CapsuleMesh.new()
	cm.radius = 0.05
	cm.height = 0.7
	bullet_mesh = cm
	bullet_mat = StandardMaterial3D.new()
	bullet_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bullet_mat.albedo_color = Color(1.0, 0.95, 0.7)
	bullet_mat.emission_enabled = true
	bullet_mat.emission = Color(1.0, 0.8, 0.3)
	bullet_mat.emission_energy_multiplier = 9.0
	var sm := SphereMesh.new()
	sm.radius = 0.16
	sm.height = 0.32
	sm.radial_segments = 12
	sm.rings = 6
	ebullet_mesh = sm
	ebullet_mat = StandardMaterial3D.new()
	ebullet_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ebullet_mat.albedo_color = Color(1.0, 0.45, 0.3)
	ebullet_mat.emission_enabled = true
	ebullet_mat.emission = Color(1.0, 0.3, 0.1)
	ebullet_mat.emission_energy_multiplier = 9.0
	# 탄 주위에 번지는 빛 (가산 혼합 빌보드)
	halo_mine = _halo_mat(Color(1.0, 0.75, 0.25, 0.85))
	halo_enemy = _halo_mat(Color(1.0, 0.3, 0.12, 0.9))
	halo_mesh = QuadMesh.new()
	halo_mesh.size = Vector2.ONE


var halo_mine: StandardMaterial3D
var halo_enemy: StandardMaterial3D
var halo_mesh: QuadMesh


func _halo_mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.albedo_texture = _soft_dot()
	m.albedo_color = c
	m.no_depth_test = false
	return m


# ---------------- 섬·구름·항모 ----------------

func _island_mesh(seed: int, w: int, h: int) -> ArrayMesh:
	var n := FastNoiseLite.new()
	n.seed = seed
	n.frequency = 0.035
	n.fractal_octaves = 4
	var tn := FastNoiseLite.new()
	tn.seed = seed + 99
	tn.frequency = 0.22
	var val := func(x: float, y: float) -> float:
		var dx := (x - w / 2.0) / (w * 0.5)
		var dy := (y - h / 2.0) / (h * 0.5)
		return (1.0 - sqrt(dx * dx + dy * dy)) + n.get_noise_2d(x, y) * 0.55
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var step := 1.0
	var gw := int(w / step)
	var gh := int(h / step)
	var hgt := PackedFloat32Array()
	var col := PackedColorArray()
	hgt.resize((gw + 1) * (gh + 1))
	col.resize((gw + 1) * (gh + 1))
	for j in gh + 1:
		for i in gw + 1:
			var x := i * step
			var y := j * step
			var v: float = val.call(x, y)
			var c := Color(0.2, 0.55, 0.7)
			var ht := -0.4
			if v > 0.47:
				var t := tn.get_noise_2d(x, y)
				ht = 0.14 + (v - 0.47) * 3.2 + t * 0.32 + n.get_noise_2d(x * 4.0, y * 4.0) * 0.08
				c = Color8(28, 66, 24).lerp(Color8(70, 118, 40), clampf(t * 0.8 + 0.5, 0, 1))
			elif v > 0.40:
				ht = 0.05 + (v - 0.40) * 1.2
				c = Color8(214, 190, 128)
			elif v > 0.33:
				ht = 0.02
				c = Color8(24, 110, 150).lerp(Color8(54, 160, 170), (v - 0.33) / 0.07)
			elif v > 0.30:
				ht = 0.025
				c = Color8(220, 236, 248)
			hgt[j * (gw + 1) + i] = ht
			col[j * (gw + 1) + i] = c
	for j in gh:
		for i in gw:
			var ids := [j * (gw + 1) + i, j * (gw + 1) + i + 1, (j + 1) * (gw + 1) + i, (j + 1) * (gw + 1) + i + 1]
			var any := false
			for k in ids:
				if hgt[k] > -0.1:
					any = true
			if not any:
				continue
			var p := []
			for k in ids:
				var ii: int = k % (gw + 1)
				var jj: int = k / (gw + 1)
				p.append(Vector3((ii * step - w / 2.0) * U, hgt[k], (jj * step - h / 2.0) * U))
			for tri in [[0, 1, 2], [1, 3, 2]]:
				for q in tri:
					st.set_color(col[ids[q]])
					st.add_vertex(p[q])
	st.generate_normals()
	var mesh := st.commit()
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.roughness = 0.95
	mesh.surface_set_material(0, mat)
	return mesh


func _cloud_tex(seed: int, w: int, h: int) -> ImageTexture:
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var n := FastNoiseLite.new()
	n.seed = seed
	n.frequency = 0.035
	n.fractal_octaves = 5
	for y in h:
		for x in w:
			var dx := (x - w / 2.0) / (w * 0.5)
			var dy := (y - h / 2.0) / (h * 0.5)
			var v := (1.0 - sqrt(dx * dx + dy * dy * 1.3)) + n.get_noise_2d(x, y) * 0.55
			var a := smoothstep(0.18, 0.5, v)
			var shade := lerpf(0.78, 1.0, smoothstep(0.2, 0.7, v + n.get_noise_2d(x + 7, y - 9) * 0.3))
			img.set_pixel(x, y, Color(shade, shade, minf(1.0, shade * 1.03), a))
	return ImageTexture.create_from_image(img)


func _cloud_node(tex: Texture2D) -> Node3D:
	var root := Node3D.new()
	var size := Vector2(tex.get_width(), tex.get_height()) * U * 0.5
	var top := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = size
	qm.orientation = PlaneMesh.FACE_Y
	top.mesh = qm
	var m := StandardMaterial3D.new()
	m.albedo_texture = tex
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(1, 1, 1, 0.92)
	top.material_override = m
	top.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	top.position.y = CLOUD_Y
	root.add_child(top)
	# 바다에 드리운 구름 그림자 (해 방향으로 비껴서)
	var sh := MeshInstance3D.new()
	sh.mesh = qm
	var sm := StandardMaterial3D.new()
	sm.albedo_texture = tex
	sm.albedo_color = Color(0, 0.02, 0.06, 0.32)
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sh.material_override = sm
	sh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sh.position = Vector3(2.4, 0.06, 3.0)
	root.add_child(sh)
	return root


func _box(parent: Node3D, size: Vector3, pos: Vector3, c: Color, rough := 0.8, metal := 0.0) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metal
	mi.material_override = m
	mi.position = pos
	parent.add_child(mi)


# Meshy 항공모함 모델: 길이를 맞추고 뱃머리를 화면 위(-Z)로, 갑판 높이를 맞춘다
func _carrier_model() -> Node3D:
	var c := Node3D.new()
	var inst: Node3D = (load(CARRIER["path"]) as PackedScene).instantiate()
	var pivot := Node3D.new()
	pivot.add_child(inst)
	var aabb := _aabb(inst, Transform3D.IDENTITY)
	var length := maxf(aabb.size.x, aabb.size.z)
	var s: float = CARRIER["length"] / maxf(length, 0.001)
	inst.position = -aabb.get_center()
	pivot.scale = Vector3.ONE * s
	pivot.rotation.y = CARRIER["yaw"]
	# 바닥(용골)이 물에 살짝 잠기게
	pivot.position.y = aabb.size.y * s * 0.5 - 0.35
	c.add_child(pivot)
	return c


# 배가 지나간 물결 (뒤쪽 흰 항적, 뱃머리 양옆 물보라)
func _add_wake(c: Node3D) -> void:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_texture = _soft_dot()
	m.albedo_color = Color(0.92, 0.96, 1.0, 0.55)
	for i in 7:
		var q := MeshInstance3D.new()
		var qm := QuadMesh.new()
		qm.orientation = PlaneMesh.FACE_Y
		qm.size = Vector2(2.2 + i * 0.7, 2.6)
		q.mesh = qm
		q.material_override = m
		q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		q.position = Vector3(0, 0.04, 8.6 + i * 1.9)
		q.transparency = i / 8.0
		c.add_child(q)
	for side in [-1.0, 1.0]:
		var q := MeshInstance3D.new()
		var qm := QuadMesh.new()
		qm.orientation = PlaneMesh.FACE_Y
		qm.size = Vector2(0.7, 4.0)
		q.mesh = qm
		q.material_override = m
		q.transparency = 0.35
		q.position = Vector3(side * 1.95, 0.04, -5.6)
		q.rotation.y = side * 0.22
		c.add_child(q)


func _carrier() -> Node3D:
	var c := Node3D.new()
	var hull := Color(0.26, 0.28, 0.31)
	_box(c, Vector3(4.8, 0.9, 15.4), Vector3(0, 0.2, 0.4), hull, 0.6, 0.3)
	var bow := MeshInstance3D.new()
	var pm := PrismMesh.new()
	pm.size = Vector3(4.6, 2.6, 0.9)
	bow.mesh = pm
	var bm := StandardMaterial3D.new()
	bm.albedo_color = hull
	bm.metallic = 0.3
	bm.roughness = 0.6
	bow.material_override = bm
	bow.rotation_degrees = Vector3(-90, 0, 0)
	bow.position = Vector3(0, 0.2, -8.2)
	c.add_child(bow)
	_box(c, Vector3(4.0, 0.12, 15.4), Vector3(0, 0.72, 0.2), Color(0.34, 0.29, 0.23), 0.85)
	for z in range(-6, 8, 2):
		_box(c, Vector3(0.12, 0.13, 1.0), Vector3(0, 0.74, z), Color(0.95, 0.95, 0.9), 0.6)
	_box(c, Vector3(1.4, 0.13, 1.4), Vector3(0, 0.74, -2.2), Color(0.38, 0.36, 0.32), 0.8)
	_box(c, Vector3(0.9, 1.4, 2.8), Vector3(1.75, 1.4, 1.2), Color(0.42, 0.45, 0.5), 0.5, 0.4)
	_box(c, Vector3(0.6, 0.8, 0.7), Vector3(1.75, 2.4, 0.8), Color(0.35, 0.37, 0.42), 0.5, 0.4)
	# 물결 자국
	_box(c, Vector3(3.6, 0.03, 6.0), Vector3(0, 0.03, 11.0), Color(0.85, 0.92, 1.0, 1.0), 0.9)
	return c


# ---------------- 매 프레임 ----------------

func sync(delta: float) -> void:
	ocean_mat.set_shader_parameter("scroll", -main.scroll_y * U)
	_sync_islands()
	_sync_clouds()
	carrier.visible = main.carrier_y > -200 and main.carrier_y < H + 40
	if carrier.visible:
		carrier.position = to3(Vector2(W / 2.0, main.carrier_y + 40), 0.0)
	var alive := {}
	# 플레이어
	if main.player.visible or (main.p_alive and main.state != 5):
		var pv := _vis_for(main.player, "p38")
		alive[main.player.get_instance_id()] = true
		pv.visible = main.player.visible and main.state != 0
		var on_deck: bool = main.state == 1 and main.state_t < 2.0
		pv.position = to3(main.player.position, 1.15 if on_deck else lerpf(1.0, PLANE_Y, clampf((main.state_t - 2.0) / 0.8, 0, 1)) if main.state == 1 else PLANE_Y)
		var k: float = 1.0 - main.roll_t / main.ROLL_TIME if main.roll_t > 0.0 else 0.0
		var vx := _lateral(main.player, pv.position)
		var b := lerpf(bank.get(main.player.get_instance_id(), 0.0), clampf(-vx * 0.25, -0.7, 0.7), minf(1.0, delta * 8.0))
		bank[main.player.get_instance_id()] = b
		pv.rotation = Vector3(-TAU * k, 0, b)
		pv.scale = Vector3.ONE * (1.0 + 0.45 * sin(k * PI))
	for wm in main.wingmen:
		var v := _vis_for(wm, "p38")
		alive[wm.get_instance_id()] = true
		v.position = to3((wm as Node2D).position, PLANE_Y)
		v.scale = Vector3.ONE * 0.6
		var k2: float = 1.0 - main.roll_t / main.ROLL_TIME if main.roll_t > 0.0 else 0.0
		v.rotation = Vector3(-TAU * k2, 0, 0)
	for e in main.enemies:
		var key := "p38"
		match e.kind:
			"zero", "red":
				key = "zero"
			"bomber":
				key = "bomber"
			"boss":
				key = "boss"
		var v := _vis_for(e, key, e.kind == "red")
		alive[e.get_instance_id()] = true
		var h := PLANE_Y + (0.6 if e.kind == "boss" else 0.0)
		v.position = to3(e.position, h)
		var id: int = e.get_instance_id()
		var turn: float = angle_difference(bank.get(-id, e.rotation), e.rotation)
		bank[-id] = e.rotation
		var b2: float = lerpf(bank.get(id, 0.0), clampf(turn * 8.0, -0.9, 0.9), minf(1.0, delta * 6.0))
		bank[id] = b2
		v.rotation = Vector3(0, -e.rotation, -b2)
		if e.flash > 0.0 and last_flash.get(id, 0.0) <= 0.0:
			_sparks(v.position)
		last_flash[id] = e.flash
	for b in main.bullets:
		var s: Sprite2D = b[0]
		var v := _get_bullet(s, true)
		alive[s.get_instance_id()] = true
		v.position = to3(s.position, PLANE_Y)
		var vel: Vector2 = b[1]
		(v.get_child(0) as Node3D).rotation = Vector3(-PI / 2.0, -vel.angle() - PI / 2.0, 0)
	for b in main.ebullets:
		var s: Sprite2D = b[0]
		var v := _get_bullet(s, false)
		alive[s.get_instance_id()] = true
		v.position = to3(s.position, PLANE_Y)
		(v.get_child(1) as Node3D).scale = Vector3.ONE * (0.9 + 0.25 * sin(Time.get_ticks_msec() * 0.02 + s.position.x))
	for it in main.items:
		var v := _get_pow(it)
		alive[it.get_instance_id()] = true
		v.position = to3((it as Node2D).position, PLANE_Y + 0.3)
		v.rotation.y += delta * 3.0
	for c in main.ents.get_children():
		if c.has_method("_process") and "frames" in c and not seen_booms.has(c.get_instance_id()):
			seen_booms[c.get_instance_id()] = true
			_explode(to3((c as Node2D).position, PLANE_Y), (c as Node2D).scale.x)
	for id in vis.keys():
		if not alive.has(id):
			var node: Node3D = vis[id]
			node.queue_free()
			vis.erase(id)
			bank.erase(id)
			last_flash.erase(id)
	# 화면 흔들림
	shake = maxf(0.0, shake - delta * 2.5)
	cam.position = Vector3(randf_range(-1, 1) * shake * 0.25, 40, randf_range(-1, 1) * shake * 0.25)


var _prev_pos := {}

func _lateral(n: Node2D, p3: Vector3) -> float:
	var id := n.get_instance_id()
	var prev: Vector3 = _prev_pos.get(id, p3)
	_prev_pos[id] = p3
	return (p3.x - prev.x) / maxf(get_process_delta_time(), 0.001)


func _vis_for(n: Node, key: String, red := false) -> Node3D:
	var id := n.get_instance_id()
	if not vis.has(id):
		vis[id] = _make_plane(key, red)
	return vis[id]


func _get_bullet(n: Node, mine: bool) -> Node3D:
	var id := n.get_instance_id()
	if not vis.has(id):
		var root := Node3D.new()
		var mi := MeshInstance3D.new()
		mi.mesh = bullet_mesh if mine else ebullet_mesh
		mi.material_override = bullet_mat if mine else ebullet_mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mi)
		var halo := MeshInstance3D.new()
		halo.mesh = halo_mesh
		halo.material_override = halo_mine if mine else halo_enemy
		halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		halo.scale = Vector3.ONE * (0.75 if mine else 1.0)
		halo.name = "Halo"
		root.add_child(halo)
		add_child(root)
		vis[id] = root
		if mine and main.p_alive:
			_muzzle(to3((n as Node2D).position, PLANE_Y))
	return vis[id]


# 총구 불꽃 (아주 짧게)
func _muzzle(at: Vector3) -> void:
	var f := MeshInstance3D.new()
	f.mesh = halo_mesh
	f.material_override = halo_mine
	f.scale = Vector3.ONE * 1.3
	f.position = at
	add_child(f)
	get_tree().create_timer(0.04).timeout.connect(f.queue_free)


func _get_pow(n: Node) -> Node3D:
	var id := n.get_instance_id()
	if not vis.has(id):
		var root := Node3D.new()
		var disc := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.55
		cm.bottom_radius = 0.55
		cm.height = 0.12
		disc.mesh = cm
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.85, 0.08, 0.05)
		m.metallic = 0.6
		m.roughness = 0.25
		m.emission_enabled = true
		m.emission = Color(0.6, 0.05, 0.02)
		disc.material_override = m
		root.add_child(disc)
		var lbl := Label3D.new()
		lbl.text = "POW"
		lbl.pixel_size = 0.012
		lbl.font_size = 40
		lbl.outline_size = 8
		lbl.modulate = Color(1, 0.95, 0.8)
		lbl.rotation_degrees = Vector3(-90, 0, 0)
		lbl.position.y = 0.08
		root.add_child(lbl)
		add_child(root)
		vis[id] = root
	return vis[id]


func _sync_islands() -> void:
	var alive := {}
	for isl in main.islands:
		var id: int = isl["id"]
		alive[id] = true
		if not island_vis.has(id):
			var mi := MeshInstance3D.new()
			mi.mesh = island_meshes[isl["kind"]]
			if isl["flip"]:
				mi.scale.x = -1
			add_child(mi)
			island_vis[id] = mi
		var t: Texture2D = main.island_texs[isl["kind"]]
		var center: Vector2 = isl["pos"] + Vector2(t.get_width(), t.get_height()) / 2.0
		(island_vis[id] as Node3D).position = to3(center, 0.0)
	for id in island_vis.keys():
		if not alive.has(id):
			(island_vis[id] as Node).queue_free()
			island_vis.erase(id)


func _sync_clouds() -> void:
	var alive := {}
	for c in main.cloud_list:
		var id: int = c["id"]
		alive[id] = true
		if not cloud_vis.has(id):
			var node := _cloud_node(cloud_texs[c["kind"]])
			add_child(node)
			cloud_vis[id] = node
		var t: Texture2D = main.cloud_texs[c["kind"]]
		var center: Vector2 = c["pos"] + Vector2(t.get_width(), t.get_height()) / 2.0
		(cloud_vis[id] as Node3D).position = to3(center, 0.0)
	for id in cloud_vis.keys():
		if not alive.has(id):
			(cloud_vis[id] as Node).queue_free()
			cloud_vis.erase(id)


# ---------------- 효과 ----------------

func _particles(at: Vector3, amount: int, life: float, mesh_size: float, colors: Gradient, vel: Vector2, grav: float, emit_energy: float, spread := 180.0, scale_curve: Curve = null) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.explosiveness = 0.92
	p.amount = amount
	p.lifetime = life
	var qm := QuadMesh.new()
	qm.size = Vector2.ONE * mesh_size
	var m := StandardMaterial3D.new()
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.vertex_color_use_as_albedo = true
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_texture = _soft_dot()
	if emit_energy > 0.0:
		m.emission_enabled = true
		m.emission = Color(1, 0.6, 0.2)
		m.emission_energy_multiplier = emit_energy
	qm.material = m
	p.mesh = qm
	p.direction = Vector3(0, 1, 0)
	p.spread = spread
	p.initial_velocity_min = vel.x
	p.initial_velocity_max = vel.y
	p.gravity = Vector3(0, grav, 0)
	p.color_ramp = colors
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.3
	if scale_curve:
		p.scale_amount_curve = scale_curve
	p.position = at
	add_child(p)
	p.emitting = true
	get_tree().create_timer(life + 0.3).timeout.connect(p.queue_free)
	return p


var _dot: ImageTexture

func _soft_dot() -> ImageTexture:
	if _dot == null:
		var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
		for y in 32:
			for x in 32:
				var d := Vector2(x - 15.5, y - 15.5).length() / 16.0
				img.set_pixel(x, y, Color(1, 1, 1, clampf(1.0 - d, 0, 1) ** 1.6))
		_dot = ImageTexture.create_from_image(img)
	return _dot


func _grad(cols: Array) -> Gradient:
	var g := Gradient.new()
	var offs := PackedFloat32Array()
	var cs := PackedColorArray()
	for i in cols.size():
		offs.append(float(i) / (cols.size() - 1))
		cs.append(cols[i])
	g.offsets = offs
	g.colors = cs
	return g


func _explode(at: Vector3, size: float) -> void:
	var s := clampf(size, 0.5, 2.0)
	var grow := Curve.new()
	grow.add_point(Vector2(0, 0.4))
	grow.add_point(Vector2(1, 1.6))
	_particles(at + Vector3(0, 1.0, 0), int(30 * s), 0.6, 1.4 * s, _grad([Color(1, 1, 0.9, 1), Color(1, 0.75, 0.25, 1), Color(0.9, 0.3, 0.08, 0.8), Color(0.3, 0.2, 0.15, 0)]), Vector2(1.5, 4.0) * s, 0.0, 3.0, 180.0, grow)
	_particles(at, int(12 * s), 1.4, 1.4 * s, _grad([Color(0.35, 0.3, 0.28, 0.0), Color(0.42, 0.4, 0.38, 0.45), Color(0.6, 0.6, 0.6, 0.0)]), Vector2(0.6, 1.6) * s, 0.6, 0.0, 180.0, grow)
	var debris := _particles(at, int(10 * s), 0.9, 0.18 * s, _grad([Color(1, 0.7, 0.3, 1), Color(0.15, 0.12, 0.1, 1), Color(0.1, 0.1, 0.1, 0)]), Vector2(3.0, 6.5) * s, -9.0, 1.5)
	debris.explosiveness = 1.0
	var light := OmniLight3D.new()
	light.light_color = Color(1, 0.7, 0.35)
	light.light_energy = 5.0 * s
	light.omni_range = 5.0 * s
	light.position = at + Vector3(0, 0.5, 0)
	add_child(light)
	var tw := light.create_tween()
	tw.tween_property(light, "light_energy", 0.0, 0.35)
	tw.tween_callback(light.queue_free)
	shake = maxf(shake, 0.35 * s)


func _sparks(at: Vector3) -> void:
	_particles(at, 6, 0.22, 0.25, _grad([Color(1, 1, 0.8, 1), Color(1, 0.6, 0.2, 0.8), Color(1, 0.4, 0.1, 0)]), Vector2(2.0, 5.0), 0.0, 4.0)
