class_name BallState
extends RefCounted
## ボール1個の物理状態(データのみ)。設計書 5-2 に対応。
## spin は縦回転を「回転による接点の速さ」(px/s)で表す。velocity と同じなら自然な転がり(FrictionModel 参照)。
## side_spin は横回転(ひねり、鉛直軸まわりの回転)を「赤道の表面の速さ」(px/s、角速度 × 半径)で表す。
## + は上から見て反時計回り = 進む向きに対して右を撞いた回転(右ひねり)。

var ball_id: int
var position: Vector2
var velocity: Vector2 = Vector2.ZERO
var radius: float
var mass: float
var spin: Vector2 = Vector2.ZERO
var side_spin: float = 0.0
## 台(クロス)からの高さ(px。0 = 台の上、球の中心が静止しているときの高さからの差)と、上向きの速さ(px/s)。
## ジャンプショットで浮いている間だけ 0 でない(BilliardPhysicsWorld)。
var height: float = 0.0
var vertical_velocity: float = 0.0
## ボールの向き(ボール座標系→世界座標系の回転)。転がり回転の描画に使う。
var orientation: Basis = Basis.IDENTITY
var is_pocketed: bool = false


func _init(
		p_ball_id: int = 0,
		p_position: Vector2 = Vector2.ZERO,
		p_radius: float = TableGeometry.BALL_RADIUS,
		p_mass: float = 1.0) -> void:
	ball_id = p_ball_id
	position = p_position
	radius = p_radius
	mass = p_mass


## 浮いているか(高さか上下の速さが 0 でない)。
func is_airborne() -> bool:
	return height > 0.0 or vertical_velocity != 0.0
