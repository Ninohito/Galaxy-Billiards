class_name MatchReview
extends Node
## AI 対戦のラックの振り返り(ユーザー指示: ラックの決着後に、改善の余地のあるショットを3つまで選んで見せる)。
## 対戦中のショットを記録し(打つ前の盤面・ShotData・結果・軌跡)、プレイヤーのショットを1本ずつ分析する:
##   実際に打ったショットと、AI(HARD の考え方)が同じ盤面で選ぶ最良のショットを、見えない物理世界で打って点を比べる。
##   点の差(gap)が大きいほど改善の余地がある。点の付け方は AiShotPlanner と同じ(ファウル -100、入れば 100 + 次の位置、
##   入らなければ守りの良さ)。
## 分析は対戦の途中から少しずつ進める(AI が考えている間は休む)。振り返りの画面を開いている間は急ぐ(rush)。
## 盤面・ルール・物理は変えない(記録と、写した球での計算だけ)。ブレイクのショットは分析しない。
## 別の打ち方(②): AI が試した候補の中から、考え方(Pattern)ごとに当てはまる最良のものを、改善の種類に合う順に
##   MAX_OPTIONS 本まで選び(choose_options)、それぞれと実際のショットをもう一度打って軌跡と当たった位置を求める。

signal analysis_progressed

## 改善の余地の種類(振り返りの画面の題に使う)。
enum Kind {
	FOUL,        ## ファウルした(正しく当てるショットがあった)
	MISSED_POT,  ## 入らなかった(入れるショットがあった)
	POSITION,    ## 入ったが、次の位置が悪かった
	SAFETY,      ## 入らなかった(どちらも入らないが、もっと良い守りがあった)
}

## 別の打ち方の考え方(ユーザー指示のビリヤード・パターン)。
enum Pattern {
	CHANCE,   ## チャンスから逆算: 入れて、次がいちばん狙いやすい位置へ
	TROUBLE,  ## トラブル・スキャン: 入れにくいので、相手が狙いにくい守り
	ROOM,     ## ゆとりのあるポジショニング: 照準が少しずれても入り、次も悪くない(確かめの最悪の点が高い)
	CONTACT,  ## 接点のイメージング: 撞点は中心のまま、当てる位置(ゴーストボール)だけで入れる・当てる
	NINETY,   ## 90度ベースのライン: 撞点の縦を中心付近にして、手球を的球の進む向きの約90度へ出す
	SIMPLE,   ## 自分にできそうな動き: 強さ控えめ・回転少なめのやさしいショット
}
## 改善の種類ごとに、どの考え方を先に見せるか(足りなければ残りの考え方から)。
const PATTERN_ORDER: Dictionary = {
	Kind.FOUL: [Pattern.CONTACT, Pattern.SIMPLE, Pattern.TROUBLE],
	Kind.MISSED_POT: [Pattern.CONTACT, Pattern.ROOM, Pattern.CHANCE],
	Kind.POSITION: [Pattern.CHANCE, Pattern.NINETY, Pattern.ROOM],
	Kind.SAFETY: [Pattern.TROUBLE, Pattern.SIMPLE, Pattern.CONTACT],
}
## 1本のショットに見せる別の打ち方の数。
const MAX_OPTIONS: int = 3
## 別の打ち方は、実際のショットよりこれだけ点が高いものだけ。
const OPTION_MIN_GAIN: float = 5.0
## 90度ベース・やさしいショットとみなす撞点の縦の幅(効きは2乗なので 0.35 で約0.12)。
const STUN_TIP: float = 0.35
## やさしいショットの強さの上限。
const SIMPLE_POWER: float = 0.8
## 別の打ち方どうしがこれより近ければ同じショットとみなす(照準の差・強さの差・撞点の差)。見せる打ち方を散らすため。
const SIMILAR_AIM_DEG: float = 3.0
const SIMILAR_POWER: float = 0.2
const SIMILAR_TIP: float = 0.3
## 軌跡を求めるシミュレーションの最長(秒)。
const SIM_SECONDS: float = 12.0

## 選ぶショットの数。
const MAX_PICKS: int = 3
## この点差以上なら改善の余地があるとみなす(暫定)。次の位置だけの差は最大50点なので、位置は大きく悪いときだけ選ぶ。
const MIN_GAP: float = 30.0
## 1フレームに分析に使う時間(マイクロ秒)。対戦中 / 振り返りを急ぐとき。
const BUDGET_USEC: int = 4000
const RUSH_BUDGET_USEC: int = 20000
## 軌跡の点を足す間隔(RefrainManager と同じ)。
const TRAIL_MIN_STEP: float = 1.0 * TableGeometry.WORLD_SCALE

## このラックのショット(古い順。AI のショットも入る)。各項目は _on_pre_shot を参照。
var shots: Array[Dictionary] = []
## 振り返りの画面を開いている間など、分析を急ぐ。
var rush: bool = false

var _planner: AiShotPlanner
var _world: BilliardPhysicsWorld
## 分析を待っているショットの番号(shots の添字)。
var _queue: Array[int] = []
## 分析中: {"index": int, "phase": 0 = 実際のショット / 1 = 最良のショット}。
var _job: Dictionary = {}
var _pending: Dictionary = {}
var _trails: Dictionary = {}
var _recording: bool = false
## 軌跡を求めるシミュレーション中(_world の衝突の通知を受けるか)と、最初に手球が当たった位置・球。
var _simulating: bool = false
var _sim_cue: BallState = null
var _sim_contact: Variant = null
var _sim_contact_ball: int = -1

@onready var _game: GameManager = $"../GameManager"
@onready var _physics: BilliardPhysicsWorld = $"../PhysicsWorld"
@onready var _match: MatchManager = $"../MatchManager"
@onready var _ai: AiPlayer = $"../AiPlayer"
@onready var _refrain: RefrainManager = $"../RefrainManager"


func _ready() -> void:
	# 振り返りの画面(ゲームを一時停止する)を開いている間も分析を進める
	process_mode = Node.PROCESS_MODE_ALWAYS
	_world = BilliardPhysicsWorld.new()
	_world.name = "ReviewWorld"
	add_child(_world)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 7
	_planner = AiShotPlanner.new(_world, rng)
	_world.balls_collided.connect(_on_sim_collided)
	_game.pre_shot.connect(_on_pre_shot)
	_game.shot_evaluated.connect(_on_shot_evaluated)
	_game.balls_reset.connect(clear)
	_match.mode_changed.connect(func(_m: MatchManager.Mode) -> void: clear())
	_physics.stepped.connect(_record_step)


## 記録と分析を捨てる(ラックを組んだとき・対戦を始めたとき)。
func clear() -> void:
	shots.clear()
	_queue.clear()
	_job = {}
	_pending = {}
	_trails = {}
	_recording = false
	rush = false


## 記録しているか(AI 対戦の本番のショットだけ)。
func _records() -> bool:
	return _match.is_match() and not _refrain.mode_active


func _on_pre_shot(snapshot: Dictionary, data: ShotData) -> void:
	_pending = {}
	_recording = false
	if not _records() or _match.rack_over:
		return
	_pending = {
		"number": shots.size() + 1,
		"human": _match.current == MatchManager.HUMAN,
		"break": bool(snapshot["break_pending"]),
		"snapshot": snapshot,
		"data": data,
		"fouls": [],
		"pocketed": [],
		"trails": {},
		"analysis": {},
	}
	_trails = {}
	for state in _physics.balls:
		if not state.is_pocketed:
			_trails[state.ball_id] = {"points": PackedVector2Array([state.position]), "pocketed": false}
	_recording = true


func _on_shot_evaluated(fouls: Array[NineBallRules.FoulReason]) -> void:
	_recording = false
	if _pending.is_empty():
		return
	_pending["fouls"] = fouls.duplicate()
	_pending["pocketed"] = _game.last_pocketed_ids().duplicate()
	_pending["trails"] = _trails
	# 止まった後の盤面(振り返りの TRY の REFRAIN で、右矢印で進む先)
	_pending["result"] = _game.capture_snapshot()
	shots.append(_pending)
	if bool(_pending["human"]) and not bool(_pending["break"]):
		_queue.append(shots.size() - 1)
	_pending = {}
	_trails = {}


func _record_step() -> void:
	if _recording:
		append_trails(_trails, _physics.balls)


func _process(_delta: float) -> void:
	if _job.is_empty() and _queue.is_empty():
		return
	# 対戦中は AI が考えている間は休む(AI の考える時間を削らないため)
	if not rush and _ai.phase == AiPlayer.Phase.THINKING:
		return
	advance(RUSH_BUDGET_USEC if rush else BUDGET_USEC)


## budget_usec だけ分析を進める。全部終わったら true。
func advance(budget_usec: int) -> bool:
	var start_time: int = Time.get_ticks_usec()
	while Time.get_ticks_usec() - start_time < budget_usec:
		if _job.is_empty():
			if _queue.is_empty():
				return true
			_start_job(_queue.pop_front(), 0)
		var left: int = budget_usec - (Time.get_ticks_usec() - start_time)
		if int(_job["phase"]) == 2:
			_run_next_sim()
			continue
		if not _planner.advance(maxi(left, 500)):
			continue
		_finish_phase()
	return is_done()


## 分析が全部終わったか。
func is_done() -> bool:
	return _job.is_empty() and _queue.is_empty()


## 分析するショットの数と、終わった数(画面の「分析中」の表示用)。
func progress() -> Vector2i:
	var total: int = 0
	var done: int = 0
	for shot in shots:
		if bool(shot["human"]) and not bool(shot["break"]):
			total += 1
			if not (shot["analysis"] as Dictionary).is_empty():
				done += 1
	return Vector2i(done, total)


func _start_job(index: int, phase: int) -> void:
	_job = {"index": index, "phase": phase}
	var shot: Dictionary = shots[index]
	var balls: Array[BallState] = balls_from_snapshot(shot["snapshot"])
	var p: Dictionary = (AiPlayer.PARAMS[AiPlayer.Level.HARD] as Dictionary).duplicate(true)
	if phase == 0:
		_planner.start_single(balls, p, shot["data"])
	else:
		_planner.start(balls, p)


func _finish_phase() -> void:
	var index: int = int(_job["index"])
	var shot: Dictionary = shots[index]
	if int(_job["phase"]) == 0:
		var actual: Dictionary = _planner.best_result()
		_start_job(index, 1)
		_job["actual"] = actual
		return
	var actual_result: Dictionary = _job["actual"]
	var best: Dictionary = _planner.best_result()
	var analysis: Dictionary = analyze(actual_result, best)
	var actual_score: float = float(actual_result.get("score", -1000.0))
	analysis["options"] = choose_options(int(analysis["kind"]), _planner.results(), actual_score)
	# 次は、実際のショット(-1)と別の打ち方を1本ずつ打ち直して軌跡を求める
	var sims: Array[int] = [-1]
	for i in range((analysis["options"] as Array).size()):
		sims.append(i)
	_job = {"index": index, "phase": 2, "analysis": analysis, "sims": sims}


## 軌跡のシミュレーションを1本進める。全部終われば分析を確定する。
func _run_next_sim() -> void:
	var shot: Dictionary = shots[int(_job["index"])]
	var analysis: Dictionary = _job["analysis"]
	var sims: Array[int] = _job["sims"]
	if sims.is_empty():
		shot["analysis"] = analysis
		_job = {}
		analysis_progressed.emit()
		return
	var which: int = sims.pop_front()
	if which < 0:
		var actual_sim: Dictionary = simulate(shot["snapshot"], shot["data"])
		analysis["actual_contact"] = actual_sim["contact"]
		analysis["actual_contact_ball"] = actual_sim["contact_ball"]
	else:
		var option: Dictionary = (analysis["options"] as Array)[which]
		var sim: Dictionary = simulate(shot["snapshot"], option["data"])
		option["trails"] = sim["trails"]
		option["contact"] = sim["contact"]
		option["contact_ball"] = sim["contact_ball"]


## 盤面 snapshot から data のショットを打ち、球ごとの軌跡と、手球が最初に球に当たった位置(無ければ null)を返す。
## {"trails": {id: {"points", "pocketed"}}, "contact": Variant, "contact_ball": int}。
func simulate(snapshot: Dictionary, data: ShotData) -> Dictionary:
	var balls: Array[BallState] = balls_from_snapshot(snapshot)
	_world.setup(balls)
	var trails: Dictionary = {}
	_sim_cue = null
	for state in balls:
		if not state.is_pocketed:
			trails[state.ball_id] = {"points": PackedVector2Array([state.position]), "pocketed": false}
		if state.ball_id == 0:
			_sim_cue = state
	var shot: Dictionary = ShotController.shot_state(data.aim_direction, data.power, data.spin_x, data.spin_y,
			data.cue_elevation, data.cue_kind)
	_world.set_ball_velocity(0, shot["velocity"], shot["spin"], shot["side_spin"], shot["vertical_velocity"])
	_sim_contact = null
	_sim_contact_ball = -1
	_simulating = true
	var steps: int = 0
	var max_steps: int = roundi(SIM_SECONDS / BilliardPhysicsWorld.FIXED_DT)
	while _world.is_any_moving() and steps < max_steps:
		_world.step(BilliardPhysicsWorld.FIXED_DT)
		steps += 1
		append_trails(trails, balls)
	_simulating = false
	return {"trails": trails, "contact": _sim_contact, "contact_ball": _sim_contact_ball}


func _on_sim_collided(a: int, b: int) -> void:
	if not _simulating or _sim_contact != null or _sim_cue == null:
		return
	if a == 0 and b >= 1:
		_sim_contact_ball = b
	elif b == 0 and a >= 1:
		_sim_contact_ball = a
	else:
		return
	_sim_contact = _sim_cue.position


## 軌跡 trails に、今の球の位置を足す(TRAIL_MIN_STEP 以上動いたとき・落ちたとき)。
static func append_trails(trails: Dictionary, balls: Array[BallState]) -> void:
	for state in balls:
		var trail: Dictionary = trails.get(state.ball_id, {})
		if trail.is_empty() or trail["pocketed"]:
			continue
		var points: PackedVector2Array = trail["points"]
		if state.is_pocketed:
			trail["pocketed"] = true
			points.append(state.position)
		elif state.position.distance_to(points[points.size() - 1]) >= TRAIL_MIN_STEP:
			points.append(state.position)
		trail["points"] = points


## AI が試した候補 results から、別の打ち方を MAX_OPTIONS 本まで選ぶ(改善の種類 kind に合う考え方の順)。
## 正しく当たり(確かめでファウルにならない)、実際のショットの点 actual_score より高いものだけ。似たショットは1本だけ。
## 各項目 {"pattern": Pattern, "data": ShotData, "result": Dictionary}。
static func choose_options(kind: int, results: Array[Dictionary], actual_score: float) -> Array[Dictionary]:
	var pool: Array[Dictionary] = []
	for r in results:
		if AiShotPlanner.touch_rank(r) >= 1 and AiShotPlanner.effective_score(r) >= actual_score + OPTION_MIN_GAIN:
			pool.append(r)
	var order: Array = (PATTERN_ORDER.get(kind, []) as Array).duplicate()
	for pattern in Pattern.values():
		if not order.has(pattern):
			order.append(pattern)
	var picked: Array[Dictionary] = []
	for pattern in order:
		if picked.size() >= MAX_OPTIONS:
			break
		var r: Dictionary = _best_for(int(pattern), pool, picked)
		if not r.is_empty():
			picked.append({"pattern": int(pattern), "data": r["data"], "result": r})
	return picked


static func _best_for(pattern: int, pool: Array[Dictionary], picked: Array[Dictionary]) -> Dictionary:
	var best: Dictionary = {}
	var best_value: float = -INF
	for r in pool:
		if _similar_to_any(r, picked):
			continue
		var d: ShotData = r["data"]
		var pot: bool = is_pot(r)
		var plain: bool = d.cue_kind == CueType.Kind.PLAY and is_zero_approx(d.cue_elevation)
		var score: float = AiShotPlanner.effective_score(r)
		var value: float = score
		match pattern:
			Pattern.CHANCE:
				if not pot:
					continue
			Pattern.ROOM:
				if not pot or AiShotPlanner.touch_rank(r) < 2:
					continue
				value = worst_score(r)
			Pattern.CONTACT:
				if not plain or absf(d.spin_x) > 0.05 or absf(d.spin_y) > 0.05:
					continue
			Pattern.NINETY:
				if not pot or not plain or absf(d.spin_x) > 0.1 or absf(d.spin_y) > STUN_TIP:
					continue
			Pattern.TROUBLE:
				if pot:
					continue
			Pattern.SIMPLE:
				if not plain or d.power > SIMPLE_POWER or absf(d.spin_x) > 0.1 or absf(d.spin_y) > 0.5:
					continue
				value = float(AiShotPlanner.touch_rank(r)) * 1000.0 + score
		if value > best_value:
			best_value = value
			best = r
	return best


## 的球が正しく落ちたか(点で判定。AiShotPlanner と同じ)。
static func is_pot(r: Dictionary) -> bool:
	return bool(r["legal"]) and AiShotPlanner.effective_score(r) >= AiShotPlanner.POT_SCORE_LIMIT


## 確かめ(照準をずらした打ち直し)を含めた最悪の点。
static func worst_score(r: Dictionary) -> float:
	var worst: float = float(r["score"])
	for c in r.get("checks", []):
		worst = minf(worst, float(c))
	return worst


static func _similar_to_any(r: Dictionary, picked: Array[Dictionary]) -> bool:
	var d: ShotData = r["data"]
	for p in picked:
		var o: ShotData = p["data"]
		if is_same(o, d):
			return true
		if o.cue_kind == d.cue_kind and absf(rad_to_deg(o.aim_direction.angle_to(d.aim_direction))) < SIMILAR_AIM_DEG \
				and absf(o.power - d.power) < SIMILAR_POWER \
				and Vector2(o.spin_x - d.spin_x, o.spin_y - d.spin_y).length() < SIMILAR_TIP:
			return true
	return false


## 実際のショットの結果 actual と最良のショットの結果 best(AiShotPlanner の結果)から、点の差と種類を求める。
## {"actual": Dictionary, "best": Dictionary, "gap": float, "kind": Kind}。比べられなければ gap は 0。
static func analyze(actual: Dictionary, best: Dictionary) -> Dictionary:
	var out: Dictionary = {"actual": actual, "best": best, "gap": 0.0, "kind": Kind.SAFETY}
	if actual.is_empty() or best.is_empty():
		return out
	var actual_score: float = float(actual["score"])
	var best_score: float = AiShotPlanner.effective_score(best)
	out["gap"] = best_score - actual_score
	var actual_pot: bool = actual_score >= AiShotPlanner.POT_SCORE_LIMIT
	var best_pot: bool = best_score >= AiShotPlanner.POT_SCORE_LIMIT
	if not bool(actual["legal"]):
		out["kind"] = Kind.FOUL
	elif actual_pot:
		out["kind"] = Kind.POSITION
	elif best_pot:
		out["kind"] = Kind.MISSED_POT
	else:
		out["kind"] = Kind.SAFETY
	return out


## 改善の余地の大きいショット(MAX_PICKS 本まで、点差の大きい順に選び、ラックの中の順に並べた shots の項目)。
func picks() -> Array[Dictionary]:
	var candidates: Array[Dictionary] = []
	for shot in shots:
		var a: Dictionary = shot["analysis"]
		if not a.is_empty() and float(a["gap"]) >= MIN_GAP:
			candidates.append(shot)
	candidates.sort_custom(func(x: Dictionary, y: Dictionary) -> bool:
		return float(x["analysis"]["gap"]) > float(y["analysis"]["gap"]))
	var out: Array[Dictionary] = candidates.slice(0, MAX_PICKS)
	out.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return int(x["number"]) < int(y["number"]))
	return out


## プレイヤーのショットのうち、何本目か(1から。ブレイクを含む)。
func human_shot_number(shot: Dictionary) -> int:
	var n: int = 0
	for s in shots:
		if bool(s["human"]):
			n += 1
		if is_same(s, shot):
			return n
	return n


## 記録した盤面(GameManager.capture_snapshot)から、計算用の球を作る。
static func balls_from_snapshot(snapshot: Dictionary) -> Array[BallState]:
	var balls: Array[BallState] = []
	for entry in snapshot["balls"]:
		var state: BallState = BallState.new(int(entry["id"]), entry["position"])
		state.is_pocketed = bool(entry["pocketed"])
		balls.append(state)
	return balls
