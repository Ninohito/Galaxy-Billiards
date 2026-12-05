class_name ShotController
extends Node
## Shot Controller: UIから受け取った ShotData を、手球の初速へ変換して物理世界に渡す。
## UIは物理を直接操作せず、必ずここを経由する。
## 撞点は縦(spin_y)だけを反映する。中心から高さ b を撞くと、回転(BallState.spin)= 初速 × 5/2 × b/半径。
##   b = 半径 × 2/5 で自然な転がり、0 で無回転、マイナスで引き。中央付近は効きにくくする(SPIN_CURVE_EXPONENT)。横(spin_x)は物理に未反映(横回転は入れない)。

## 打ったときに発行する(GameManagerが「ボール移動中」へ遷移するのに使う)。
signal shot_fired(data: ShotData)

## 強さ 0% / 100% / 200% に対応する手球の初速(px/s。PLAYキュー)。暫定値。キューの種類による倍率は CueType。
const MIN_SPEED: float = 80.0 * TableGeometry.WORLD_SCALE
const SPEED_AT_100: float = 400.0 * TableGeometry.WORLD_SCALE
const SPEED_AT_MAX: float = 800.0 * TableGeometry.WORLD_SCALE
## 撞点の高さ b/半径 から回転への倍率(中身の詰まった球を水平に撞いたとき: 5/2)。
const SPIN_FROM_TIP_HEIGHT: float = 2.5
## 撞点の縦の効き方の曲線: 効く量 = |spin_y| のこの乗(符号は保つ)。1 なら比例、大きいほど中央付近が効きにくい。
## 2.0 で、撞点 ±0.1 → 0.01、±0.5 → 0.25、±1.0 → 1.0 の効き。自然な転がりは撞点Y ≒ +0.82。暫定値。
const SPIN_CURVE_EXPONENT: float = 2.0

@onready var _physics: BilliardPhysicsWorld = $"../PhysicsWorld"


## 強さ(0.0〜ShotData.MAX_POWER)を初速(px/s)に変換する。100%までは線形、それ以上は別の傾き。
static func power_to_speed(power: float) -> float:
	var p: float = clampf(power, 0.0, ShotData.MAX_POWER)
	if p <= 1.0:
		return lerpf(MIN_SPEED, SPEED_AT_100, p)
	return lerpf(SPEED_AT_100, SPEED_AT_MAX, (p - 1.0) / (ShotData.MAX_POWER - 1.0))


## キューの種類 kind で、強さ power のときの初速(px/s)。
## キューごとの上限での頭打ちは UI(ゲージを止めたとき)で済ませてから渡す。
static func shot_speed(power: float, kind: CueType.Kind) -> float:
	var p: float = clampf(power, 0.0, ShotData.MAX_POWER)
	return power_to_speed(p) * CueType.speed_scale(kind, p)


## 初速 velocity・撞点の縦 spin_y(-1〜1)で撞いたときの回転(BallState.spin)。キューの種類で倍率が変わる。
static func spin_for(velocity: Vector2, spin_y: float, kind: CueType.Kind = CueType.Kind.PLAY) -> Vector2:
	var y: float = clampf(spin_y, -1.0, 1.0)
	var height_ratio: float = signf(y) * pow(absf(y), SPIN_CURVE_EXPONENT) * ShotData.MAX_TIP_OFFSET_RATIO
	return velocity * (SPIN_FROM_TIP_HEIGHT * height_ratio * CueType.spin_scale(kind))


## ショットを実行する。実行できたら true。
func fire(data: ShotData) -> bool:
	var cue: BallState = _physics.get_ball(0)
	if cue == null or cue.is_pocketed or _physics.is_any_moving():
		return false
	if data.aim_direction.length() < 0.001:
		return false
	var velocity: Vector2 = data.aim_direction.normalized() * shot_speed(data.power, data.cue_kind)
	_physics.set_ball_velocity(0, velocity, spin_for(velocity, data.spin_y, data.cue_kind))
	shot_fired.emit(data)
	return true
