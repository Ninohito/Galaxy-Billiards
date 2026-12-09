class_name AiShotPlanner
extends RefCounted
## AI の打ち方を決める(考える部分だけ。打つのは UI → Shot Controller)。
## 盤面を写した見えない物理世界(BilliardPhysicsWorld を別に1つ)で候補のショットを実際に打ってみて、結果に点を付けて選ぶ。
## 本番の物理・ルールには触れない(写した球だけを動かす)。ファウルの判定は Rule Manager と同じ考え(最初に当てた球・手球が落ちたか)で数える。
##
## 候補(狙う球 = 盤上の最小番号の的球):
##  1) 入れる: ポケットごとにゴーストボールで口の中央を狙う(途中が塞がれている・カット 80° 以上は外す)。
##     まず「届くだけの強さ・撞点の中心」で各ポケットを試し、入ったポケットだけ強さと撞点の縦を変えて次の位置まで比べる。
##     手球から的球までの間が塞がれているポケットは、ジャンプ(JUMP キューを立てる)で試す(強さの段階による)。
##     跳ぶ軌道を式で求め、手前の球の上を越えて的球より手前に着く強さと角度だけを試す。
##     それでも次の位置が悪い(入る候補の次の狙いやすさが RICH_QUALITY 未満)か、1つも入らなければ、
##     さらに豊かなショットを試す(第3段階: 残りのポケット・細かい強さ・撞点の縦と横の組み合わせ。強さの段階による)。
##  2) 守る(入る候補が無いとき・強さの段階による): 狙う球の正面・薄め・クッションに1回当てる狙い。
##     それでもファウルしか無ければ、全周32方向に向きを変えて探す(クッションを経て当たる狙いを拾う)。
##  3) 確かめ(強さの段階による): 点の高い候補をいくつか、照準を左右に少しずらして打ち直し、点を平均する
##     (少しずれただけで外れる・ファウルになる狙いを避けるため)。
## 点: ファウル -100(9番も落ちたらさらに -30)、9番を正しく落とせば 1000、的球を落とせば 100 + 次の位置の良さ、
##   落とさずファウルもしなければ「相手が狙いにくいほど」高い点(守り)。
## advance(予算) を何度も呼んで少しずつ進める(1フレームに使う時間を抑えるため。ブラウザの GDScript は遅い)。

## 1回のシミュレーションで進める最大の時間(秒)。止まらないときはここで打ち切る(その時点の位置で評価する)。
const MAX_SIM_SECONDS: float = 10.0
## 1回の advance の中で、時間を確かめる間隔(固定刻みの数)。
const STEPS_PER_CHECK: int = 8
## 入れる候補にするカットの上限(度)。
const MAX_CUT_DEG: float = 80.0
## ジャンプのショットの点から引く分(普通のショットと同じくらいなら普通のほうを選ぶ)。
const JUMP_PENALTY: float = 10.0
## 強さの範囲(PLAY キュー)。
const MIN_POWER: float = 0.25
const MAX_POWER: float = 1.25
## 第3段階(豊かなショット)を試すかの目安: 入る候補のうち最良の次の狙いやすさ(0〜1)がこれ未満なら試す。
const RICH_QUALITY: float = 0.5
## 第3段階で強さ・撞点を変えるポケットの数の上限。
const RICH_MAX_POCKETS: int = 2

var params: Dictionary = {}
var target_id: int = -1

var _world: BilliardPhysicsWorld
var _rng: RandomNumberGenerator
var _base: Array[BallState] = []
var _pockets: Array[PocketShape] = []
## 試す候補(先頭から順に)。各項目 {"data": ShotData, "kind": "pot" / "safety", "pocket": int}。
var _queue: Array[Dictionary] = []
## 試した結果。各項目は候補に "score" などを足したもの。
var _results: Array[Dictionary] = []
## 第2段階(入ったポケットの強さ・撞点の変化)を作ったか。
var _refined: bool = false
## 第3段階(豊かなショット)を作ったか。
var _rich_added: bool = false
## 直前に点を付けたショットの、次の狙いやすさ(_score が入れる)。
var _last_quality: float = 0.0
var _safeties_added: bool = false
var _checks_added: bool = false
var _rescue_added: bool = false
## 全周に探すときの向きの数。
const RESCUE_DIRECTIONS: int = 32
## シミュレーション中の候補と状態。
var _current: Dictionary = {}
var _sim_balls: Array[BallState] = []
var _sim_steps: int = 0
var _first_contact: int = -1
var _pocketed: Array[int] = []
var _done: bool = true


func _init(world: BilliardPhysicsWorld, rng: RandomNumberGenerator) -> void:
	_world = world
	_rng = rng
	_pockets = RailGeometry.build_pockets()
	_world.set_process(false)
	_world.balls_collided.connect(_on_collided)
	_world.ball_pocketed.connect(_on_pocketed)


## 考え始める。balls: 今の盤面(写して使う。元は変えない)、p: 強さの段階ごとの値(AiPlayer.PARAMS)。
func start(balls: Array[BallState], p: Dictionary) -> void:
	params = p
	_base.clear()
	for state in balls:
		var copy: BallState = BallState.new(state.ball_id, state.position, state.radius, state.mass)
		copy.is_pocketed = state.is_pocketed
		_base.append(copy)
	target_id = NineBallRules.get_lowest_target_id(_base)
	_queue.clear()
	_results.clear()
	_current = {}
	_refined = false
	_rich_added = false
	_safeties_added = false
	_checks_added = false
	_rescue_added = false
	_done = false
	if target_id < 0 or _cue() == null:
		_done = true
		return
	_queue.append_array(_pot_candidates())
	if _queue.is_empty() or bool(params["always_safety"]):
		_add_safeties()


func is_done() -> bool:
	return _done


## budget_usec(マイクロ秒)だけ考えを進める。終わったら true。
func advance(budget_usec: int) -> bool:
	var start_time: int = Time.get_ticks_usec()
	while not _done and Time.get_ticks_usec() - start_time < budget_usec:
		if _current.is_empty():
			if _queue.is_empty():
				_next_stage()
				continue
			_begin_sim(_queue.pop_front())
		var max_steps: int = roundi(MAX_SIM_SECONDS / BilliardPhysicsWorld.FIXED_DT)
		for _i in range(STEPS_PER_CHECK):
			if not _world.is_any_moving() or _sim_steps >= max_steps:
				_finish_sim()
				break
			_world.step(BilliardPhysicsWorld.FIXED_DT)
			_sim_steps += 1
	return _done


## 時間が無くなってきた: まだ試していない候補を捨て、確かめ(照準をずらした打ち直し)へ進む。何度呼んでもよい。
func wrap_up() -> void:
	if _done or _checks_added:
		return
	_queue.clear()
	_refined = true
	_rich_added = true
	_safeties_added = true
	_rescue_added = true


## いちばん点の高いショット(照準の誤差は入れていない)。候補が無ければ null。
func best() -> ShotData:
	var top: Dictionary = _best_result()
	return null if top.is_empty() else top["data"]


## いちばん点の高い候補の結果(テスト・表示用)。
func best_result() -> Dictionary:
	return _best_result()


## 試した候補の数(確かめの打ち直しを含む)。
func result_count() -> int:
	var n: int = _results.size()
	for r in _results:
		n += (r.get("checks", []) as Array).size()
	return n


func _best_result() -> Dictionary:
	var top: Dictionary = {}
	for r in _results:
		if top.is_empty() or effective_score(r) > effective_score(top):
			top = r
	return top


## 候補の点。照準をずらして確かめた分があれば平均する。
static func effective_score(r: Dictionary) -> float:
	var checks: Array = r.get("checks", [])
	var total: float = float(r["score"])
	for c in checks:
		total += float(c)
	return total / float(1 + checks.size())


func _next_stage() -> void:
	if not _refined:
		_refined = true
		_queue.append_array(_refine_candidates())
		if not _queue.is_empty():
			return
	if not _rich_added:
		_rich_added = true
		if _needs_rich():
			_queue.append_array(_rich_candidates())
			if not _queue.is_empty():
				return
	var top: Dictionary = _best_result()
	if not _safeties_added and (top.is_empty() or float(top["score"]) < 100.0):
		_add_safeties()
		if not _queue.is_empty():
			return
	top = _best_result()
	if not _rescue_added and (top.is_empty() or not bool(top["legal"])):
		_rescue_added = true
		var cue: BallState = _cue()
		var to_obj: Vector2 = _ball(target_id).position - cue.position
		for i in range(RESCUE_DIRECTIONS):
			var aim: Vector2 = to_obj.normalized().rotated(TAU * (float(i) + 0.5) / float(RESCUE_DIRECTIONS))
			_queue.append(_candidate(aim, 0.9, 0.0, "safety", -1))
		return
	if not _checks_added:
		_checks_added = true
		_queue.append_array(_check_candidates())
		if not _queue.is_empty():
			return
	_done = true


## 確かめの候補: 点の高い順に params["robust_checks"] 個、照準を ±params["robust_deg"] 度ずらして。
func _check_candidates() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var count: int = int(params["robust_checks"])
	if count <= 0:
		return out
	var order: Array[int] = []
	for i in range(_results.size()):
		order.append(i)
	order.sort_custom(func(a: int, b: int) -> bool: return float(_results[a]["score"]) > float(_results[b]["score"]))
	var offset: float = deg_to_rad(float(params["robust_deg"]))
	for i in order.slice(0, count):
		var r: Dictionary = _results[i]
		r["checks"] = []
		var d: ShotData = r["data"]
		for sign in [-1.0, 1.0]:
			var c: Dictionary = _candidate(d.aim_direction.rotated(offset * sign), d.power, d.spin_y, "check", int(r["pocket"]),
					d.cue_kind, d.cue_elevation, d.spin_x)
			c["parent"] = i
			out.append(c)
	return out


# --- 候補 ---------------------------------------------------------------------------------------

## 入れる候補(第1段階): 狙えるポケットを狙いやすい順に params["pockets"] 個、届くだけの強さ・撞点の中心で。
func _pot_candidates() -> Array[Dictionary]:
	var cue: BallState = _cue()
	var obj: BallState = _ball(target_id)
	var options: Array[Dictionary] = []
	var blocked: Array[Dictionary] = []
	for i in range(_pockets.size()):
		var shot: Dictionary = pot_geometry(cue.position, obj, i)
		if not shot.is_empty():
			options.append(shot)
			continue
		shot = pot_geometry(cue.position, obj, i, true)
		if not shot.is_empty():
			blocked.append(shot)
	options.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["quality"]) > float(b["quality"]))
	var out: Array[Dictionary] = []
	for shot in options.slice(0, int(params["pockets"])):
		var power: float = clampf(float(shot["power"]), MIN_POWER, MAX_POWER)
		out.append(_candidate(shot["aim"], power, 0.0, "pot", int(shot["pocket"])))
	# 手前が塞がれているポケットはジャンプで(狙いやすい順に params["jump_pockets"] 個)
	blocked.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["quality"]) > float(b["quality"]))
	for shot in blocked.slice(0, int(params.get("jump_pockets", 0))):
		out.append_array(_jump_candidates(cue.position, shot["ghost"], [0, obj.ball_id], "pot", int(shot["pocket"])))
	return out


## 第2段階: 第1段階で入ったポケットについて、強さと撞点の縦を変える(次の位置を比べるため)。
func _refine_candidates() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var multipliers: Array = params["power_scales"]
	var spins: Array = params["spins"]
	if multipliers.is_empty() and spins.is_empty():
		return out
	var made: Array[Dictionary] = []
	var missed_short: Array[Dictionary] = []
	for r in _results:
		if r["kind"] != "pot":
			continue
		if bool(r["legal"]) and (r["pocketed"] as Array).has(target_id):
			made.append(r)
		elif bool(r["legal"]):
			missed_short.append(r)
	# 1つも入らなかったときは、強めにもう一度(届かなかった分)
	if made.is_empty():
		for r in missed_short:
			var d: ShotData = r["data"]
			if d.cue_kind == CueType.Kind.PLAY and d.power < MAX_POWER:
				out.append(_candidate(d.aim_direction, minf(d.power * 1.4, MAX_POWER), 0.0, "pot", int(r["pocket"])))
		return out
	made.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["score"]) > float(b["score"]))
	for r in made.slice(0, int(params["refine_pockets"])):
		var d: ShotData = r["data"]
		if d.cue_kind != CueType.Kind.PLAY:
			continue  # ジャンプは強さ・角度を第1段階で選んである
		for m in [1.0] + multipliers:
			for s in spins:
				if is_equal_approx(float(m), 1.0) and is_zero_approx(float(s)):
					continue  # 第1段階で試した
				var power: float = clampf(d.power * float(m), MIN_POWER, MAX_POWER)
				out.append(_candidate(d.aim_direction, power, float(s), "pot", int(r["pocket"])))
	return out


## 入る候補のうち、狙う球を落とせた最良の結果(無ければ空)。
func _best_made() -> Dictionary:
	var top: Dictionary = {}
	for r in _results:
		if r["kind"] == "pot" and bool(r["legal"]) and (r["pocketed"] as Array).has(target_id):
			if top.is_empty() or float(r["score"]) > float(top["score"]):
				top = r
	return top


## 第3段階が要るか: 入る候補が無い、または入っても次の位置が悪い(9番を落とせるなら要らない)。
func _needs_rich() -> bool:
	if (params.get("rich_spins_y", []) as Array).is_empty():
		return false
	var made: Dictionary = _best_made()
	if made.is_empty():
		return true
	if (made["pocketed"] as Array).has(NineBallRules.NINE_BALL_ID):
		return false
	return float(made.get("quality", 0.0)) < RICH_QUALITY


## 第3段階(豊かなショット): 入ったポケット(無ければ狙えるポケット全部)について、細かい強さと、
## 撞点の縦・横の組み合わせを試す。横回転はスクワートで狙いがずれるが、見えない物理で実際に打つのでそのまま評価される。
func _rich_candidates() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var scales: Array = params.get("rich_power_scales", [1.0])
	var spins_y: Array = params.get("rich_spins_y", [0.0])
	var spins_x: Array = params.get("rich_spins_x", [0.0])
	var bases: Array[Dictionary] = []  # {"aim", "power", "pocket"}
	var made_pockets: Array[int] = []
	for r in _results:
		var d: ShotData = r["data"]
		if r["kind"] == "pot" and bool(r["legal"]) and (r["pocketed"] as Array).has(target_id) \
				and d.cue_kind == CueType.Kind.PLAY and not made_pockets.has(int(r["pocket"])):
			made_pockets.append(int(r["pocket"]))
			bases.append({"aim": d.aim_direction, "power": d.power, "pocket": int(r["pocket"])})
	if bases.is_empty():
		# 1つも入らなかった: 第1段階で試していないポケットも含め、狙えるポケットをすべて
		var cue: BallState = _cue()
		var obj: BallState = _ball(target_id)
		for i in range(_pockets.size()):
			var shot: Dictionary = pot_geometry(cue.position, obj, i)
			if not shot.is_empty():
				bases.append({"aim": shot["aim"], "power": clampf(float(shot["power"]), MIN_POWER, MAX_POWER), "pocket": i})
	bases = bases.slice(0, RICH_MAX_POCKETS)
	for b in bases:
		for m in scales:
			for sy in spins_y:
				for sx in spins_x:
					var power: float = clampf(float(b["power"]) * float(m), MIN_POWER, MAX_POWER)
					out.append(_candidate(b["aim"], power, float(sy), "pot", int(b["pocket"]),
							CueType.Kind.PLAY, 0.0, float(sx)))
	return out


## 守りの候補: 狙う球の正面・左右に薄め・クッションに1回当てて狙う球へ。
func _add_safeties() -> void:
	_safeties_added = true
	var cue: BallState = _cue()
	var obj: BallState = _ball(target_id)
	var r: float = TableGeometry.BALL_RADIUS
	var to_obj: Vector2 = obj.position - cue.position
	var dist: float = to_obj.length()
	if dist < 0.001:
		return
	var powers: Array = params["safety_powers"]
	# 正面と薄め(当たる位置を横にずらす)
	for offset in [0.0, -1.2, 1.2]:
		var point: Vector2 = obj.position + to_obj.orthogonal().normalized() * r * float(offset)
		for p in powers:
			_queue.append(_candidate((point - cue.position).normalized(), float(p), 0.0, "safety", -1))
	# クッションに1回(4つのクッションに映した狙う球を狙う)
	var size: Vector2 = TableGeometry.PLAYFIELD_SIZE
	var mirrors: Array[Vector2] = [
		Vector2(2.0 * r - obj.position.x, obj.position.y),
		Vector2(2.0 * (size.x - r) - obj.position.x, obj.position.y),
		Vector2(obj.position.x, 2.0 * r - obj.position.y),
		Vector2(obj.position.x, 2.0 * (size.y - r) - obj.position.y),
	]
	for m in mirrors:
		var aim: Vector2 = (m - cue.position).normalized()
		_queue.append(_candidate(aim, float(powers[powers.size() - 1]), 0.0, "safety", -1))
	# 狙う球へまっすぐの道が塞がれていれば、跳んで正面に当てる
	if _path_blocked(cue.position, obj.position, [0, obj.ball_id]):
		var contact: Vector2 = obj.position - to_obj / dist * r * 2.0
		_queue.append_array(_jump_candidates(cue.position, contact, [0, obj.ball_id], "safety", -1))


func _candidate(aim: Vector2, power: float, spin_y: float, kind: String, pocket: int,
		cue_kind: CueType.Kind = CueType.Kind.PLAY, elevation: float = 0.0, spin_x: float = 0.0) -> Dictionary:
	var data: ShotData = ShotData.new()
	data.aim_direction = aim.normalized()
	data.power = power
	# 撞点は円の内側だけ(SPIN の図・プレイヤーの入力と同じ。外なら縁へ寄せる)
	var tip: Vector2 = Vector2(spin_x, spin_y).limit_length(1.0)
	data.spin_x = tip.x
	data.spin_y = tip.y
	data.cue_kind = cue_kind
	data.cue_elevation = elevation
	return {"data": data, "kind": kind, "pocket": pocket}


## ジャンプの候補: 手球の位置から target_point(ゴーストボールなど)へ跳ぶ。間の球 ignore 以外の上を越え、
## target_point の手前(半径分)までに着く強さと角度だけを、着く位置の近い順に params["jump_tries"] 個まで。
func _jump_candidates(cue_pos: Vector2, target_point: Vector2, ignore: Array, kind: String, pocket: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var tries: int = int(params.get("jump_tries", 0))
	if tries <= 0:
		return out
	var r: float = TableGeometry.BALL_RADIUS
	var seg: Vector2 = target_point - cue_pos
	var dist: float = seg.length()
	if dist < r * 4.0:
		return out
	var dir: Vector2 = seg / dist
	# 道の上にある球までの距離
	var blockers: Array[float] = []
	for state in _base:
		if state.is_pocketed or ignore.has(state.ball_id):
			continue
		var along: float = (state.position - cue_pos).dot(dir)
		if along <= 0.0 or along >= dist:
			continue
		if absf((state.position - cue_pos).cross(dir)) < r * 2.0:
			blockers.append(along)
	if blockers.is_empty():
		return out
	var lift: float = CueType.jump_lift(CueType.Kind.JUMP)
	var g: float = BilliardPhysicsWorld.GRAVITY
	var options: Array[Dictionary] = []
	for angle in params["jump_angles"]:
		var theta: float = deg_to_rad(float(angle))
		for power in params["jump_powers"]:
			var speed: float = ShotController.shot_speed(float(power), CueType.Kind.JUMP)
			var vxy: float = speed * cos(theta)
			var vz: float = speed * sin(theta) * lift
			var t_air: float = 2.0 * vz / g
			var land: float = vxy * t_air
			if land > dist - r:
				continue  # 的球の上まで跳んでしまう
			var clears: bool = true
			for d in blockers:
				# 手前の球の位置で、球の下が手前の球の上より上にあるか(少しの余裕を持たせる。球の端の幅も見る)
				for x in [d - r, d, d + r]:
					var t: float = x / vxy
					var h: float = vz * t - 0.5 * g * t * t
					if t <= 0.0 or t >= t_air or h < r * 2.1:
						clears = false
			if clears:
				options.append({"angle": float(angle), "power": float(power), "land": land})
	options.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["land"]) < float(b["land"]))
	for o in options.slice(0, tries):
		out.append(_candidate(dir, o["power"], 0.0, kind, pocket, CueType.Kind.JUMP, o["angle"]))
	return out


## 手球の位置 cue_pos から、的球 obj をポケット pocket_index へ入れる狙い。狙えないなら空。
## 返り値 {"aim", "ghost", "cut"(度), "power"(届く目安), "quality"(0〜1、狙いやすさ), "pocket"}。
## ignore_cue_path: 手球から的球までの間に球があっても狙いとして返す(ジャンプで越えるため)。
func pot_geometry(cue_pos: Vector2, obj: BallState, pocket_index: int, ignore_cue_path: bool = false) -> Dictionary:
	var r: float = TableGeometry.BALL_RADIUS
	var mouth: Vector2 = _pockets[pocket_index].mouth_center
	var to_pocket: Vector2 = mouth - obj.position
	var obj_dist: float = to_pocket.length()
	if obj_dist < 0.001:
		return {}
	var dir: Vector2 = to_pocket / obj_dist
	# 口へ向かう向きが、ポケットの奥の向きと逆(台の外から入る)なら狙えない
	if dir.dot(_pockets[pocket_index].outward) <= 0.1:
		return {}
	var ghost: Vector2 = obj.position - dir * r * 2.0
	var approach: Vector2 = ghost - cue_pos
	var cue_dist: float = approach.length()
	if cue_dist < r * 0.5 or approach.dot(dir) <= 0.0:
		return {}
	var cut: float = rad_to_deg(absf(approach.angle_to(dir)))
	if cut >= MAX_CUT_DEG:
		return {}
	var cue_blocked: bool = _path_blocked(cue_pos, ghost, [0, obj.ball_id])
	if (cue_blocked and not ignore_cue_path) or _path_blocked(obj.position, mouth, [0, obj.ball_id]):
		return {}
	if ignore_cue_path and not cue_blocked:
		return {}  # 塞がれていないなら普通に狙う
	var length: float = TableGeometry.PLAYFIELD_SIZE.x
	var quality: float = pow(cos(deg_to_rad(cut)), 2.0) / (1.0 + (cue_dist + obj_dist * 1.5) / length)
	return {
		"aim": approach / cue_dist,
		"ghost": ghost,
		"cut": cut,
		"power": _power_to_reach(cue_dist, obj_dist, cut),
		"quality": quality,
		"pocket": pocket_index,
	}


## 手球が cue_dist 進んで的球に当たり、的球が obj_dist 先のポケットまで届く強さの目安(少し余裕を持たせる)。
static func _power_to_reach(cue_dist: float, obj_dist: float, cut_deg: float) -> float:
	var r: float = TableGeometry.BALL_RADIUS
	var rolling: float = FrictionModel.ROLLING_DECELERATION
	# 的球: 当たった直後は滑って速さの約2/7を失い、その後転がって止まる
	var roll_speed: float = sqrt(2.0 * rolling * (obj_dist + r * 4.0))
	var obj_speed: float = roll_speed * 7.0 / 5.0
	var cue_at_contact: float = obj_speed / maxf(cos(deg_to_rad(cut_deg)), 0.25)
	# 手球: 滑りと転がりの間くらいの減速で cue_dist 進む
	var start_speed: float = sqrt(cue_at_contact * cue_at_contact + 2.0 * rolling * 1.6 * cue_dist)
	return power_for_speed(start_speed * 1.1)


## 初速 speed(px/s、PLAY)になる強さ(ShotController.power_to_speed の逆)。
static func power_for_speed(speed: float) -> float:
	if speed <= ShotController.SPEED_AT_100:
		return clampf(inverse_lerp(ShotController.MIN_SPEED, ShotController.SPEED_AT_100, speed), 0.0, 1.0)
	return 1.0 + inverse_lerp(ShotController.SPEED_AT_100, ShotController.SPEED_AT_MAX, speed) * (ShotData.MAX_POWER - 1.0)


# --- シミュレーション ---------------------------------------------------------------------------

func _begin_sim(candidate: Dictionary) -> void:
	_current = candidate
	_sim_balls.clear()
	for state in _base:
		var copy: BallState = BallState.new(state.ball_id, state.position, state.radius, state.mass)
		copy.is_pocketed = state.is_pocketed
		_sim_balls.append(copy)
	_world.setup(_sim_balls)
	_sim_steps = 0
	_first_contact = -1
	_pocketed.clear()
	var data: ShotData = candidate["data"]
	var shot: Dictionary = ShotController.shot_state(data.aim_direction, data.power, data.spin_x, data.spin_y,
			data.cue_elevation, data.cue_kind)
	_world.set_ball_velocity(0, shot["velocity"], shot["spin"], shot["side_spin"], shot["vertical_velocity"])


func _finish_sim() -> void:
	var r: Dictionary = _current.duplicate()
	var cue_down: bool = _pocketed.has(0)
	var objects: Array[int] = []
	for id in _pocketed:
		if id != 0:
			objects.append(id)
	var legal: bool = _first_contact == target_id and not cue_down
	r["first_contact"] = _first_contact
	r["pocketed"] = objects
	r["cue_pocketed"] = cue_down
	r["legal"] = legal
	_last_quality = 0.0
	r["score"] = _score(legal, objects)
	r["quality"] = _last_quality
	# ジャンプは同じくらいなら普通のショットを選ぶ(難しいので)
	if (r["data"] as ShotData).cue_kind == CueType.Kind.JUMP and legal:
		r["score"] = float(r["score"]) - JUMP_PENALTY
	if r["kind"] == "check":
		(_results[int(r["parent"])]["checks"] as Array).append(r["score"])
	else:
		_results.append(r)
	_current = {}


func _on_collided(a: int, b: int) -> void:
	if _first_contact != -1:
		return
	if a == 0 and b >= 1:
		_first_contact = b
	elif b == 0 and a >= 1:
		_first_contact = a


func _on_pocketed(id: int) -> void:
	if not _pocketed.has(id):
		_pocketed.append(id)


## シミュレーションが終わった盤面(_sim_balls)の点。
func _score(legal: bool, objects: Array[int]) -> float:
	if not legal:
		return -130.0 if objects.has(NineBallRules.NINE_BALL_ID) else -100.0
	if objects.has(NineBallRules.NINE_BALL_ID):
		return 1000.0
	var cue: BallState = null
	for state in _sim_balls:
		if state.ball_id == 0:
			cue = state
	var quality: float = best_shot_quality(cue.position, _sim_balls)
	_last_quality = quality
	if not objects.is_empty():
		return 100.0 + float(params["position_weight"]) * 50.0 * quality
	# 入らなかった: 次は相手がこの位置から打つ。狙いにくいほど良い
	return float(params["safety_weight"]) * 30.0 * (1.0 - quality)


## 盤面 balls で pot_geometry を求める(手球の置き場所を選ぶとき)。
func pot_geometry_for(balls: Array[BallState], cue_pos: Vector2, obj: BallState, pocket_index: int) -> Dictionary:
	var saved: Array[BallState] = _base
	_base = balls
	var shot: Dictionary = pot_geometry(cue_pos, obj, pocket_index)
	_base = saved
	return shot


func pocket_count() -> int:
	return _pockets.size()


func pocket_mouth(index: int) -> Vector2:
	return _pockets[index].mouth_center


## 手球の位置 cue_pos から、balls の最小番号の的球を入れる狙いの良さ(0〜1。いちばん良いポケット)。
## 的球が残っていなければ 1。
func best_shot_quality(cue_pos: Vector2, balls: Array[BallState]) -> float:
	var saved: Array[BallState] = _base
	_base = balls
	var next_id: int = NineBallRules.get_lowest_target_id(balls)
	var best_q: float = 0.0
	if next_id < 0:
		best_q = 1.0
	else:
		var obj: BallState = _ball(next_id)
		for i in range(_pockets.size()):
			var shot: Dictionary = pot_geometry(cue_pos, obj, i)
			if not shot.is_empty():
				best_q = maxf(best_q, float(shot["quality"]))
	_base = saved
	return clampf(best_q * 1.6, 0.0, 1.0)


# --- 盤面の補助 ---------------------------------------------------------------------------------

func _cue() -> BallState:
	return _ball(0)


func _ball(id: int) -> BallState:
	for state in _base:
		if state.ball_id == id and not state.is_pocketed:
			return state
	return null


## a から b へ球が転がるとき、ignore 以外の盤上の球に当たるか(球の直径の幅で見る)。
func _path_blocked(a: Vector2, b: Vector2, ignore: Array) -> bool:
	var seg: Vector2 = b - a
	var len_sq: float = seg.length_squared()
	var min_dist: float = TableGeometry.BALL_RADIUS * 2.0
	for state in _base:
		if state.is_pocketed or ignore.has(state.ball_id):
			continue
		var t: float = 0.0 if len_sq < 0.001 else clampf((state.position - a).dot(seg) / len_sq, 0.0, 1.0)
		if (a + seg * t).distance_to(state.position) < min_dist:
			return true
	return false
