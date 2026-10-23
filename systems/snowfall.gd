# 플레이어 머리 위에서 눈이 내린다. 장면이 켜고 끈다 (지붕 아래는 고려하지 않으니 바깥 장면에서만 쓴다).
class_name Snowfall
extends CPUParticles3D

@export var follow_height := 7.0

var _mat: StandardMaterial3D


func _ready() -> void:
	emitting = false
	amount = 700
	lifetime = 7.0
	preprocess = 7.0
	local_coords = false
	emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	emission_box_extents = Vector3(14, 0.5, 14)
	direction = Vector3(0.15, -1, 0.05)
	spread = 12.0
	initial_velocity_min = 0.6
	initial_velocity_max = 1.1
	gravity = Vector3(0.1, -0.35, 0.0)
	scale_amount_min = 0.6
	scale_amount_max = 1.3
	var quad := QuadMesh.new()
	quad.size = Vector2(0.035, 0.035)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.95, 0.96, 1.0, 0.85)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	quad.material = mat
	mesh = quad
	_mat = mat
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _process(_delta: float) -> void:
	var player := get_tree().get_first_node_in_group("player") as Node3D
	if player:
		global_position = player.global_position + Vector3(0, follow_height, 0)


# 0이면 그친다. 1이면 함박눈.
func set_intensity(amount_ratio: float) -> void:
	var t := clampf(amount_ratio, 0.0, 1.0)
	emitting = t > 0.01
	speed_scale = lerpf(0.7, 1.2, t)
	if _mat:
		_mat.albedo_color.a = lerpf(0.35, 0.95, t)   # 개수는 그대로 두고 진하기로 세기를 낸다
