class_name FrictionModel
extends RefCounted
## 摩擦による減速モデル(Phase 1: 一定減速)。時間ベースでフレームレートに依存しない。
## 回転・滑り摩擦から転がり摩擦への遷移は Phase 3 で追加する。

## 減速度(px/s^2)。暫定値。
const DECELERATION: float = 90.0
## この速さ(px/s)以下になったら停止させる。
const STOP_SPEED: float = 5.0


static func apply(state: BallState, dt: float) -> void:
	var speed: float = state.velocity.length()
	if speed <= 0.0:
		return
	var new_speed: float = speed - DECELERATION * dt
	if new_speed <= STOP_SPEED:
		state.velocity = Vector2.ZERO
		return
	state.velocity *= new_speed / speed
