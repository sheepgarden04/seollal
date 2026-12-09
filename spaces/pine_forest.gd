# 소나무 숲. 위치·높이만 저장해 두고, 장면이 열릴 때 MultiMesh 네 개(줄기와 잎 세 층)로 그린다.
# (헤드리스로 씬을 만들 때는 MultiMesh 내용이 저장되지 않아서 실행할 때 만든다. iPad: 그리기 호출 수백 개 → 4개)
extends Node3D

@export var positions := PackedVector3Array()
@export var heights := PackedFloat32Array()
@export var bark: Material
@export var needles: Material
@export var snowy: Material


func _ready() -> void:
	# [재질, 위 반지름, 높이 비율, 놓이는 높이 비율, 반지름 비율 (-1이면 줄기)]
	var parts := [
		[bark, 1.0, 0.45, 0.0, -1.0],
		[needles, 0.0, 0.32, 0.3, 0.28],
		[snowy, 0.0, 0.32, 0.5, 0.21],
		[needles, 0.0, 0.32, 0.7, 0.14],
	]
	for part in parts:
		var cm := CylinderMesh.new()
		cm.bottom_radius = 1.0
		cm.top_radius = part[1]
		cm.height = 1.0
		cm.radial_segments = 10
		cm.material = part[0]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = cm
		mm.instance_count = positions.size()
		for i in positions.size():
			var h := heights[i]
			var height: float = h * float(part[2])
			var radius: float = (0.14 * h / 6.0 + 0.06) if float(part[4]) < 0.0 else h * float(part[4])
			var y: float = h * float(part[3]) + height * 0.5
			mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(radius, height, radius)), positions[i] + Vector3(0, y, 0)))
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		add_child(mmi)
