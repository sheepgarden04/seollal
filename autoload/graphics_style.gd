# 자동 로드 이름: GraphicsStyle
# 화면 스타일(그래픽 버전)을 고르고 모든 장면에 적용한다. 고른 값은 user://settings.cfg 에 저장한다 (진행 저장과 별개).
#   기본   — 지금까지의 회색 상자 화면
#   레트로 — 낮은 해상도, 적은 색, 짙은 안개 (옛 PS1 공포 게임 느낌)
#   캠코더 — 2004년 비디오카메라로 찍은 듯한 번짐·노이즈·주사선
#   영화   — 빛 번짐, 색 보정, 벽·눈에 결, 부드러운 그림자
# 장면 파일은 건드리지 않는다. WorldEnvironment가 트리에 들어올 때마다 그 장면에 다시 적용한다.
extends Node

signal style_changed(style_id: String)

const ORDER := ["basic", "retro", "camcorder", "cinematic", "lofi"]
const QUALITIES := ["high", "low"]
const DEFAULT := "basic"

const STYLES := {
	"basic": {
		"env": {},
		"screen": {},
		"detail": "",
		"soft_shadows": false,
	},
	"retro": {
		"env": {"fog_mult": 1.8, "saturation": 0.85, "contrast": 1.1, "tonemap": Environment.TONE_MAPPER_LINEAR},
		"screen": {"pixel_height": 240.0, "color_levels": 24.0, "vignette": 0.45},
		"detail": "retro",
		"soft_shadows": false,
	},
	"camcorder": {
		"env": {"fog_mult": 1.2, "saturation": 0.75, "contrast": 0.95, "glow": 0.5},
		"screen": {"aberration": 1.6, "smear": 0.35, "grain": 0.09, "scanline": 0.06, "vignette": 0.35,
			"black_lift": 0.04, "tint": Vector3(1.04, 1.0, 0.92)},
		"detail": "fine",
		"soft_shadows": false,
	},
	# 저화질 공포: 레퍼런스(Chilla's Art, 결정 로그 2026-10-16)처럼 낮은 해상도 + 거친 노이즈 + 짙은 가장자리.
	# 레트로보다 색은 많이 남기고, 캠코더보다 어둡다.
	"lofi": {
		"env": {"fog_mult": 1.5, "saturation": 0.7, "contrast": 1.18, "exposure": 0.92},
		"screen": {"pixel_height": 360.0, "grain": 0.07, "vignette": 0.75, "aberration": 0.0, "black_lift": 0.02,
			"tint": Vector3(0.98, 1.0, 1.02)},
		"detail": "fine",
		"soft_shadows": false,
	},
	"cinematic": {
		"env": {"fog_mult": 1.3, "saturation": 0.9, "contrast": 1.12, "glow": 0.8, "exposure": 1.1,
			"tonemap": Environment.TONE_MAPPER_ACES},
		"screen": {"grain": 0.035, "vignette": 0.55, "shadow_tint": Vector3(0.8, 0.95, 1.15), "shadow_tint_amount": 0.6,
			"tint": Vector3(1.03, 1.0, 0.97)},
		"detail": "fine",
		"soft_shadows": true,
	},
}

const SCREEN_DEFAULTS := {
	"pixel_height": 0.0, "color_levels": 0.0, "aberration": 0.0, "smear": 0.0, "grain": 0.0, "scanline": 0.0,
	"vignette": 0.0, "black_lift": 0.0, "tint": Vector3.ONE, "shadow_tint": Vector3.ONE, "shadow_tint_amount": 0.0,
}

var current := DEFAULT
var quality := "high"   # low: 실내등 그림자 끄기 + 3D 해상도 75% (iPad가 느릴 때)
var settings_path := "user://settings.cfg"   # 테스트는 다른 파일을 쓴다

var _layer: CanvasLayer
var _rect: ColorRect
var _material: ShaderMaterial
var _detail_textures := {}   # 결 종류 → [albedo, normal]
var _pending := false


func _ready() -> void:
	_layer = CanvasLayer.new()
	_layer.layer = 5   # 3D 위, HUD(10) 아래
	add_child(_layer)
	_rect = ColorRect.new()
	_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_material = ShaderMaterial.new()
	_material.shader = load("res://shaders/screen_style.gdshader")
	_rect.material = _material
	_rect.visible = false
	_layer.add_child(_rect)
	get_tree().node_added.connect(_on_node_added)
	var cfg := ConfigFile.new()
	if cfg.load(settings_path) == OK:
		var saved := str(cfg.get_value("graphics", "style", DEFAULT))
		if STYLES.has(saved):
			current = saved
		var q := str(cfg.get_value("graphics", "quality", "high"))
		if q in QUALITIES:
			quality = q
	_apply_screen()
	_apply_quality_viewport()


func overlay_active() -> bool:
	return _rect.visible


func screen_param(key: String) -> Variant:
	return _material.get_shader_parameter(key)


func _process(_delta: float) -> void:
	# 3D 장면이 있을 때만 후처리를 깐다 (시작 화면은 그대로)
	var want := current != "basic" and get_viewport().get_camera_3d() != null
	if _rect.visible != want:
		_rect.visible = want


func style_ids() -> Array:
	return ORDER


func display_name(style_id: String) -> String:
	return Lines.ui("style_" + style_id)


func set_style(style_id: String, save := true) -> bool:
	if not STYLES.has(style_id):
		push_warning("GraphicsStyle: 없는 스타일 '%s'" % style_id)
		return false
	current = style_id
	_apply_screen()
	_apply_tree(get_tree().root)
	if save:
		var cfg := ConfigFile.new()
		cfg.load(settings_path)
		cfg.set_value("graphics", "style", style_id)
		cfg.save(settings_path)
	style_changed.emit(style_id)
	return true


func set_quality(q: String, save := true) -> bool:
	if not q in QUALITIES:
		return false
	quality = q
	_apply_quality_viewport()
	_apply_tree(get_tree().root)
	if save:
		var cfg := ConfigFile.new()
		cfg.load(settings_path)
		cfg.set_value("graphics", "quality", q)
		cfg.save(settings_path)
	style_changed.emit(current)
	return true


func _apply_quality_viewport() -> void:
	get_viewport().scaling_3d_scale = 1.0 if quality == "high" else 0.75


func cycle() -> String:
	var i := (ORDER.find(current) + 1) % ORDER.size()
	set_style(ORDER[i])
	return current


# 장면이 조명 프리셋을 바꾼 뒤 부른다 (안개 짙기 등은 기본값 위에 스타일 배율을 곱한다)
func apply_environment(env: Environment) -> void:
	if env == null:
		return
	var base: Dictionary = env.get_meta("gs_base", {})
	if base.is_empty():
		base = {
			"fog_density": env.fog_density, "tonemap": env.tonemap_mode, "exposure": env.tonemap_exposure,
			"glow": env.glow_enabled, "glow_intensity": env.glow_intensity, "adjust": env.adjustment_enabled,
			"saturation": env.adjustment_saturation, "contrast": env.adjustment_contrast,
		}
		env.set_meta("gs_base", base)
	var e: Dictionary = STYLES[current]["env"]
	env.fog_density = base["fog_density"] * float(e.get("fog_mult", 1.0))
	env.tonemap_mode = e.get("tonemap", base["tonemap"])
	env.tonemap_exposure = float(e.get("exposure", base["exposure"]))
	env.glow_enabled = e.has("glow") or base["glow"]
	env.glow_intensity = float(e.get("glow", base["glow_intensity"]))
	env.glow_bloom = 0.08 if e.has("glow") else 0.0
	env.glow_hdr_threshold = 0.85
	env.adjustment_enabled = e.has("saturation") or e.has("contrast") or base["adjust"]
	env.adjustment_saturation = float(e.get("saturation", base["saturation"]))
	env.adjustment_contrast = float(e.get("contrast", base["contrast"]))


# 조명 프리셋이 안개를 새로 정한 뒤 부른다: 그 값을 기본으로 삼고 스타일 배율을 다시 곱한다
func set_base_fog(env: Environment, density: float) -> void:
	apply_environment(env)   # 기본값이 아직 없으면 먼저 기록
	var base: Dictionary = env.get_meta("gs_base")
	base["fog_density"] = density
	apply_environment(env)


func _on_node_added(node: Node) -> void:
	if node is WorldEnvironment and not _pending:
		_pending = true
		_apply_pending.call_deferred()


func _apply_pending() -> void:
	_pending = false
	_apply_tree(get_tree().root)


func _apply_screen() -> void:
	var s: Dictionary = STYLES[current]["screen"]
	for key in SCREEN_DEFAULTS:
		_material.set_shader_parameter(key, s.get(key, SCREEN_DEFAULTS[key]))


func _apply_tree(node: Node) -> void:
	if node == self:
		return
	if node is WorldEnvironment:
		apply_environment((node as WorldEnvironment).environment)
	elif node is Light3D:
		var light := node as Light3D
		if not light.has_meta("gs_blur"):
			light.set_meta("gs_blur", light.shadow_blur)
		light.shadow_blur = 2.5 if STYLES[current]["soft_shadows"] else float(light.get_meta("gs_blur"))
		# 낮은 품질: 점광원 그림자를 끈다 (손전등처럼 벽을 막아야 하는 스포트라이트는 그대로)
		if node is OmniLight3D:
			if not light.has_meta("gs_shadow"):
				light.set_meta("gs_shadow", light.shadow_enabled)
			light.shadow_enabled = bool(light.get_meta("gs_shadow")) and quality == "high"
	if node is GeometryInstance3D:
		for m in _materials_of(node):
			_apply_detail(m)
	for child in node.get_children():
		_apply_tree(child)


func _materials_of(node: Node) -> Array:
	var out: Array = []
	if node is GeometryInstance3D and (node as GeometryInstance3D).material_override:
		out.append((node as GeometryInstance3D).material_override)
	if node is CSGShape3D and node.get("material"):
		out.append(node.get("material"))
	if node is MeshInstance3D and (node as MeshInstance3D).mesh:
		var mesh: Mesh = (node as MeshInstance3D).mesh
		for i in mesh.get_surface_count():
			if mesh.surface_get_material(i):
				out.append(mesh.surface_get_material(i))
	return out


# 단색 재질에 결(노이즈 무늬 + 요철)을 입힌다. 투명·발광·이미 텍스처가 있는 재질은 건드리지 않는다.
func _apply_detail(m: Material) -> void:
	if not (m is StandardMaterial3D):
		return
	var sm := m as StandardMaterial3D
	if sm.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED or sm.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED:
		return
	if sm.backlight_enabled or (sm.albedo_texture and not sm.has_meta("gs_detail")):
		return
	var kind: String = STYLES[current]["detail"]
	if kind == "":
		if sm.has_meta("gs_detail"):
			sm.albedo_texture = null
			sm.normal_enabled = false
			sm.normal_texture = null
			sm.uv1_triplanar = false
			sm.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
			sm.remove_meta("gs_detail")
		return
	var tex: Array = _detail(kind)
	sm.albedo_texture = tex[0]
	sm.normal_enabled = tex[1] != null
	sm.normal_texture = tex[1]
	sm.normal_scale = 0.6
	sm.uv1_triplanar = true
	sm.uv1_world_triplanar = true
	sm.uv1_scale = Vector3.ONE * (0.35 if kind == "retro" else 0.6)
	sm.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST if kind == "retro" else BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	sm.set_meta("gs_detail", kind)


func _detail(kind: String) -> Array:
	if _detail_textures.has(kind):
		return _detail_textures[kind]
	var noise := FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.fractal_octaves = 4
	noise.frequency = 0.045 if kind == "fine" else 0.06
	var ramp := Gradient.new()
	ramp.set_color(0, Color(0.82, 0.82, 0.82) if kind == "fine" else Color(0.6, 0.6, 0.6))
	ramp.set_color(1, Color(1.05, 1.05, 1.05))
	var albedo := NoiseTexture2D.new()
	albedo.noise = noise
	albedo.seamless = true
	albedo.color_ramp = ramp
	var size := 64 if kind == "retro" else 256
	albedo.width = size
	albedo.height = size
	var normal: NoiseTexture2D = null
	if kind == "fine":
		normal = NoiseTexture2D.new()
		normal.noise = noise
		normal.seamless = true
		normal.as_normal_map = true
		normal.bump_strength = 4.0
		normal.width = size
		normal.height = size
	_detail_textures[kind] = [albedo, normal]
	return _detail_textures[kind]
