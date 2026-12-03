class_name BallRotation
extends RefCounted
## ボールの向きの更新(Phase 2 暫定: 滑らず転がる前提)。
## 座標系: X=右, Y=上, Z=手前(見ている側)。画面座標は Y が下向きなので変換して扱う。
## 撞点による回転・滑り摩擦は Phase 3 で、BallState.spin を使う方式に置き換える。


## 画面上で move だけ移動したとき、滑らず転がった分だけ向きを回す。
static func roll(state: BallState, move: Vector2) -> void:
	var dist: float = move.length()
	if dist <= 0.0:
		return
	# 転がりの回転軸(世界座標) = Z軸 × 移動方向 = (画面dy, 画面dx, 0)
	var axis: Vector3 = Vector3(move.y, move.x, 0.0) / dist
	var angle: float = dist / state.radius
	state.orientation = (Basis(axis, angle) * state.orientation).orthonormalized()
