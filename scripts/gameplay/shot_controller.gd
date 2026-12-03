class_name ShotController
extends Node
## Shot Controller: UIから受け取った ShotData を、手球の初速へ変換して物理世界に渡す。
## UIは物理を直接操作せず、必ずここを経由する。
## Milestone 3a では方向と強さのみ反映する。撞点(spin_x / spin_y)は受け取るだけで、物理には未反映。

## 打ったときに発行する(GameManagerが「ボール移動中」へ遷移するのに使う)。
signal shot_fired(data: ShotData)

## 強さ 0% / 100% / 200% に対応する手球の初速(px/s)。暫定値。
const MIN_SPEED: float = 80.0
const SPEED_AT_100: float = 400.0
const SPEED_AT_MAX: float = 800.0

@onready var _physics: BilliardPhysicsWorld = $"../PhysicsWorld"


## 強さ(0.0〜ShotData.MAX_POWER)を初速(px/s)に変換する。100%までは線形、それ以上は別の傾き。
static func power_to_speed(power: float) -> float:
	var p: float = clampf(power, 0.0, ShotData.MAX_POWER)
	if p <= 1.0:
		return lerpf(MIN_SPEED, SPEED_AT_100, p)
	return lerpf(SPEED_AT_100, SPEED_AT_MAX, (p - 1.0) / (ShotData.MAX_POWER - 1.0))


## ショットを実行する。実行できたら true。
func fire(data: ShotData) -> bool:
	var cue: BallState = _physics.get_ball(0)
	if cue == null or cue.is_pocketed or _physics.is_any_moving():
		return false
	if data.aim_direction.length() < 0.001:
		return false
	var speed: float = power_to_speed(data.power)
	_physics.set_ball_velocity(0, data.aim_direction.normalized() * speed)
	shot_fired.emit(data)
	return true
