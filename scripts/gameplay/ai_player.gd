class_name AiPlayer
extends Node
## AI の手番を進める(対戦の AI 側)。考える(AiShotPlanner)→ 構えを見せる → 打つ、の順に、UI へ頼む。
## AI は人と同じく ShotData を作って渡すだけで、物理を直接動かさない(打つのは UI のストローク → Shot Controller)。
## 手球を動かせるとき(ファウルの後)は、GameManager.move_cue_ball で置き場所を決めてから考える。
## 強さ(Level): 照準の誤差・強さの誤差・試す候補の数・次の位置まで考えるか・ジャンプを使うか、で変える。数値は暫定。

## 構え(照準・撞点・キュー)を見せるよう UI に頼む。
signal aim_requested(data: ShotData)
## 打つ(ストロークを始める)よう UI に頼む。
signal shot_requested(data: ShotData)
## 考え始めた / 考え終わった(表示用)。
signal thinking_changed(active: bool)

enum Level { EASY, NORMAL, HARD }
const LEVEL_NAMES: Array[String] = ["EASY", "NORMAL", "HARD"]

## 強さの段階ごとの値。
##  aim_sd: 照準の誤差(度、正規分布の標準偏差)、power_sd: 強さの誤差(割合)
##  power_bias: 打つときに強さを平均でこの割合だけ強める(よわい・ふつうは少し強く打ってしまう。ユーザー指示)
##  pocket_speed: 狙う球をポケットへこの速さ(px/s、縮尺1.0)で入れるつもりで強さを決める(口でちょうど止まる強さだと、
##    少しずれただけで手前で止まるため。ユーザー指示)。pocket_speed_min: 考えるときに、これより遅く入るショットは
##    「やっと届く」として確実に入るとは見なさない(強めて打ち直す)
##  pockets: やさしい順に入れてみるポケットの数の上限(確実に入るものが見つかれば残りは試さない)。refine_pockets は使っていない
##  power_scales / spins: 次の位置を比べるときの強さの倍率・撞点の縦
##  position_weight: 次の位置をどれだけ重んじるか、safety_weight: 守りをどれだけ重んじるか
##  safety_powers: 当てる候補(正面・薄め・クッション)の強さ
##  robust_checks: 確かめる回数の上限(1回 = 照準を左右にずらして2本)、robust_deg: ずらす角度の最低(照準の誤差の2倍と大きいほう)
##  break_power: ブレイクの強さ、place_cue: 手球を動かせるとき置き場所を選ぶ
##  rich_power_scales / rich_spins_y / rich_spins_x: 豊かなショット(次の位置が悪いとき、どのポケットも1本目で入らないとき)の強さの倍率・撞点の縦・横
##    (rich_spins_y が空なら第3段階なし)
##  jump_pockets / jump_tries / jump_angles / jump_powers: 手前が塞がれたときジャンプで試すポケットの数・1つあたりの数・角度・強さ
const PARAMS: Dictionary = {
	Level.EASY: {
		"aim_sd": 0.8, "power_sd": 0.05, "power_bias": 0.08, "pocket_speed": 170.0, "pocket_speed_min": 120.0, "pockets": 2, "refine_pockets": 0, "power_scales": [], "spins": [],
		"position_weight": 0.0, "safety_weight": 0.0, "safety_powers": [0.6, 0.9],
		"robust_checks": 1, "robust_deg": 0.0, "break_power": 1.6, "place_cue": false,
		"jump_pockets": 0, "jump_tries": 0, "jump_angles": [], "jump_powers": [],
		"rich_power_scales": [], "rich_spins_y": [], "rich_spins_x": [],
	},
	Level.NORMAL: {
		"aim_sd": 0.28, "power_sd": 0.025, "power_bias": 0.05, "pocket_speed": 150.0, "pocket_speed_min": 110.0, "pockets": 4, "refine_pockets": 2, "power_scales": [0.8, 1.25],
		"spins": [0.0, -0.6, 0.6], "position_weight": 0.7, "safety_weight": 0.6,
		"safety_powers": [0.5, 0.8], "robust_checks": 4, "robust_deg": 0.4, "break_power": 1.85, "place_cue": true,
		"jump_pockets": 2, "jump_tries": 2, "jump_angles": [35.0, 45.0, 55.0, 65.0], "jump_powers": [1.4, 1.6, 1.8, 2.0],
		"rich_power_scales": [0.9, 1.1], "rich_spins_y": [-0.3, 0.3, 0.85], "rich_spins_x": [-0.5, 0.0, 0.5],
	},
	Level.HARD: {
		"aim_sd": 0.15, "power_sd": 0.015, "power_bias": 0.0, "pocket_speed": 135.0, "pocket_speed_min": 115.0, "pockets": 5, "refine_pockets": 3, "power_scales": [0.75, 1.3],
		"spins": [0.0, -0.7, 0.4, 0.85], "position_weight": 1.0, "safety_weight": 1.0,
		"safety_powers": [0.45, 0.75], "robust_checks": 6, "robust_deg": 0.3, "break_power": 2.0, "place_cue": true,
		"jump_pockets": 3, "jump_tries": 3, "jump_angles": [35.0, 45.0, 55.0, 65.0], "jump_powers": [1.3, 1.5, 1.7, 1.85, 2.0],
		"rich_power_scales": [0.7, 1.0, 1.4], "rich_spins_y": [-0.85, -0.3, 0.3, 0.85], "rich_spins_x": [-0.6, 0.0, 0.6],
	},
}


## 考える時間(秒)の範囲(ユーザー指示: 5〜7秒)。毎回この範囲からランダムに決める。計算が速く終わっても、
## この時間までは考えているように見せる(計算がこれより長くかかれば、終わるまで待つ)。テストでは短くする。
var think_seconds_range: Vector2 = Vector2(5.0, 7.0)
## 考える時間の上限(秒、ユーザー指示: 最長10秒)。計算が終わっていなくても、ここまでで最良のショットを打つ。
var max_think_seconds: float = 10.0
## 端末の速さに合わせる(ユーザー指示: 端末によって考える速さが違うので、十分な時間を見積もる)。
## 考えている間に「1本試すのにかかった実際の時間(フレームの合間を含む)」を測り、残りの本数から終わる時刻を見積もる。
##  - 上限までに終わらない見込みなら、1フレームに使う時間を THINK_BUDGET_MAX_USEC まで増やす(盤面は止まっているので描画が少し遅れてもよい)。
##  - 確かめ(照準をずらした打ち直し)の見込みの時間 × WRAP_UP_MARGIN だけ上限より前に、残りの候補を捨てて確かめへ進む
##    (確かめを飛ばすと、少しずれただけで当たらない狙いを選びやすいため)。
const THINK_BUDGET_MAX_USEC: int = 25000
const WRAP_UP_MARGIN: float = 1.4
const WRAP_UP_MIN_SECONDS: float = 0.5
## 見積もった、考え終わる時刻(秒。表示・テスト用)。
var estimated_think_seconds: float = 0.0
## 構えを見せてから打つまで(秒)。
const AIM_SECONDS: float = 0.9
## 1フレームに考えに使う時間(マイクロ秒)。考えている間は盤面が動かないので、描画は少し遅くなってもよい。
## Web では、ラックが全部残っている盤面で1候補あたり約70msかかった(ネイティブの約10倍)。
const THINK_BUDGET_USEC: int = 10000
## 打つよう頼んでから、ショットが始まらなかったときに考え直すまで(秒)。
const SHOT_TIMEOUT_SECONDS: float = 3.0

enum Phase { IDLE, THINKING, AIMING, SHOOTING }

var phase: Phase = Phase.IDLE
var rng: RandomNumberGenerator = RandomNumberGenerator.new()
## 直前に決めたショット(誤差を入れた後)と、考えた候補の数・かかった時間(テスト・調整用)。
var last_shot: ShotData = null
var last_candidates: int = 0
var last_think_usec: int = 0

var _planner: AiShotPlanner
var _world: BilliardPhysicsWorld
var _timer: float = 0.0
var _think_usec: int = 0
var _think_seconds: float = 0.0
var _budget_usec: int = THINK_BUDGET_USEC
var _wrap_up_at: float = 0.0
var _planned: ShotData = null

@onready var _game: GameManager = $"../GameManager"
@onready var _physics: BilliardPhysicsWorld = $"../PhysicsWorld"
@onready var _match: MatchManager = $"../MatchManager"


func _ready() -> void:
	rng.randomize()
	_world = BilliardPhysicsWorld.new()
	_world.name = "AiSimWorld"
	add_child(_world)
	_planner = AiShotPlanner.new(_world, rng)
	_game.shot_started.connect(_on_shot_started)
	# ラックを組み直した・手番が替わったら、考え途中・構え途中のショットは捨てる(古い狙いで打たないように)
	_game.balls_reset.connect(_reset)
	_match.turn_changed.connect(func(_player: int) -> void: _reset())


func level_params() -> Dictionary:
	return PARAMS[clampi(_match.effective_ai_level(), 0, LEVEL_NAMES.size() - 1)]


func _process(delta: float) -> void:
	if not _match.is_ai_turn():
		_reset()
		return
	match phase:
		Phase.IDLE:
			if _game.can_shoot():
				_begin_turn()
		Phase.THINKING:
			_timer += delta
			_update_think_estimate()
			if _timer >= _wrap_up_at:
				_planner.wrap_up()
			var t0: int = Time.get_ticks_usec()
			var done: bool = _planner.advance(_budget_usec)
			_think_usec += Time.get_ticks_usec() - t0
			if (done and _timer >= _think_seconds) or _timer >= max_think_seconds:
				_decide()
		Phase.AIMING:
			_timer += delta
			if _timer >= AIM_SECONDS and _game.can_shoot():
				phase = Phase.SHOOTING
				_timer = 0.0
				shot_requested.emit(last_shot)
		Phase.SHOOTING:
			_timer += delta
			if _timer >= SHOT_TIMEOUT_SECONDS and _game.can_shoot():
				_reset()


func _reset() -> void:
	if phase == Phase.THINKING:
		thinking_changed.emit(false)
	phase = Phase.IDLE
	_timer = 0.0


func _on_shot_started() -> void:
	if phase == Phase.SHOOTING:
		phase = Phase.IDLE


func _begin_turn() -> void:
	var p: Dictionary = level_params()
	_timer = 0.0
	_think_usec = 0
	if _game.is_break_pending():
		_planned = plan_break(p)
		last_candidates = 0
		_show_aim(_planned)
		return
	if _game.ball_in_hand and bool(p["place_cue"]):
		var pos: Variant = choose_cue_position(_game.ball_states)
		if pos != null:
			_game.move_cue_ball(pos)
	_planner.start(_game.ball_states, p)
	_think_seconds = rng.randf_range(think_seconds_range.x, think_seconds_range.y)
	_budget_usec = THINK_BUDGET_USEC
	_wrap_up_at = max_think_seconds - WRAP_UP_MIN_SECONDS
	estimated_think_seconds = _think_seconds
	phase = Phase.THINKING
	thinking_changed.emit(true)


## 端末の速さから、考え終わる時刻・1フレームに使う時間・確かめへ進む時刻を見積もり直す。
func _update_think_estimate() -> void:
	var sims: int = _planner.result_count()
	if sims < 2 or _timer <= 0.0:
		return
	var per_sim: float = _timer / float(sims)
	var finish: float = _timer + float(_planner.estimate_remaining()) * per_sim
	estimated_think_seconds = clampf(maxf(finish, _think_seconds), _think_seconds, max_think_seconds)
	if finish > max_think_seconds * 0.8 and _budget_usec < THINK_BUDGET_MAX_USEC:
		_budget_usec = mini(THINK_BUDGET_MAX_USEC, _budget_usec * 3 / 2)
	var checks_time: float = float(_planner.check_estimate()) * per_sim * WRAP_UP_MARGIN
	_wrap_up_at = max_think_seconds - clampf(checks_time, WRAP_UP_MIN_SECONDS, max_think_seconds * 0.5)


func _decide() -> void:
	thinking_changed.emit(false)
	last_candidates = _planner.result_count()
	last_think_usec = _think_usec
	_planned = _planner.best()
	if _planned == null:
		_planned = _fallback_shot()
	_show_aim(_planned)


func _show_aim(planned: ShotData) -> void:
	last_shot = with_error(planned, level_params())
	phase = Phase.AIMING
	_timer = 0.0
	aim_requested.emit(last_shot)


## ブレイクの打ち方(ユーザー指示: いくつか用意し、プレイヤーが直前に打ったブレイクとは別の打ち方を選ぶ)。
## 手球の位置(ヘッドストリング上。y は台の短い辺に対する割合、rail なら縁から少し離した位置)と撞点の縦。
## どれも1番の正面を BREAK キューで撞く。強さは段階ごと(PARAMS の break_power)。
const BREAK_PATTERNS: Array[Dictionary] = [
	{"name": "CENTER", "y": 0.5, "rail": false, "spin_y": 0.0},
	{"name": "CENTER DRAW", "y": 0.5, "rail": false, "spin_y": -0.45},
	{"name": "QUARTER TOP", "y": 0.25, "rail": false, "spin_y": 0.0},
	{"name": "QUARTER BOTTOM", "y": 0.75, "rail": false, "spin_y": 0.0},
	{"name": "SIDE TOP", "y": 0.0, "rail": true, "spin_y": 0.0},
	{"name": "SIDE BOTTOM", "y": 1.0, "rail": true, "spin_y": 0.0},
]
## サイドブレイクの手球を縁(球の中心が動ける範囲の端)から離す距離(px)。
const BREAK_RAIL_GAP: float = 10.0 * TableGeometry.WORLD_SCALE

## 直前に選んだブレイクの打ち方(BREAK_PATTERNS の番号。テスト・表示用)。
var last_break_pattern: int = -1


## ブレイクの手球の位置の区分: 0 = 上(台の短い辺の 0.4 より上)、1 = 中央、2 = 下。
static func break_zone(pos: Vector2) -> int:
	var ratio: float = pos.y / TableGeometry.PLAYFIELD_SIZE.y
	if ratio < 0.4:
		return 0
	if ratio > 0.6:
		return 2
	return 1


## 打ち方 index の手球の位置。
static func break_position(index: int) -> Vector2:
	var pattern: Dictionary = BREAK_PATTERNS[index]
	var h: float = TableGeometry.PLAYFIELD_SIZE.y
	var y: float = float(pattern["y"]) * h
	if bool(pattern["rail"]):
		var edge: float = TableGeometry.BALL_RADIUS + GameManager.RESPAWN_CLEARANCE + BREAK_RAIL_GAP
		y = edge if float(pattern["y"]) < 0.5 else h - edge
	return Vector2(GameManager.head_string_x(), y)


## ブレイクの打ち方を選ぶ: プレイヤーが直前に打ったブレイクの位置の区分(上・中央・下)と違うものから、ランダムに。
## プレイヤーがまだ打っていなければ、すべてから。avoid_zone: 避ける区分(-1 なら避けない)。
func choose_break_pattern(avoid_zone: int) -> int:
	var options: Array[int] = []
	for i in range(BREAK_PATTERNS.size()):
		if avoid_zone < 0 or break_zone(break_position(i)) != avoid_zone:
			options.append(i)
	return options[rng.randi_range(0, options.size() - 1)]


## ブレイク: 打ち方を選んで手球を置き(ブレイク前は手球を動かせる)、1番の正面を BREAK キューで。
func plan_break(p: Dictionary) -> ShotData:
	var human_pos: Variant = _match.last_human_break_position
	last_break_pattern = choose_break_pattern(break_zone(human_pos) if human_pos != null else -1)
	var pos: Vector2 = break_position(last_break_pattern)
	if _game.ball_in_hand and not _game.move_cue_ball(pos):
		# 置けない(ほかの球と重なるなど)ときは、ヘッドスポットのまま
		last_break_pattern = 0
	var data: ShotData = ShotData.new()
	var cue: BallState = _physics.get_ball(0)
	var one: BallState = _physics.get_ball(1)
	var target: Vector2 = one.position if one != null and not one.is_pocketed else TableGeometry.get_foot_spot()
	data.aim_direction = (target - cue.position).normalized()
	data.power = float(p["break_power"])
	data.spin_y = float(BREAK_PATTERNS[last_break_pattern]["spin_y"])
	data.cue_kind = CueType.Kind.BREAK
	return data


## 照準と強さに誤差を足したショット(元は変えない)。
func with_error(planned: ShotData, p: Dictionary) -> ShotData:
	var data: ShotData = ShotData.new()
	data.aim_direction = planned.aim_direction.rotated(deg_to_rad(rng.randfn(0.0, float(p["aim_sd"]))))
	var limit: float = CueType.default_power_limit(planned.cue_kind)
	# 強めにぶれるのは普通のショットだけ(ジャンプは跳ぶ高さ、ブレイクは上限で決まっているため)
	var bias: float = float(p.get("power_bias", 0.0)) if planned.cue_kind == CueType.Kind.PLAY else 0.0
	data.power = clampf(planned.power * (1.0 + bias + rng.randfn(0.0, float(p["power_sd"]))), 0.05, limit)
	data.spin_x = planned.spin_x
	data.spin_y = planned.spin_y
	data.cue_elevation = planned.cue_elevation
	data.cue_kind = planned.cue_kind
	return data


## 候補が1つも無いとき: 狙う球へまっすぐ。
func _fallback_shot() -> ShotData:
	var data: ShotData = ShotData.new()
	var cue: BallState = _physics.get_ball(0)
	var target: BallState = NineBallRules.get_lowest_target(_game.ball_states)
	var to: Vector2 = (target.position if target != null else TableGeometry.get_foot_spot()) - cue.position
	data.aim_direction = to.normalized() if to.length() > 0.001 else Vector2.RIGHT
	data.power = 0.8
	data.cue_kind = CueType.Kind.PLAY
	return data


## 手球を動かせるときの置き場所: 狙う球をポケットへまっすぐ(または少し角度を付けて)入れられる、
## ほどよい距離の位置。置ける位置(GameManager.is_valid_cue_position)だけ。見つからなければ null。
func choose_cue_position(balls: Array[BallState]) -> Variant:
	var target: BallState = NineBallRules.get_lowest_target(balls)
	if target == null:
		return null
	var r: float = TableGeometry.BALL_RADIUS
	var best_pos: Variant = null
	var best_q: float = -1.0
	for i in range(_planner.pocket_count()):
		var mouth: Vector2 = _planner.pocket_mouth(i)
		var away: Vector2 = (target.position - mouth).normalized()
		var ghost: Vector2 = target.position + away * r * 2.0
		for dist in [5.0, 8.0, 12.0]:
			for off_deg in [0.0, -14.0, 14.0]:
				var pos: Vector2 = ghost + away.rotated(deg_to_rad(off_deg)) * r * float(dist)
				if not _game.is_valid_cue_position(pos):
					continue
				var shot: Dictionary = _planner.pot_geometry_for(balls, pos, target, i)
				if shot.is_empty():
					continue
				# まっすぐより少し角度があるほうが次の位置を作りやすいが、ここでは入れやすさを優先する
				var q: float = float(shot["quality"]) - absf(float(off_deg)) * 0.004
				if q > best_q:
					best_q = q
					best_pos = pos
	return best_pos
