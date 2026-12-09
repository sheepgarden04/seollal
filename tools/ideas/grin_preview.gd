# 🟡 아이디어 미리보기: 할아버지가 씨익 웃는다 (docs/ideas/grandpa_grin/README.md). 게임에는 아직 안 쓴다.
# 실행: godot --rendering-method mobile -s tools/ideas/grin_preview.gd  → docs/ideas/grandpa_grin/*.png
extends SceneTree
const OUT := "res://docs/ideas/grandpa_grin/"
var cam: Camera3D
func _snap(name: String) -> void:
	for i in 8: await process_frame
	root.get_viewport().get_texture().get_image().save_png(OUT + name + ".png")
	print("shot ", name)
func _view(pos: Vector3, target: Vector3) -> void:
	cam.global_position = pos
	cam.look_at(target, Vector3.UP)
func _cam(s: Node) -> void:
	cam = Camera3D.new(); cam.far = 400; cam.fov = 62; s.add_child(cam)
	await process_frame
	cam.make_current()
func _until(f: Callable, t: float) -> void:
	var e := 0.0
	while not f.call() and e < t:
		await process_frame
		e += 1.0 / 60.0
func _load(path: String) -> Node:
	var s: Node = load(path).instantiate()
	s.get_node("Director").next_scene = ""
	s.get_node("Director").debug_enabled = true
	root.add_child(s)
	await process_frame
	return s
func _eyes(gg: Node) -> void:
	var sk: Skeleton3D = gg._skeleton
	var head_rest := sk.global_transform * sk.get_bone_global_rest(sk.find_bone("Head"))
	var rig: Node3D = gg.get_node("Rig")
	var spec := [[Vector3(-0.0375, 1.4485, 0.0985), -6.5], [Vector3(0.0235, 1.4485, 0.0952), 10.7]]
	for k in gg._eye_nodes.size():
		var e: Node3D = gg._eye_nodes[k]
		var b := Basis(Vector3.UP, deg_to_rad(spec[k][1])) * Basis.from_scale(Vector3(0.048, 0.026, 0.008))
		e.transform = head_rest.affine_inverse() * rig.global_transform * Transform3D(b, spec[k][0])
		var m: ShaderMaterial = gg._eye_mats[k]
		m.shader = load("res://shaders/ideas/grin_eye.gdshader")
		m.set_shader_parameter("size_cm", Vector2(4.8, 2.6))
		m.set_shader_parameter("local_side", -1.0 if k == 0 else 1.0)
		m.set_shader_parameter("iris_cm", 0.6)
		m.set_shader_parameter("pupil_cm", 0.2)



const MC := Vector3(-0.0075, 1.37, 0.116)
var mouth_mat: ShaderMaterial
var mouth_node: MeshInstance3D
var skin_mats: Array = []

func _mouth(gg: Node) -> void:
	var sk: Skeleton3D = gg._skeleton
	var head_rest := sk.global_transform * sk.get_bone_global_rest(sk.find_bone("Head"))
	var rig: Node3D = gg.get_node("Rig")
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cols := 40
	var rows := 16
	for r in rows:
		for c in cols:
			for q in [[0,0],[1,0],[1,1],[0,0],[1,1],[0,1]]:
				var u := lerpf(-0.066, 0.066, float(c + q[0]) / cols)
				var v := lerpf(-0.022, 0.065, float(r + q[1]) / rows)
				var z := MC.z - u * u / 0.15 - v * v * 0.8 + 0.0012
				st.set_uv(Vector2(u, v))
				st.set_normal(Vector3(0, 0, 1))
				st.add_vertex(Vector3(MC.x + u, MC.y + v, z))
	mouth_node = MeshInstance3D.new()
	mouth_node.mesh = st.commit()
	mouth_mat = ShaderMaterial.new()
	mouth_mat.shader = load("res://shaders/ideas/grin_mouth.gdshader")
	mouth_node.material_override = mouth_mat
	mouth_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var attach: Node3D = sk.get_node("Eyes")
	attach.add_child(mouth_node)
	mouth_node.transform = head_rest.affine_inverse() * rig.global_transform
	var sh := load("res://shaders/ideas/grin_skin.gdshader")
	skin_mats.clear()
	for mi in gg._doll_meshes:
		for i in mi.mesh.get_surface_count():
			var m: ShaderMaterial = mi.get_surface_override_material(i)
			m.shader = sh
			skin_mats.append(m)

var eye_mats: Array = []
var gg_ref: Node
func _set_grin(g: float) -> void:
	mouth_mat.set_shader_parameter("grin", g)
	for em in eye_mats:
		em.set_shader_parameter("smile", g)
	if gg_ref: gg_ref._look.head_tilt_degrees = 6.0 + 12.0 * g
	var t := mouth_node.global_transform
	for m in skin_mats:
		m.set_shader_parameter("grin", g)
		m.set_shader_parameter("mouth_c", t * MC)
		m.set_shader_parameter("mouth_r", t.basis.x.normalized())
		m.set_shader_parameter("mouth_u", t.basis.y.normalized())
		m.set_shader_parameter("mouth_f", t.basis.z.normalized())
		if gg_ref:
			m.set_shader_parameter("eye_l", gg_ref._eye_nodes[0].global_position)
			m.set_shader_parameter("eye_r", gg_ref._eye_nodes[1].global_position)

func _initialize() -> void:
	await process_frame
	var w := Node3D.new(); root.add_child(w)
	var env := WorldEnvironment.new(); env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR; env.environment.background_color = Color(0.04, 0.04, 0.05)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.environment.ambient_light_color = Color(0.5, 0.5, 0.6); env.environment.ambient_light_energy = 0.35
	env.environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	w.add_child(env)
	var key := OmniLight3D.new(); key.position = Vector3(0.4, 1.9, -1.0); key.light_color = Color(1.0, 0.8, 0.55); key.light_energy = 2.0; key.omni_range = 4.0; w.add_child(key)
	var gg: Node3D = load("res://characters/grandpa.tscn").instantiate()
	w.add_child(gg)
	await process_frame
	gg.place(Vector3.ZERO, 0.0)
	gg.uncanny = true
	cam = Camera3D.new(); w.add_child(cam); cam.fov = 35; cam.make_current()
	for i in 5: await process_frame
	gg._manual_until = 1e9
	_eyes(gg)
	_mouth(gg)
	eye_mats = gg._eye_mats
	gg_ref = gg
	_view(Vector3(0.0, 1.45, -0.75), Vector3(-0.007, 1.42, 0))
	for g in [0.0, 0.5, 1.0]:
		_set_grin(g)
		await _snap("front_%d" % int(g * 10))
	_view(Vector3(-0.45, 1.42, -0.6), Vector3(-0.007, 1.41, 0))
	await _snap("side_10")
	_view(Vector3(0.0, 1.25, -1.6), Vector3(0, 1.2, 0))
	await _snap("bust_10")
	quit()
