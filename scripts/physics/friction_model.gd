class_name FrictionModel
extends RefCounted
## 摩擦モデル。時間ベースでフレームレートに依存しない。
##
## 回転は BallState.spin(「回転による接点の速さ」、px/s)で表す。spin = 角速度 × 半径 を台の面に写したもので、
##   spin == velocity なら滑らず転がっている(自然な転がり)、spin == 0 なら無回転(滑っている)、
##   spin が velocity と逆向きなら引き球の回転。
## 滑っている間(velocity != spin): 接点の滑り(velocity - spin)と逆向きに滑り摩擦が働く。
##   速度は SLIDING_DECELERATION で、回転はその 5/2 倍で(中身の詰まった球: 慣性モーメント 2/5 m r²)変わり、
##   滑りは 7/2 倍の速さで縮む。滑りが無くなったら転がりに移る(このとき velocity + 2/5 spin は保存される)。
## 転がっている間: ROLLING_DECELERATION で一定に減速し、spin は velocity と同じに保つ。
## 横回転(BallState.side_spin)は、台との接点のこすれで SIDE_SPIN_DECELERATION ずつ一定に減る。
##   キューを水平に撞く限り、横回転は球の進む向きを変えない(曲がるのはクッションに当たったとき。CushionCollision)。
##   球が止まった後も、横回転が残っていればその場で回り続ける。その場の回転は SIDE_SPIN_IN_PLACE_SCALE 倍の速さで減る
##   (ユーザー指示 A: 止まった球が回り終わるまで次を打てないので、待ちを短く。走っている間の横回転は変わらない)。

## 転がり摩擦の減速度(px/s^2)。暫定値(以前の DECELERATION と同じ)。
const ROLLING_DECELERATION: float = 60.0 * TableGeometry.WORLD_SCALE
## 滑り摩擦の減速度(px/s^2)。暫定値。実物の滑り摩擦係数 0.2 前後を、この台の縮尺(半径6px)に合わせた値。
const SLIDING_DECELERATION: float = 400.0 * TableGeometry.WORLD_SCALE
## 滑りによる回転の変化の倍率(中身の詰まった球: 1 / (2/5) = 5/2)。
const SPIN_RESPONSE: float = 2.5
## この速さ(px/s)以下で転がっていたら停止させる。
const STOP_SPEED: float = 5.0 * TableGeometry.WORLD_SCALE
## 横回転の減り方(赤道の表面の速さの減速度、px/s^2)。暫定値。最大の横回転(PLAY 125%)が約3秒で無くなる。
const SIDE_SPIN_DECELERATION: float = 250.0 * TableGeometry.WORLD_SCALE
## 止まってその場で回っている球の横回転の減り方の倍率。暫定値。以前は 1(最長約8秒待った)。
const SIDE_SPIN_IN_PLACE_SCALE: float = 3.0


static func apply(state: BallState, dt: float) -> void:
	if state.side_spin != 0.0:
		var rate: float = SIDE_SPIN_DECELERATION
		if state.velocity == Vector2.ZERO and state.spin == Vector2.ZERO:
			rate *= SIDE_SPIN_IN_PLACE_SCALE
		state.side_spin = move_toward(state.side_spin, 0.0, rate * dt)
	var slip: Vector2 = state.velocity - state.spin
	var slip_speed: float = slip.length()
	var slip_change: float = (1.0 + SPIN_RESPONSE) * SLIDING_DECELERATION * dt
	if slip_speed > slip_change:
		var dir: Vector2 = slip / slip_speed
		state.velocity -= dir * SLIDING_DECELERATION * dt
		state.spin += dir * SPIN_RESPONSE * SLIDING_DECELERATION * dt
		return
	# 滑りがこのステップ内で無くなる: 転がりへ移る(velocity + spin / SPIN_RESPONSE を保存)
	if slip_speed > 0.0:
		var keep: float = 1.0 / SPIN_RESPONSE
		state.velocity = (state.velocity + state.spin * keep) / (1.0 + keep)
	state.spin = state.velocity
	var speed: float = state.velocity.length()
	var new_speed: float = speed - ROLLING_DECELERATION * dt
	if new_speed <= STOP_SPEED:
		state.velocity = Vector2.ZERO
		state.spin = Vector2.ZERO
		return
	state.velocity *= new_speed / speed
	state.spin = state.velocity
