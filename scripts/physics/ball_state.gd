class_name BallState
extends RefCounted
## ボール1個の物理状態(データのみ)。設計書 5-2 に対応。
## spin は縦回転を「回転による接点の速さ」(px/s)で表す。velocity と同じなら自然な転がり(FrictionModel 参照)。

var ball_id: int
var position: Vector2
var velocity: Vector2 = Vector2.ZERO
var radius: float
var mass: float
var spin: Vector2 = Vector2.ZERO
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
