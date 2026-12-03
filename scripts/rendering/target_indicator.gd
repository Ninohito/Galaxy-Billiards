class_name TargetIndicator
extends Node2D
## 9ボールの正式ターゲット(盤上に残っている最小番号の的球)を白いパルスリングで囲む表示専用ノード。
## ボールが1つでも移動している間は表示を停止し、全ボール停止後にアニメーションを再開する。
## ルール判定やホバー表示とは独立して動作し、物理状態は読み取るだけで変更しない。

const TARGET_COLOR: Color = Color(1.0, 1.0, 1.0, 0.8)
const PULSE_DURATION: float = 1.6
const PAUSE_DURATION: float = 1.1
const MIN_RADIUS_SCALE: float = 1.18
const MAX_RADIUS_SCALE: float = 1.45
const LINE_WIDTH: float = 1.0

var _target_ball: BallState = null
var _drawn_ball_id: int = -1
var _pulse_time: float = 0.0
var _active: bool = false

@onready var _physics: BilliardPhysicsWorld = $"../../PhysicsWorld"


func _process(delta: float) -> void:
	if _physics.is_any_moving():
		if _active:
			_active = false
			_target_ball = null
			_drawn_ball_id = -1
			_pulse_time = 0.0
			queue_redraw()
		return

	var next_target: BallState = NineBallRules.get_lowest_target(_physics.balls)
	if next_target == null:
		if _active:
			_active = false
			_target_ball = null
			_drawn_ball_id = -1
			_pulse_time = 0.0
			queue_redraw()
		return

	if not _active or next_target.ball_id != _drawn_ball_id:
		_pulse_time = 0.0
	else:
		_pulse_time = fposmod(_pulse_time + delta, PULSE_DURATION + PAUSE_DURATION)

	_active = true
	_target_ball = next_target
	_drawn_ball_id = next_target.ball_id
	queue_redraw()


func _draw() -> void:
	if not _active or _target_ball == null or _target_ball.is_pocketed:
		return
	var center: Vector2 = _target_ball.position.round()
	PixelDraw.draw_pulse_ring(
		self,
		center,
		_target_ball.radius * MIN_RADIUS_SCALE,
		_target_ball.radius * MAX_RADIUS_SCALE,
		_pulse_time,
		PULSE_DURATION,
		PAUSE_DURATION,
		TARGET_COLOR,
		LINE_WIDTH
	)
