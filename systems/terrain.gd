# 울퉁불퉁한 땅 (TerrainHeight). 장면 파일에는 노드와 재질만 두고, 실행할 때 메시와 충돌을 만든다
# (장면 파일이 커지지 않게). 평평한 곳은 그리지 않는다 — 그 아래의 평평한 땅 상자가 보인다.
class_name Terrain
extends Node3D

@export var material: Material
const cell := 1.0   # HeightMapShape3D 칸 크기가 1m라 맞춘다 (충돌 모양은 늘리지 않는 게 안전하다)
const SINK := 0.03   # 평평한 땅 상자 윗면(0)보다 살짝 아래에서 시작한다 (깜빡임 방지)


func _ready() -> void:
	var nx := int(ceil((TerrainHeight.AREA_MAX.x - TerrainHeight.AREA_MIN.x) / cell)) + 1
	var nz := int(ceil((TerrainHeight.AREA_MAX.y - TerrainHeight.AREA_MIN.y) / cell)) + 1
	var heights := PackedFloat32Array()
	heights.resize(nx * nz)
	for j in nz:
		for i in nx:
			var x := TerrainHeight.AREA_MIN.x + i * cell
			var z := TerrainHeight.AREA_MIN.y + j * cell
			heights[j * nx + i] = TerrainHeight.height(x, z) - SINK
	_build_mesh(nx, nz, heights)
	_build_collision(nx, nz, heights)


func _build_mesh(nx: int, nz: int, heights: PackedFloat32Array) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var p := func(i: int, j: int) -> Vector3:
		return Vector3(TerrainHeight.AREA_MIN.x + i * cell, heights[j * nx + i], TerrainHeight.AREA_MIN.y + j * cell)
	for j in nz - 1:
		for i in nx - 1:
			var a: Vector3 = p.call(i, j)
			var b: Vector3 = p.call(i + 1, j)
			var c: Vector3 = p.call(i + 1, j + 1)
			var d: Vector3 = p.call(i, j + 1)
			if maxf(maxf(a.y, b.y), maxf(c.y, d.y)) <= 0.0:
				continue   # 평평한 곳
			for v in [a, b, c, a, c, d]:
				st.set_color(_ground_color(v))
				st.add_vertex(v)
	st.index()
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.name = "TerrainMesh"
	mi.mesh = st.commit()
	var mat := material.duplicate() as StandardMaterial3D if material is StandardMaterial3D else null
	if mat:
		mat.vertex_color_use_as_albedo = true   # 둔덕 위에 눈이 얇아 마른 풀이 비친다
		mi.material_override = mat
	else:
		mi.material_override = material
	add_child(mi)


func _build_collision(nx: int, nz: int, heights: PackedFloat32Array) -> void:
	var body := StaticBody3D.new()
	body.name = "TerrainBody"
	add_child(body)
	var shape := HeightMapShape3D.new()
	shape.map_width = nx
	shape.map_depth = nz
	shape.map_data = heights
	var cs := CollisionShape3D.new()
	cs.shape = shape
	# HeightMapShape3D는 가운데가 원점이다
	cs.position = Vector3(
		TerrainHeight.AREA_MIN.x + (nx - 1) * cell * 0.5, 0.0,
		TerrainHeight.AREA_MIN.y + (nz - 1) * cell * 0.5)
	body.add_child(cs)


# 눈 사이로 마른 풀·흙이 드러난 자리: 둔덕 꼭대기, 얼룩처럼
func _ground_color(v: Vector3) -> Color:
	var patch := 0.5 + 0.5 * sin(v.x * 0.31 + 0.7) * sin(v.z * 0.27 + 1.9) + 0.2 * sin(v.x * 0.9 + v.z * 0.7)
	var w := smoothstep(0.62, 0.95, patch) * smoothstep(0.15, 0.7, v.y) * 0.75
	return Color(1, 1, 1).lerp(Color(0.62, 0.55, 0.46), w)
