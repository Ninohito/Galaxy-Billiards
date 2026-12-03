class_name GameManager
extends Node
## Game Manager: ボールの初期配置、物理・描画・ルールへの橋渡し、ショット可否の管理を担当する。
## Phase C 時点: 配置・物理/ルール連携・スクラッチ時の手球自動復帰(練習モード用)を含む。

## ボールを初期配置にし直したときに発行する。
signal balls_reset
## ショットが発射されたときに発行する(旧FOUL表示のクリアなどに使用)。
signal shot_started
## 全ボール停止後にルール判定結果が確定したときに発行する。
signal shot_evaluated(fouls: Array[NineBallRules.FoulReason])

## ゲームの進行状態。
enum State { AIMING, BALLS_MOVING }

const BALL_SCENE: PackedScene = preload("res://scenes/ball.tscn")

## 9ボールのダイヤモンド配置(列ごと)。頂点が1番、中央が9番。
const RACK_LAYOUT: Array = [[1], [2, 3], [4, 9, 5], [6, 7], [8]]
## ボール同士が重ならないための隙間(px)。
const RACK_GAP: float = 0.5
## スクラッチ復帰時に他の球から離す余白(px)。
const RESPAWN_CLEARANCE: float = 1.0

var ball_states: Array[BallState] = []
var game_state: State = State.AIMING
var _cue_animating: bool = false
var _rules: NineBallRules = NineBallRules.new()

@onready var _balls_layer: Node2D = $"../Table/Balls"
@onready var _physics: BilliardPhysicsWorld = $"../PhysicsWorld"
@onready var _shot_controller: ShotController = $"../ShotController"


func _ready() -> void:
	_physics.ball_pocketed.connect(_on_ball_pocketed)
	_physics.balls_collided.connect(_on_balls_collided)
	_shot_controller.shot_fired.connect(_on_shot_fired)
	setup_balls()


func _process(_delta: float) -> void:
	# 全ボールが停止したら、ショット結果を確定し、次のショット状態へ戻す。
	if game_state == State.BALLS_MOVING and not _physics.is_any_moving():
		game_state = State.AIMING
		var fouls: Array[NineBallRules.FoulReason] = _rules.finish_shot()
		if NineBallRules.FoulReason.SCRATCH in fouls:
			_respawn_cue_ball()
		shot_evaluated.emit(fouls)


## キューのストローク・打撃後表示・Dissolve中かどうかを設定する。
func set_cue_animating(active: bool) -> void:
	_cue_animating = active


## 今ショットを打てるか(ボール停止中・手球が盤上・キューアニメーション完了済み)。
func can_shoot() -> bool:
	if game_state != State.AIMING or _cue_animating:
		return false
	var cue: BallState = _physics.get_ball(0)
	return cue != null and not cue.is_pocketed


## ボールを初期配置にし、物理と描画へ登録する。
func setup_balls() -> void:
	for child in _balls_layer.get_children():
		_balls_layer.remove_child(child)
		child.queue_free()
	ball_states = _create_initial_layout()
	_physics.setup(ball_states)
	_rules.reset()
	game_state = State.AIMING
	for state in ball_states:
		var ball: BallRenderer = BALL_SCENE.instantiate() as BallRenderer
		ball.bind_state(state)
		_balls_layer.add_child(ball)
	balls_reset.emit()


func _create_initial_layout() -> Array[BallState]:
	var states: Array[BallState] = []
	var spacing: float = TableGeometry.BALL_RADIUS * 2.0 + RACK_GAP
	var column_step: float = spacing * sqrt(3.0) / 2.0
	var foot: Vector2 = TableGeometry.get_foot_spot()

	states.append(BallState.new(0, TableGeometry.get_head_spot()))
	for col in range(RACK_LAYOUT.size()):
		var column: Array = RACK_LAYOUT[col]
		var count: int = column.size()
		for row in range(count):
			var offset_y: float = (float(row) - float(count - 1) * 0.5) * spacing
			var pos: Vector2 = Vector2(foot.x + column_step * float(col), foot.y + offset_y)
			states.append(BallState.new(column[row], pos))
	return states


func _on_shot_fired(_data: ShotData) -> void:
	game_state = State.BALLS_MOVING
	_rules.begin_shot(ball_states)
	shot_started.emit()


func _on_balls_collided(ball_a_id: int, ball_b_id: int) -> void:
	_rules.on_balls_collided(ball_a_id, ball_b_id)


func _on_ball_pocketed(ball_id: int) -> void:
	_rules.on_ball_pocketed(ball_id)


## スクラッチ後の簡易練習復帰: ヘッドスポットまたはその近傍の空き位置に手球を戻す。
func _respawn_cue_ball() -> void:
	var cue: BallState = _physics.get_ball(0)
	if cue == null:
		return
	var pos: Vector2 = _find_free_respawn_position(TableGeometry.get_head_spot(), cue.radius)
	cue.position = pos
	cue.velocity = Vector2.ZERO
	cue.spin = Vector2.ZERO
	cue.is_pocketed = false


func _find_free_respawn_position(preferred: Vector2, cue_radius: float) -> Vector2:
	if _is_position_free_for_cue(preferred, cue_radius):
		return preferred

	var size: Vector2 = TableGeometry.PLAYFIELD_SIZE
	var max_radius: float = size.length()
	var step: float = 4.0
	var angle_steps: int = 16
	var r: float = step
	while r <= max_radius:
		for k in range(angle_steps):
			var angle: float = TAU * float(k) / float(angle_steps)
			var candidate: Vector2 = preferred + Vector2.from_angle(angle) * r
			if _is_position_free_for_cue(candidate, cue_radius):
				return candidate
		r += step

	# 念のための全盤面フォールバック
	var margin: float = cue_radius + RESPAWN_CLEARANCE
	var best: Vector2 = preferred
	var best_dist_sq: float = INF
	var y: float = margin
	while y <= size.y - margin:
		var x: float = margin
		while x <= size.x - margin:
			var candidate: Vector2 = Vector2(x, y)
			if _is_position_free_for_cue(candidate, cue_radius):
				var d2: float = candidate.distance_squared_to(preferred)
				if d2 < best_dist_sq:
					best_dist_sq = d2
					best = candidate
			x += step
		y += step
	return best


func _is_position_free_for_cue(pos: Vector2, cue_radius: float) -> bool:
	var size: Vector2 = TableGeometry.PLAYFIELD_SIZE
	var margin: float = cue_radius + RESPAWN_CLEARANCE
	if pos.x < margin or pos.x > size.x - margin or pos.y < margin or pos.y > size.y - margin:
		return false
	for state in ball_states:
		if state.ball_id == 0 or state.is_pocketed:
			continue
		var min_dist: float = cue_radius + state.radius + RESPAWN_CLEARANCE
		if pos.distance_squared_to(state.position) < min_dist * min_dist:
			return false
	return true
