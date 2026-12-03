class_name RailCapsule
extends RefCounted
## クッション面やツノの面を表す当たり判定の形。線分 a-b を半径 radius だけ太らせたカプセル。
## 端の丸みがそのままナックル(クッション先端)の丸みになる。座標はプレイフィールドのローカル座標。

var a: Vector2
var b: Vector2
var radius: float


func _init(p_a: Vector2 = Vector2.ZERO, p_b: Vector2 = Vector2.ZERO, p_radius: float = 0.0) -> void:
	a = p_a
	b = p_b
	radius = p_radius
