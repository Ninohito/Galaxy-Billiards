class_name BallRotation
extends RefCounted
## ボールの向きの更新。回転(BallState.spin)の分だけ向きを回す。
## 座標系: X=右, Y=上, Z=手前(見ている側)。画面座標は Y が下向きなので変換して扱う。
## 縦回転(spin)の回転軸は水平、横回転(side_spin)の回転軸は鉛直(Z)。


## move: 回転による接点の移動量(spin × 時間)。滑らずに転がっていれば移動量と同じ。
static func roll(state: BallState, move: Vector2) -> void:
	var dist: float = move.length()
	if dist <= 0.0:
		return
	# 転がりの回転軸(世界座標) = Z軸 × 移動方向 = (画面dy, 画面dx, 0)
	var axis: Vector3 = Vector3(move.y, move.x, 0.0) / dist
	var angle: float = dist / state.radius
	state.orientation = (Basis(axis, angle) * state.orientation).orthonormalized()


## 横回転の分だけ向きを回す。move: 赤道の表面の移動量(side_spin × 時間、+ は上から見て反時計回り)。
static func twist(state: BallState, move: float) -> void:
	if move == 0.0:
		return
	# 上から見て反時計回り = 見ている側を向く Z 軸まわりの + の回転
	state.orientation = (Basis(Vector3.BACK, move / state.radius) * state.orientation).orthonormalized()
