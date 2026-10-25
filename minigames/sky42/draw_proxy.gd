# 레이어 노드: 그릴 때 main의 함수(meta "method")를 자기 자신을 캔버스로 넘겨 부른다.
extends Node2D


func _draw() -> void:
	var target: Object = get_meta("target")
	target.call(get_meta("method"), self)
