class_name GameManager
extends Node
## Game Manager: ボールの初期配置、物理・描画・ルールへの橋渡し、ショット可否の管理を担当する。
## Phase C 時点: 配置・物理/ルール連携・スクラッチ時の手球自動復帰(練習モード用)を含む。
## 手球を動かせる状態(ボールインハンド): ラックを組んだとき(ブレイク。ヘッドストリングより手前だけ)、
##   ファウルの後(台のどこでも)、SETTINGS の MOVE CUE BALL(ブレイク前ならヘッドストリングより手前、それ以外はどこでも)。
##   次のショットを打つまで続く。手球を持ち上げている間(UIが set_cue_ball_held)は打てない。
##   どこに置けるかの判定と、置く処理はここで行う(UIは move_cue_ball を呼ぶだけ)。

## ボールを初期配置にし直したときに発行する。
signal balls_reset
## ショットが発射されたときに発行する(旧FOUL表示のクリアなどに使用)。
signal shot_started
## 全ボール停止後にルール判定結果が確定したときに発行する。
signal shot_evaluated(fouls: Array[NineBallRules.FoulReason])
## ショットが発射された直後、何かを変える前に発行する。snapshot は打つ直前の状態(capture_snapshot)。
## REFRAIN(Refrain Manager)が RETRY のために受け取る。
signal pre_shot(snapshot: Dictionary, data: ShotData)
## restore_snapshot で打つ前の状態に戻したときに発行する。
signal snapshot_restored

## ゲームの進行状態。
enum State { AIMING, BALLS_MOVING }

const BALL_SCENE: PackedScene = preload("res://scenes/ball.tscn")

## 9ボールのダイヤモンド配置(列ごと)。頂点が1番、中央が9番。
const RACK_LAYOUT: Array = [[1], [2, 3], [4, 9, 5], [6, 7], [8]]
## ボール同士が重ならないための隙間(px)。
const RACK_GAP: float = 0.5 * TableGeometry.WORLD_SCALE
## ラックの不揃い: 的球それぞれを、この距離(px)以内でランダムにずらす(実際のラックも完全には揃わない)。
## 完全に揃っていると、まっすぐのブレイクで散り方が左右対称になって不自然なため。
## RACK_GAP の半分以下なら球どうしは重ならない。物理・ショットには乱数を入れない(REFRAIN の REPLAY が同じ結果になるように)。
## ずれは打つ直前の状態(capture_snapshot)に含まれるので、REFRAIN でも同じラックが再現される。暫定値。
const RACK_JITTER: float = 0.25 * TableGeometry.WORLD_SCALE
## スクラッチ復帰時に他の球から離す余白(px)。
const RESPAWN_CLEARANCE: float = 1.0 * TableGeometry.WORLD_SCALE

var ball_states: Array[BallState] = []
var game_state: State = State.AIMING
var _cue_animating: bool = false
var _rules: NineBallRules = NineBallRules.new()
## 手球を動かせる状態か、ヘッドストリングより手前に限るか、今持ち上げているか。
var ball_in_hand: bool = false
var ball_in_hand_behind_head_string: bool = false
var cue_ball_held: bool = false
## ラックを組んでから、まだブレイクを打っていないか。
var _break_pending: bool = false
## 次のショットでスクラッチしても手球をすぐ戻さない(REFRAIN の REPLAY 用。結果が出ると false に戻る)。
var defer_scratch_respawn: bool = false
## スクラッチした手球を戻すのを待っている(respawn_pending_cue_ball で戻す。ファウルなので戻すと動かせる状態)。
var cue_respawn_pending: bool = false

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
			if defer_scratch_respawn:
				cue_respawn_pending = true
			else:
				_respawn_cue_ball()
		defer_scratch_respawn = false
		if not fouls.is_empty():
			start_ball_in_hand(false)
		shot_evaluated.emit(fouls)


## キューのストローク・打撃後表示・Dissolve中かどうかを設定する。
func set_cue_animating(active: bool) -> void:
	_cue_animating = active


## 今ショットを打てるか(ボール停止中・手球が盤上・キューアニメーション完了済み)。
func can_shoot() -> bool:
	if game_state != State.AIMING or _cue_animating or cue_ball_held:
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
	_break_pending = true
	start_ball_in_hand(true)
	for state in ball_states:
		var ball: BallRenderer = BALL_SCENE.instantiate() as BallRenderer
		ball.bind_state(state)
		ball.playback = _physics
		_balls_layer.add_child(ball)
	balls_reset.emit()


## 初期配置を作る。jitter: 的球をランダムにずらす最大距離(px。0 なら完全に揃ったラック)。
## seed_value: 乱数の種(-1 なら毎回ちがう。テストで同じラックを作るときに指定する)。
func _create_initial_layout(jitter: float = RACK_JITTER, seed_value: int = -1) -> Array[BallState]:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	if seed_value >= 0:
		rng.seed = seed_value
	else:
		rng.randomize()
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
			if jitter > 0.0:
				# 円の中で一様に(中心に偏らないよう半径は平方根で)
				pos += Vector2.from_angle(rng.randf() * TAU) * jitter * sqrt(rng.randf())
			states.append(BallState.new(column[row], pos))
	return states


## 手球を動かせる状態にする。behind_head_string: ヘッドストリングより手前に限る(ブレイク)。
func start_ball_in_hand(behind_head_string: bool) -> void:
	ball_in_hand = true
	ball_in_hand_behind_head_string = behind_head_string
	cue_ball_held = false
	# ブレイクの範囲に限るのに手球が範囲外にあるときは、ヘッドスポット付近へ戻す
	var cue: BallState = _physics.get_ball(0)
	if cue != null and not cue.is_pocketed and not is_valid_cue_position(cue.position):
		cue.position = _find_free_respawn_position(TableGeometry.get_head_spot(), cue.radius)


## SETTINGS の MOVE CUE BALL。ボールが止まっているときだけ。ブレイク前ならヘッドストリングより手前に限る。
func start_manual_ball_in_hand() -> bool:
	if game_state != State.AIMING or _cue_animating:
		return false
	start_ball_in_hand(_break_pending)
	return true


## 手球を持ち上げている(true)/置いた(false)。持ち上げている間は打てない。
func set_cue_ball_held(held: bool) -> void:
	cue_ball_held = held and ball_in_hand


## 手球を pos へ動かす(置ける位置のときだけ)。動かしたら true。
func move_cue_ball(pos: Vector2) -> bool:
	if not ball_in_hand or game_state != State.AIMING:
		return false
	var cue: BallState = _physics.get_ball(0)
	if cue == null or cue.is_pocketed or not is_valid_cue_position(pos):
		return false
	cue.position = pos
	cue.velocity = Vector2.ZERO
	cue.spin = Vector2.ZERO
	cue.side_spin = 0.0
	cue.height = 0.0
	cue.vertical_velocity = 0.0
	return true


## pos を手球を置ける範囲(台の内側・ブレイクならヘッドストリングより手前)に収めた位置。他の球との重なりは見ない。
func clamp_cue_position(pos: Vector2) -> Vector2:
	var margin: float = TableGeometry.BALL_RADIUS + RESPAWN_CLEARANCE
	var size: Vector2 = TableGeometry.PLAYFIELD_SIZE
	var max_x: float = size.x - margin
	if ball_in_hand_behind_head_string:
		max_x = minf(max_x, head_string_x())
	return Vector2(clampf(pos.x, margin, max_x), clampf(pos.y, margin, size.y - margin))


## 手球を置ける位置か(台の内側・他の球と重ならない・ブレイクならヘッドストリングより手前)。
func is_valid_cue_position(pos: Vector2) -> bool:
	if ball_in_hand_behind_head_string and pos.x > head_string_x():
		return false
	return _is_position_free_for_cue(pos, TableGeometry.BALL_RADIUS)


## ヘッドストリングの位置(プレイフィールド座標の x)。ブレイクではこれより手前(左)に手球を置く。
static func head_string_x() -> float:
	return TableGeometry.get_head_spot().x


## 今の状態(球の配置・向き・ポケット済みか、手球を動かせる状態、ブレイク前か)を記録する。
## ショット中に呼ぶと、その時点の位置になる(打つ直前の状態は pre_shot で受け取る)。
func capture_snapshot() -> Dictionary:
	var balls: Array[Dictionary] = []
	for state in ball_states:
		balls.append({
			"id": state.ball_id,
			"position": state.position,
			"orientation": state.orientation,
			"pocketed": state.is_pocketed,
		})
	return {
		"balls": balls,
		"ball_in_hand": ball_in_hand,
		"behind_head_string": ball_in_hand_behind_head_string,
		"break_pending": _break_pending,
		"respawn_pending": cue_respawn_pending,
	}


## capture_snapshot の状態に戻す。ボールはすべて止め、ショット中ならその判定は捨てる(打つ前に戻る)。
func restore_snapshot(snapshot: Dictionary) -> void:
	for entry in snapshot["balls"]:
		var state: BallState = _physics.get_ball(int(entry["id"]))
		if state == null:
			continue
		state.position = entry["position"]
		state.orientation = entry["orientation"]
		state.is_pocketed = entry["pocketed"]
		state.velocity = Vector2.ZERO
		state.spin = Vector2.ZERO
		state.side_spin = 0.0
		state.height = 0.0
		state.vertical_velocity = 0.0
	_rules.reset()
	game_state = State.AIMING
	ball_in_hand = snapshot["ball_in_hand"]
	ball_in_hand_behind_head_string = snapshot["behind_head_string"]
	cue_ball_held = false
	_break_pending = snapshot["break_pending"]
	defer_scratch_respawn = false
	cue_respawn_pending = bool(snapshot.get("respawn_pending", false))
	snapshot_restored.emit()


func _on_shot_fired(data: ShotData) -> void:
	pre_shot.emit(capture_snapshot(), data)
	ball_in_hand = false
	cue_ball_held = false
	_break_pending = false
	game_state = State.BALLS_MOVING
	_rules.begin_shot(ball_states)
	shot_started.emit()


func _on_balls_collided(ball_a_id: int, ball_b_id: int) -> void:
	_rules.on_balls_collided(ball_a_id, ball_b_id)


func _on_ball_pocketed(ball_id: int) -> void:
	_rules.on_ball_pocketed(ball_id)


## 直前のショットで落ちた的球(1〜9)。Rule Manager の記録を読むだけ(対戦の手番の判定に使う)。
func last_pocketed_ids() -> Array[int]:
	return _rules.pocketed_ids.duplicate()


## まだブレイクを打っていないか。
func is_break_pending() -> bool:
	return _break_pending


## 落ちた的球を台に戻す(対戦でファウル中に9番が落ちたとき)。フットスポットに置き、
## 空いていなければフットスポットからフットレール側へ、さらに近くの空いた位置を探す。
func respot_ball(ball_id: int) -> void:
	var state: BallState = _physics.get_ball(ball_id)
	if state == null:
		return
	var foot: Vector2 = TableGeometry.get_foot_spot()
	var pos: Vector2 = foot
	var step: float = state.radius * 0.5
	var limit: float = TableGeometry.PLAYFIELD_SIZE.x - state.radius - RESPAWN_CLEARANCE
	while not _is_position_free(pos, state.radius, ball_id) and pos.x + step <= limit:
		pos.x += step
	if not _is_position_free(pos, state.radius, ball_id):
		pos = _find_free_position(foot, state.radius, ball_id)
	state.position = pos
	state.velocity = Vector2.ZERO
	state.spin = Vector2.ZERO
	state.side_spin = 0.0
	state.height = 0.0
	state.vertical_velocity = 0.0
	state.is_pocketed = false


## 待っていたスクラッチの手球を戻す(cue_respawn_pending のときだけ)。戻したら true。
func respawn_pending_cue_ball() -> bool:
	if not cue_respawn_pending:
		return false
	cue_respawn_pending = false
	_respawn_cue_ball()
	return true


## スクラッチ後の簡易練習復帰: ヘッドスポットまたはその近傍の空き位置に手球を戻す。
func _respawn_cue_ball() -> void:
	var cue: BallState = _physics.get_ball(0)
	if cue == null:
		return
	var pos: Vector2 = _find_free_respawn_position(TableGeometry.get_head_spot(), cue.radius)
	cue.position = pos
	cue.velocity = Vector2.ZERO
	cue.spin = Vector2.ZERO
	cue.side_spin = 0.0
	cue.height = 0.0
	cue.vertical_velocity = 0.0
	cue.is_pocketed = false


func _find_free_respawn_position(preferred: Vector2, cue_radius: float) -> Vector2:
	return _find_free_position(preferred, cue_radius, 0)


## preferred に近い、球 exclude_id を半径 radius で置ける空いた位置。
func _find_free_position(preferred: Vector2, cue_radius: float, exclude_id: int) -> Vector2:
	if _is_position_free(preferred, cue_radius, exclude_id):
		return preferred

	var size: Vector2 = TableGeometry.PLAYFIELD_SIZE
	var max_radius: float = size.length()
	var step: float = 4.0 * TableGeometry.WORLD_SCALE
	var angle_steps: int = 16
	var r: float = step
	while r <= max_radius:
		for k in range(angle_steps):
			var angle: float = TAU * float(k) / float(angle_steps)
			var candidate: Vector2 = preferred + Vector2.from_angle(angle) * r
			if _is_position_free(candidate, cue_radius, exclude_id):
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
			if _is_position_free(candidate, cue_radius, exclude_id):
				var d2: float = candidate.distance_squared_to(preferred)
				if d2 < best_dist_sq:
					best_dist_sq = d2
					best = candidate
			x += step
		y += step
	return best


func _is_position_free_for_cue(pos: Vector2, cue_radius: float) -> bool:
	return _is_position_free(pos, cue_radius, 0)


## 球 exclude_id を pos に置いても、台の内側で、ほかの盤上の球と重ならないか。
func _is_position_free(pos: Vector2, cue_radius: float, exclude_id: int) -> bool:
	var size: Vector2 = TableGeometry.PLAYFIELD_SIZE
	var margin: float = cue_radius + RESPAWN_CLEARANCE
	if pos.x < margin or pos.x > size.x - margin or pos.y < margin or pos.y > size.y - margin:
		return false
	for state in ball_states:
		if state.ball_id == exclude_id or state.is_pocketed:
			continue
		var min_dist: float = cue_radius + state.radius + RESPAWN_CLEARANCE
		if pos.distance_squared_to(state.position) < min_dist * min_dist:
			return false
	return true
