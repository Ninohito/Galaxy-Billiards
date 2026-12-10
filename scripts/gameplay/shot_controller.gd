class_name ShotController
extends Node
## Shot Controller: UIから受け取った ShotData を、手球の初速へ変換して物理世界に渡す。
## UIは物理を直接操作せず、必ずここを経由する。
## 撞点の縦(spin_y): 中心から高さ b を撞くと、回転(BallState.spin)= 初速 × 5/2 × b/半径。
##   b = 半径 × 2/5 で自然な転がり、0 で無回転、マイナスで引き。中央付近は効きにくくする(SPIN_CURVE_EXPONENT)。
## 撞点の横(spin_x、+ が右): 横回転(BallState.side_spin)= 初速 × 5/2 × b/半径(縦と同じ曲線)。
##   スクワート: 横を撞くと、手球は狙った向きから撞いた側と反対へ少しずれて走る(右を撞くと左へ)。
##   ずれの角度 = キューごとの CueType.squirt_deg(撞点の限界での角度)× 効き(縦と同じ曲線)。照準線には出さない(ユーザー指示)。
## キューの角度(ShotData.cue_elevation、θ): キューを立てて撞く(マッセ)。shot_state を参照。
##   キューの力積を3次元で考え、球が受ける速度と回転(ω = 5/2 × 撞点のずれ × 力積の向き / 半径)を求める。
##   台に沿う速度は cosθ 倍に減る。下向きの分(初速 × sinθ)は手球を台へ押し付け、そのうち CueType.jump_lift の
##   割合が台で跳ね返って上向きの速さになる(ジャンプ。BilliardPhysicsWorld が重力で落とす)。
##   横を撞くと、θ に応じて「進む向きの軸まわりの回転」が生まれ、接点が横へこすれる。その滑り摩擦(FrictionModel)で
##   手球は撞いた側へ曲がる(右を撞けば右へ)。曲がるのは滑っている間だけで、転がりになると真っすぐ進む。

## 打ったときに発行する(GameManagerが「ボール移動中」へ遷移するのに使う)。
signal shot_fired(data: ShotData)

## 強さ 0% / 100% / 200% に対応する手球の初速(px/s。PLAYキュー)。暫定値。キューの種類による倍率は CueType。
const MIN_SPEED: float = 80.0 * TableGeometry.WORLD_SCALE
const SPEED_AT_100: float = 400.0 * TableGeometry.WORLD_SCALE
const SPEED_AT_MAX: float = 800.0 * TableGeometry.WORLD_SCALE
## 撞点の高さ b/半径 から回転への倍率(中身の詰まった球を水平に撞いたとき: 5/2)。
const SPIN_FROM_TIP_HEIGHT: float = 2.5
## 撞点の縦の効き方の曲線: 効く量 = |spin_y| のこの乗(符号は保つ)。1 なら比例、大きいほど中央付近が効きにくい。
## 2.0 で、撞点 ±0.1 → 0.01、±0.5 → 0.25、±1.0 → 1.0 の効き。自然な転がり(ずれ 0.4R)は撞点Y ≒ +0.89。暫定値。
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


## 撞点(-1〜1)の効き(-1〜1)。中央付近は効きにくい(SPIN_CURVE_EXPONENT)。縦・横とも同じ。
static func tip_effect(value: float) -> float:
	var v: float = clampf(value, -1.0, 1.0)
	return signf(v) * pow(absf(v), SPIN_CURVE_EXPONENT)


## 初速 velocity・撞点の縦 spin_y(-1〜1)で撞いたときの回転(BallState.spin)。キューの種類で倍率が変わる。
static func spin_for(velocity: Vector2, spin_y: float, kind: CueType.Kind = CueType.Kind.PLAY) -> Vector2:
	var height_ratio: float = tip_effect(spin_y) * ShotData.MAX_TIP_OFFSET_RATIO
	return velocity * (SPIN_FROM_TIP_HEIGHT * height_ratio * CueType.spin_scale(kind))


## 初速の速さ speed・撞点の横 spin_x(-1〜1、+ が右)で撞いたときの横回転(BallState.side_spin、+ が右ひねり)。
static func side_spin_for(speed: float, spin_x: float, kind: CueType.Kind = CueType.Kind.PLAY) -> float:
	return speed * SPIN_FROM_TIP_HEIGHT * tip_effect(spin_x) * ShotData.MAX_TIP_OFFSET_RATIO * CueType.side_spin_scale(kind)


## ショットで手球が受ける速度・縦回転・横回転。aim: 狙った向き、power: 強さ、spin_x / spin_y: 撞点(-1〜1)、
## elevation_deg: キューの角度(度)。返り値 {"velocity": Vector2, "spin": Vector2, "side_spin": float,
## "vertical_velocity": float(上向き)}。
## elevation_deg = 0 なら spin_for / side_spin_for と同じ。
static func shot_state(aim: Vector2, power: float, spin_x: float, spin_y: float, elevation_deg: float,
		kind: CueType.Kind = CueType.Kind.PLAY) -> Dictionary:
	var speed: float = shot_speed(power, kind)
	var dir: Vector2 = squirt_direction(aim, spin_x, kind)
	# 進む向きの右(画面は y が下向きなので + の回転)
	var right: Vector2 = dir.rotated(PI * 0.5)
	var theta: float = deg_to_rad(clampf(elevation_deg, 0.0, CueType.max_elevation(kind)))
	var scale: float = SPIN_FROM_TIP_HEIGHT * ShotData.MAX_TIP_OFFSET_RATIO * speed
	var side: float = tip_effect(spin_x) * scale * CueType.side_spin_scale(kind)
	var height: float = tip_effect(spin_y) * scale * CueType.spin_scale(kind)
	# 撞点のずれ(キューに垂直な面の中: 右 = 横、キューに沿って上 = 縦)と、キューの向き(前へ cosθ、下へ sinθ)の外積から:
	#   縦のずれ → 横向きの軸まわりの回転(押し・引き。θ によらない)
	#   横のずれ → 鉛直軸まわり(cosθ)と、進む向きの軸まわり(sinθ。接点が横へこすれる = マッセ)
	return {
		"velocity": dir * speed * cos(theta),
		"spin": dir * height + right * (side * sin(theta)),
		"side_spin": side * cos(theta),
		"vertical_velocity": speed * sin(theta) * CueType.jump_lift(kind),
	}


## 狙った向き aim から、撞点の横 spin_x でずれた手球の走る向き(スクワート。右を撞くと左へ)。
static func squirt_direction(aim: Vector2, spin_x: float, kind: CueType.Kind = CueType.Kind.PLAY) -> Vector2:
	# 画面は y が下向きなので、進む向きの左 = 負の回転
	return aim.normalized().rotated(-deg_to_rad(CueType.squirt_deg(kind)) * tip_effect(spin_x))


## ショットを実行する。実行できたら true。
func fire(data: ShotData) -> bool:
	var cue: BallState = _physics.get_ball(0)
	if cue == null or cue.is_pocketed or _physics.is_any_moving():
		return false
	if data.aim_direction.length() < 0.001:
		return false
	var state: Dictionary = shot_state(data.aim_direction, data.power, data.spin_x, data.spin_y,
			data.cue_elevation, data.cue_kind)
	_physics.set_ball_velocity(0, state["velocity"], state["spin"], state["side_spin"], state["vertical_velocity"])
	shot_fired.emit(data)
	return true
