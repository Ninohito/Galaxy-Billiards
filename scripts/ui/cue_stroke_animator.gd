class_name CueStrokeAnimator
extends RefCounted
## キューのストロークアニメーション状態を管理する(描画や物理演算自体は持たない)。
## 状態遷移: IDLE -> PULL_BACK -> STRIKE -> (インパクト通知) -> FOLLOW_THROUGH -> POST_HIT_HOLD -> IDLE
## POWER(0.0〜MAX_POWER) に応じて引き幅・前進速度・所要時間を変化させ、
## 先端が手球に接触する瞬間(tip_distance == BALL_RADIUS)を正確に通知する。

enum Phase { IDLE, PULL_BACK, STRIKE, FOLLOW_THROUGH, POST_HIT_HOLD, DISSOLVE }

const REST_TIP_DISTANCE: float = CueRenderer.REST_TIP_DISTANCE
const IMPACT_TIP_DISTANCE: float = TableGeometry.BALL_RADIUS

## POWER 0% / 200% 時のテイクバック距離(px)。
const MIN_PULLBACK_PX: float = 12.0 * TableGeometry.WORLD_SCALE
const MAX_PULLBACK_PX: float = 52.0 * TableGeometry.WORLD_SCALE
## POWER 0% / 200% 時のフォロースルー距離(px、接触点からの前進分)。
const MIN_FOLLOW_PX: float = 4.0 * TableGeometry.WORLD_SCALE
const MAX_FOLLOW_PX: float = 16.0 * TableGeometry.WORLD_SCALE

## 各フェーズの所要時間(秒)。強いほど前進が速く、全体が極端に長くならない範囲に調整。
const PULL_MIN_TIME: float = 0.22
const PULL_MAX_TIME: float = 0.28
const STRIKE_SLOW_TIME: float = 0.22
const STRIKE_FAST_TIME: float = 0.07
const FOLLOW_MIN_TIME: float = 0.08
const FOLLOW_MAX_TIME: float = 0.11
## 打撃後(フォロースルー完了後)にキューを表示したまま保つ時間(秒)。
const POST_HIT_HOLD_TIME: float = 1.0
## 表示終了時のDissolve消失時間(秒)。
const DISSOLVE_TIME: float = 0.42

var phase: Phase = Phase.IDLE
var tip_distance: float = REST_TIP_DISTANCE
var dissolve_progress: float = 0.0
var origin_position: Vector2 = Vector2.ZERO
var shot_data: ShotData = null

var _elapsed: float = 0.0
var _pull_distance: float = MIN_PULLBACK_PX
var _follow_distance: float = MIN_FOLLOW_PX
var _pull_duration: float = PULL_MIN_TIME
var _strike_duration: float = STRIKE_SLOW_TIME
var _follow_duration: float = FOLLOW_MIN_TIME
var _impact_shot: ShotData = null
var _impact_fired: bool = false


## ストローク中(打撃後保持を含む)なら true。
func is_active() -> bool:
	return phase != Phase.IDLE


## POWER に応じたストロークを開始する。
func start(p_shot_data: ShotData, cue_origin: Vector2) -> void:
	shot_data = p_shot_data
	origin_position = cue_origin
	var ratio: float = clampf(p_shot_data.power / ShotData.MAX_POWER, 0.0, 1.0)
	_pull_distance = lerpf(MIN_PULLBACK_PX, MAX_PULLBACK_PX, ratio)
	_follow_distance = lerpf(MIN_FOLLOW_PX, MAX_FOLLOW_PX, ratio)
	_pull_duration = lerpf(PULL_MIN_TIME, PULL_MAX_TIME, ratio)
	_strike_duration = lerpf(STRIKE_SLOW_TIME, STRIKE_FAST_TIME, ratio)
	_follow_duration = lerpf(FOLLOW_MAX_TIME, FOLLOW_MIN_TIME, ratio)

	tip_distance = REST_TIP_DISTANCE
	dissolve_progress = 0.0
	_elapsed = 0.0
	_impact_shot = null
	_impact_fired = false
	phase = Phase.PULL_BACK


## ストロークを即座に中止して初期状態に戻す(Rキーリセット時など)。
func cancel() -> void:
	_finish()
	_impact_shot = null
	_impact_fired = false


func _finish() -> void:
	phase = Phase.IDLE
	tip_distance = REST_TIP_DISTANCE
	dissolve_progress = 0.0
	shot_data = null
	_elapsed = 0.0


## 時間を進める。インパクト瞬間に到達したフレームは consume_impact_shot() が ShotData を返す。
func advance(delta: float) -> void:
	if phase == Phase.IDLE:
		return
	var remaining: float = delta
	while remaining > 0.0 and phase != Phase.IDLE:
		match phase:
			Phase.PULL_BACK:
				var step: float = minf(remaining, _pull_duration - _elapsed)
				_elapsed += step
				remaining -= step
				var t: float = clampf(_elapsed / _pull_duration, 0.0, 1.0)
				var eased: float = 1.0 - pow(1.0 - t, 3.0)
				tip_distance = lerpf(REST_TIP_DISTANCE, REST_TIP_DISTANCE + _pull_distance, eased)
				if _elapsed >= _pull_duration:
					phase = Phase.STRIKE
					_elapsed = 0.0
			Phase.STRIKE:
				var step: float = minf(remaining, _strike_duration - _elapsed)
				_elapsed += step
				remaining -= step
				var t: float = clampf(_elapsed / _strike_duration, 0.0, 1.0)
				var eased: float = t * t
				tip_distance = lerpf(REST_TIP_DISTANCE + _pull_distance, IMPACT_TIP_DISTANCE, eased)
				if _elapsed >= _strike_duration:
					tip_distance = IMPACT_TIP_DISTANCE
					if not _impact_fired:
						_impact_fired = true
						_impact_shot = shot_data
					phase = Phase.FOLLOW_THROUGH
					_elapsed = 0.0
			Phase.FOLLOW_THROUGH:
				var step: float = minf(remaining, _follow_duration - _elapsed)
				_elapsed += step
				remaining -= step
				var t: float = clampf(_elapsed / _follow_duration, 0.0, 1.0)
				var eased: float = 1.0 - (1.0 - t) * (1.0 - t)
				tip_distance = lerpf(IMPACT_TIP_DISTANCE, IMPACT_TIP_DISTANCE - _follow_distance, eased)
				if _elapsed >= _follow_duration:
					phase = Phase.POST_HIT_HOLD
					_elapsed = 0.0
			Phase.POST_HIT_HOLD:
				var step: float = minf(remaining, POST_HIT_HOLD_TIME - _elapsed)
				_elapsed += step
				remaining -= step
				if _elapsed >= POST_HIT_HOLD_TIME:
					phase = Phase.DISSOLVE
					_elapsed = 0.0
			Phase.DISSOLVE:
				var step: float = minf(remaining, DISSOLVE_TIME - _elapsed)
				_elapsed += step
				remaining -= step
				dissolve_progress = clampf(_elapsed / DISSOLVE_TIME, 0.0, 1.0)
				if _elapsed >= DISSOLVE_TIME:
					_finish()


## インパクトの瞬間を一度だけ取得して消費する。未到達または消費済みなら null。
func consume_impact_shot() -> ShotData:
	var result: ShotData = _impact_shot
	_impact_shot = null
	return result
