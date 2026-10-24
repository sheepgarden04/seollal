# 굴뚝 연기·솥 김: 가늘게 올라가다 바람에 밀려 흩어진다. 장면 파일에는 노드만 두고 설정은 여기서 한다.
class_name SmokePlume
extends CPUParticles3D

@export var thickness := 1.0     # 1 = 굴뚝, 크면 솥 김처럼 넓고 진하다
@export var tint := Color(0.78, 0.78, 0.8, 0.55)


func _ready() -> void:
	amount = 10 if thickness <= 1.0 else 14
	lifetime = 6.0
	preprocess = 6.0
	local_coords = false
	emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	emission_sphere_radius = 0.06 * thickness
	direction = Vector3(0, 1, 0)
	spread = 8.0
	initial_velocity_min = 0.35
	initial_velocity_max = 0.6
	gravity = Vector3(0.18, 0.05, 0.06)   # 산바람 (동쪽으로 살짝)
	damping_min = 0.05
	damping_max = 0.1
	var grow := Curve.new()
	grow.add_point(Vector2(0, 0.4))
	grow.add_point(Vector2(1, 2.2))
	scale_amount_curve = grow
	var fade := Gradient.new()
	fade.set_color(0, Color(1, 1, 1, 0.0))
	fade.add_point(0.15, Color(1, 1, 1, 1))
	fade.set_color(fade.get_point_count() - 1, Color(1, 1, 1, 0.0))
	color_ramp = fade
	var quad := QuadMesh.new()
	quad.size = Vector2(0.45, 0.45) * thickness
	var puff := GradientTexture2D.new()   # 가장자리가 흐린 둥근 연기 한 덩이
	puff.fill = GradientTexture2D.FILL_RADIAL
	puff.fill_from = Vector2(0.5, 0.5)
	puff.fill_to = Vector2(0.5, 0.0)
	puff.width = 64
	puff.height = 64
	var soft := Gradient.new()
	soft.set_color(0, Color(1, 1, 1, 1))
	soft.set_color(1, Color(1, 1, 1, 0))
	puff.gradient = soft
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = puff
	mat.albedo_color = tint
	mat.vertex_color_use_as_albedo = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	quad.material = mat
	mesh = quad
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visibility_range_end = 90.0   # iPad: 멀리서는 그리지 않는다
	emitting = true
