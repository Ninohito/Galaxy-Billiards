class_name AiShotPlanner
extends RefCounted
## AI の打ち方を決める(考える部分だけ。打つのは UI → Shot Controller)。
## 盤面を写した見えない物理世界(BilliardPhysicsWorld を別に1つ)で候補のショットを実際に打ってみて、結果に点を付けて選ぶ。
## 本番の物理・ルールには触れない(写した球だけを動かす)。ファウルの判定は Rule Manager と同じ考え(最初に当てた球・手球が落ちたか)で数える。
##
## 考える順番(ユーザー指示: 考える時間を減らしつつ、ファウルをなるべく避け、やさしいショットを確実に入れる)。狙う球 = 盤上の最小番号の的球。
##  1) やさしい順に入れてみる(EASY_POT): 途中が塞がれていないポケットを、ゴーストボールの幾何(カットの角度・距離)で
##     やさしい順に並べ、届く強さ・撞点の中心で1本ずつ打ってみる。入ったらすぐ照準を左右にずらして2本打ち直す(確かめ)。
##     ずらしても入れば「確実に入る」とみなし、残りのポケットは試さずに次へ(早く終わる)。
##  2) 次の位置(POSITION): 確実に入るポケットだけで、撞点の縦と強さを変えて次の狙いやすさを比べる。
##  3) 豊かなショット(RICH): それでも次の位置が悪い(狙いやすさ RICH_QUALITY 未満)ときだけ、撞点の縦横と強さの組み合わせを試す。
##  4) 当てる(TOUCH): 確実に入るポケットが無いときだけ。狙う球の正面・薄め・クッションに1回、手前が塞がれていれば
##     ジャンプ(正面に当てる・ポケットを狙う)、届かなかったポケットは強めにもう一度。
##  5) 全周(RESCUE): それでも正しく当たるショットが無ければ、全周32方向。
##  6) 確かめ(VERIFY): 選ぶ候補がまだ確かめていなければ確かめ、ずらすとファウルになるなら次の候補を確かめる
##     (params["robust_checks"] 回まで)。
## 選び方(タッチ優先): 確かめてもファウルにならない > 確かめていない正しいショット > ファウル、の段階で分け、
##   同じ段階の中で「選ぶ点」(choice_score)の高いものを選ぶ。確かめのずらし幅は照準の誤差の2倍か robust_deg の大きいほう。
## 選ぶ点(ユーザー指示: お手本になるよう、極端に難しいショットを避け、ジャンプを多用しない。クッション越しに当てるのを増やす):
##   点から難しさを引いたもの。ジャンプは JUMP_CHOICE_PENALTY を引き(9番を落として勝つときは除く)、ほかに正しく当たる
##   ショットがあればまず選ばない。極端に薄いカット(THIN_CUT_START_DEG より薄い)と、撞点の端(横・縦)も少し引く。
##   点そのもの(ファウルかどうかの判定・振り返りの点の差)は変えない。
## 点: ファウル -100(9番も落ちたらさらに -30)、9番を正しく落とせば 1000、的球を落とせば 100 + 次の位置の良さ、
##   落とさずファウルもしなければ「相手が狙いにくいほど」高い点(守り)。確かめは点を平均する。
## advance(予算) を何度も呼んで少しずつ進める(1フレームに使う時間を抑えるため。ブラウザの GDScript は遅い)。

## 1回のシミュレーションで進める最大の時間(秒)。止まらないときはここで打ち切る(その時点の位置で評価する)。
const MAX_SIM_SECONDS: float = 10.0
## 1回の advance の中で、時間を確かめる間隔(固定刻みの数)。
const STEPS_PER_CHECK: int = 8
## 入れる候補にするカットの上限(度)。
const MAX_CUT_DEG: float = 80.0
## ジャンプのショットの点から引く分(普通のショットと同じくらいなら普通のほうを選ぶ)。
const JUMP_PENALTY: float = 10.0
## 選ぶとき、ジャンプからさらに引く分(入れるジャンプ(100〜150点)でも、クッション越しや薄めに当てる守り(0〜30点)を選ぶ)。
const JUMP_CHOICE_PENALTY: float = 150.0
## 選ぶとき、これより薄いカット(度)で入れるショットから引く(THIN_CUT_MAX_DEG で THIN_CUT_PENALTY)。
const THIN_CUT_START_DEG: float = 60.0
const THIN_CUT_MAX_DEG: float = 80.0
const THIN_CUT_PENALTY: float = 40.0
## 選ぶとき、撞点の端(横 |x| がこれ以上・縦 |y| がこれ以上)を使うショットから引く分。
const EDGE_SPIN_X: float = 0.55
const EDGE_SPIN_Y: float = 0.8
const EDGE_SPIN_PENALTY: float = 8.0
## 手前が塞がれているとき、クッションに1回当てる候補の当て先のずらし(球の半径に対する割合)。
const KICK_OFFSETS: Array[float] = [-0.4, 0.0, 0.4]
## 強さの範囲(PLAY キュー)。
const MIN_POWER: float = 0.25
const MAX_POWER: float = 1.25
## 点がこれ以下ならファウル(ファウルは -100 / -130、正しいショットは 0 以上、ジャンプでも -10)。
const FOUL_SCORE_LIMIT: float = -50.0
## 点がこれ以上なら的球が落ちた(落とすと 100 以上、落とさない守りは 30 以下)。
const POT_SCORE_LIMIT: float = 90.0
## 豊かなショットを試すかの目安: 入るショットの次の狙いやすさ(0〜1)がこれ未満なら試す。
const RICH_QUALITY: float = 0.5
## 豊かなショットで強さ・撞点を変えるポケットの数の上限。
const RICH_MAX_POCKETS: int = 2
## 全周に探すときの向きの数。
const RESCUE_DIRECTIONS: int = 32
## 狙う球がポケットへ入る速さ(px/s)が params["pocket_speed_min"] より遅い「やっと届く」入り方の減点。
## 入っても POT_SCORE_LIMIT 未満になるので、確実に入るとは見なさない(照準や強さが少しずれると口の手前で止まるため。ユーザー指示)。
const SLOW_POT_PENALTY: float = 61.0
## やさしい順に入れている間に「やっと届く」入り方だったとき、強さをこの倍率にしてすぐ打ち直す。
const SLOW_POT_BOOST: float = 1.3

enum Stage { EASY_POT, POSITION, RICH, TOUCH, RESCUE, VERIFY }

var params: Dictionary = {}
var target_id: int = -1
## 今の段階(テスト・表示用)。
var stage: Stage = Stage.EASY_POT

var _world: BilliardPhysicsWorld
var _rng: RandomNumberGenerator
var _base: Array[BallState] = []
var _pockets: Array[PocketShape] = []
## 試す候補(先頭から順に)。各項目 {"data": ShotData, "kind": "pot" / "safety" / "check", "pocket": int}。
var _queue: Array[Dictionary] = []
## 試した結果。各項目は候補に "score" などを足したもの。確かめた分は "checks"(点の配列)。
var _results: Array[Dictionary] = []
## 確実に入る(確かめても入った)最良の結果の番号。無ければ -1。
var _secured: int = -1
## VERIFY で確かめた回数。
var _verifications: int = 0
## 確実に入るポケットが無かったので、当てる候補も試すか。
var _need_touch: bool = false
## 直前に点を付けたショットの、次の狙いやすさ(_score が入れる)。
var _last_quality: float = 0.0
## シミュレーション中の候補と状態。
var _current: Dictionary = {}
var _sim_balls: Array[BallState] = []
var _sim_steps: int = 0
var _first_contact: int = -1
## 最初に球へ当たる前に、手球がクッションに当たった回数(クッション越しに当てたか)。
var _rails_before_contact: int = 0
var _pocketed: Array[int] = []
## シミュレーション中に、球がポケットへ入ったときの速さ(id -> px/s)。
var _entry_speed: Dictionary = {}
var _done: bool = true
## start_single で、渡したショットを1本だけ打って点を付ける(振り返りで、プレイヤーのショットの点を求める)。
var _single: bool = false

func _init(world: BilliardPhysicsWorld, rng: RandomNumberGenerator) -> void:
	_world = world
	_rng = rng
	_pockets = RailGeometry.build_pockets()
	_world.set_process(false)
	_world.balls_collided.connect(_on_collided)
	_world.ball_pocketed.connect(_on_pocketed)
	_world.pocket_entered.connect(_on_pocket_entered)
	_world.cushion_hit.connect(_on_cushion_hit)


## 考え始める。balls: 今の盤面(写して使う。元は変えない)、p: 強さの段階ごとの値(AiPlayer.PARAMS)。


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
	_secured = -1
	_verifications = 0
	_need_touch = false
	_single = false
	_done = false
	stage = Stage.EASY_POT
	if target_id < 0 or _cue() == null:
		_done = true
		return
	_queue.append_array(_easy_pot_candidates())


## data のショットだけを盤面 balls で打ってみて、ほかの候補と同じ点を付ける(best_result で受け取る)。
## 振り返り(MatchReview)で、プレイヤーが実際に打ったショットと AI の考える最良のショットを比べるため。
func start_single(balls: Array[BallState], p: Dictionary, data: ShotData) -> void:
	start(balls, p)
	_queue.clear()
	_single = true
	if not _done:
		_queue.append({"data": data, "kind": "actual", "pocket": -1})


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


## これから試す見込みの本数(端末の速さから考える時間を見積もるため)。豊かなショット・当てる候補は要るときだけなので少なめに数える。
func estimate_remaining() -> int:
	if _done:
		return 0
	var n: int = _queue.size() + (0 if _current.is_empty() else 1)
	if stage == Stage.EASY_POT:
		n += _refine_count() + _rich_count() / 2
	elif stage == Stage.POSITION:
		n += _rich_count() / 2
	if stage != Stage.VERIFY:
		n += check_estimate()
	return n


## 確かめ(照準をずらした打ち直し)の本数の見込み(多くは1〜2回で決まる)。
func check_estimate() -> int:
	return 0 if int(params.get("robust_checks", 0)) <= 0 else 4


func _refine_count() -> int:
	return (1 + (params["power_scales"] as Array).size()) * maxi((params["spins"] as Array).size(), 1) - 1


func _rich_count() -> int:
	return mini(RICH_MAX_POCKETS, 1) * (params.get("rich_power_scales", []) as Array).size() \
			* (params.get("rich_spins_y", []) as Array).size() * maxi((params.get("rich_spins_x", []) as Array).size(), 1)


## 時間が無くなってきた: まだ試していない候補を捨てて確かめへ進む(正しく当たるショットがまだ無ければ当てる候補へ)。何度呼んでもよい。
func wrap_up() -> void:
	if _done or stage == Stage.VERIFY:
		return
	if _has_legal() or stage == Stage.TOUCH or stage == Stage.RESCUE:
		if stage == Stage.TOUCH and not _has_legal():
			return  # 当てる候補を試し終えるまで待つ(ファウルを選ばないように)
		_queue = _queue.filter(func(c: Dictionary) -> bool: return c["kind"] == "check")
		stage = Stage.VERIFY
		return
	_queue.clear()
	stage = Stage.TOUCH
	_queue.append_array(_touch_candidates())


func best() -> ShotData:
	var top: Dictionary = _best_result()
	return null if top.is_empty() else top["data"]


## いちばん点の高い候補の結果(テスト・表示用)。
func best_result() -> Dictionary:
	return _best_result()


## 試した候補の結果すべて(振り返りで別の打ち方を選ぶため。変えないこと)。
func results() -> Array[Dictionary]:
	return _results


## 試した候補の数(確かめの打ち直しを含む)。
func result_count() -> int:
	var n: int = _results.size()
	for r in _results:
		n += (r.get("checks", []) as Array).size()
	return n


func _best_result() -> Dictionary:
	var top: Dictionary = {}
	for r in _results:
		if top.is_empty():
			top = r
			continue
		var rank: int = touch_rank(r)
		var top_rank: int = touch_rank(top)
		if rank > top_rank or (rank == top_rank and choice_score(r) > choice_score(top)):
			top = r
	return top


## 選ぶ点: 点(確かめの平均)から難しさを引いたもの(上の説明)。
func choice_score(r: Dictionary) -> float:
	return effective_score(r) - difficulty(r)


## ショットの難しさ(選ぶ点から引く分)。
func difficulty(r: Dictionary) -> float:
	var d: ShotData = r["data"]
	var pocketed: Array = r.get("pocketed", [])
	var penalty: float = 0.0
	if d.cue_kind == CueType.Kind.JUMP and not pocketed.has(NineBallRules.NINE_BALL_ID):
		penalty += JUMP_CHOICE_PENALTY
	if absf(d.spin_x) >= EDGE_SPIN_X or absf(d.spin_y) >= EDGE_SPIN_Y:
		penalty += EDGE_SPIN_PENALTY
	var pocket: int = int(r.get("pocket", -1))
	var obj: BallState = _ball(target_id)
	if pocket >= 0 and pocket < _pockets.size() and obj != null and pocketed.has(target_id):
		var to_pocket: Vector2 = pocket_mouth(pocket) - obj.position
		var cut: float = rad_to_deg(absf(d.aim_direction.angle_to(to_pocket)))
		penalty += THIN_CUT_PENALTY * clampf(inverse_lerp(THIN_CUT_START_DEG, THIN_CUT_MAX_DEG, cut), 0.0, 1.0)
	return penalty


## タッチ優先の段階: 2 = 確かめでずらしても正しく当たった、1 = 正しく当たった(確かめていない)、0 = それ以外。
static func touch_rank(r: Dictionary) -> int:
	if not bool(r["legal"]):
		return 0
	var checks: Array = r.get("checks", [])
	if checks.is_empty():
		return 1
	for c in checks:
		if float(c) <= FOUL_SCORE_LIMIT:
			return 0
	return 2


## 候補の点。照準をずらして確かめた分があれば平均する。
static func effective_score(r: Dictionary) -> float:
	var checks: Array = r.get("checks", [])
	var total: float = float(r["score"])
	for c in checks:
		total += float(c)
	return total / float(1 + checks.size())


func _next_stage() -> void:
	if _single:
		_done = true
		return
	match stage:
		Stage.EASY_POT:
			if _secured < 0:
				# 確実に入るポケットは無いが、ずらしてもファウルにならず片側では入る「ほぼ入る」ポケットがあれば、
				# それで次の位置も比べる(その後、当てる候補も試す)
				_need_touch = true
				_secured = _probable_pot()
			if _secured >= 0:
				stage = Stage.POSITION
				_queue.append_array(_refine_candidates())
			else:
				stage = Stage.TOUCH
				_queue.append_array(_touch_candidates())
		Stage.POSITION:
			if _needs_rich():
				stage = Stage.RICH
				_queue.append_array(_rich_candidates())
			else:
				_after_position()
		Stage.RICH:
			_after_position()
		Stage.TOUCH:
			# ジャンプでしか当たらないなら、クッション2回などもう少し探す(ジャンプは最後の手)
			if _has_legal(false):
				stage = Stage.VERIFY
			else:
				stage = Stage.RESCUE
				_queue.append_array(_rescue_candidates())
		Stage.RESCUE:
			stage = Stage.VERIFY
		Stage.VERIFY:
			var next: int = _next_to_verify()
			if next >= 0 and _verifications < int(params.get("robust_checks", 0)):
				_verifications += 1
				_queue.append_array(_checks_for(next))
			else:
				_done = true


## 全周(正しく当たるショットがまだ無いとき): クッション1回の当て先を左右にずらしたもの、クッション2回、
## ジャンプの全部の組み合わせ(浮いたまま当てるものも)、最後に全周 RESCUE_DIRECTIONS 方向。
func _rescue_candidates() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var cue: BallState = _cue()
	var obj: BallState = _ball(target_id)
	var r: float = TableGeometry.BALL_RADIUS
	var size: Vector2 = TableGeometry.PLAYFIELD_SIZE
	var to_obj: Vector2 = obj.position - cue.position
	if to_obj.length() < 0.001:
		return out
	var side: Vector2 = to_obj.orthogonal().normalized()
	var xs: Array[float] = [2.0 * r - obj.position.x, 2.0 * (size.x - r) - obj.position.x]
	var ys: Array[float] = [2.0 * r - obj.position.y, 2.0 * (size.y - r) - obj.position.y]
	var mirrors: Array[Vector2] = [Vector2(xs[0], obj.position.y), Vector2(xs[1], obj.position.y),
			Vector2(obj.position.x, ys[0]), Vector2(obj.position.x, ys[1])]
	for m in mirrors:
		for offset in [-0.7, -0.35, 0.35, 0.7]:
			for power in [0.7, 1.0]:
				out.append(_candidate((m + side * r * float(offset) - cue.position).normalized(), float(power), 0.0, "safety", -1))
	for x in xs:
		for y in ys:
			for offset in [-0.5, 0.0, 0.5]:
				out.append(_candidate((Vector2(x, y) + side * r * float(offset) - cue.position).normalized(), 1.1, 0.0, "safety", -1))
	var contact: Vector2 = obj.position - to_obj.normalized() * r * 2.0
	out.append_array(_jump_candidates(cue.position, contact, [0, obj.ball_id], "safety", -1, 99))
	for i in range(RESCUE_DIRECTIONS):
		var aim: Vector2 = to_obj.normalized().rotated(TAU * (float(i) + 0.5) / float(RESCUE_DIRECTIONS))
		out.append(_candidate(aim, 0.9, 0.0, "safety", -1))
	return out


## 次の位置・豊かなショットの後: 確実に入るポケットでなければ当てる候補も試す。
func _after_position() -> void:
	if _need_touch:
		stage = Stage.TOUCH
		_queue.append_array(_touch_candidates())
	else:
		stage = Stage.VERIFY


## ほぼ入るポケット: 入って、確かめでファウルにならず、片側以上で入った結果のうち点の最も高いもの。無ければ -1。
func _probable_pot() -> int:
	var best_index: int = -1
	for i in range(_results.size()):
		var r: Dictionary = _results[i]
		if r["kind"] != "pot" or touch_rank(r) != 2 or not (r["pocketed"] as Array).has(target_id):
			continue
		var any_pot: bool = false
		for c in r["checks"]:
			any_pot = any_pot or float(c) >= POT_SCORE_LIMIT
		if any_pot and (best_index < 0 or effective_score(r) > effective_score(_results[best_index])):
			best_index = i
	return best_index


## 次に確かめる候補: 確かめていない正しいショットのうち、確かめ済みでファウルにならない最良のものより点が高い、
## 点の最も高いもの。無ければ -1(確かめ済みの最良を選んでよい)。
func _next_to_verify() -> int:
	var verified_best: float = -INF
	for r in _results:
		if touch_rank(r) == 2:
			verified_best = maxf(verified_best, choice_score(r))
	var best_index: int = -1
	for i in range(_results.size()):
		var r: Dictionary = _results[i]
		if touch_rank(r) != 1 or choice_score(r) <= verified_best:
			continue
		if best_index < 0 or choice_score(r) > choice_score(_results[best_index]):
			best_index = i
	return best_index


func _has_legal(count_jumps: bool = true) -> bool:
	for r in _results:
		if bool(r["legal"]) and (count_jumps or (r["data"] as ShotData).cue_kind != CueType.Kind.JUMP):
			return true
	return false


## 結果 index を確かめる2本(照準を左右に、照準の誤差の2倍か robust_deg の大きいほうだけずらす)。
func _checks_for(index: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if index < 0 or int(params.get("robust_checks", 0)) <= 0:
		return out
	var r: Dictionary = _results[index]
	if r.has("checks"):
		return out
	r["checks"] = []
	var d: ShotData = r["data"]
	var offset: float = deg_to_rad(maxf(float(params["robust_deg"]), 2.0 * float(params["aim_sd"])))
	for sign in [-1.0, 1.0]:
		var c: Dictionary = _candidate(d.aim_direction.rotated(offset * sign), d.power, d.spin_y, "check", int(r["pocket"]),
				d.cue_kind, d.cue_elevation, d.spin_x)
		c["parent"] = index
		out.append(c)
	return out


## 確かめが2本そろった: やさしい順に入れている間なら、ずらしても入ったか見て、入れば確実に入るとして残りのポケットを捨てる。
func _on_checked(index: int) -> void:
	var r: Dictionary = _results[index]
	if stage != Stage.EASY_POT or r["kind"] != "pot" or touch_rank(r) != 2:
		return
	for c in r["checks"]:
		if float(c) < POT_SCORE_LIMIT:
			return
	_secure(index)


func _secure(index: int) -> void:
	if _secured < 0 or effective_score(_results[index]) > effective_score(_results[_secured]):
		_secured = index
	# 確実に入るポケットが見つかったので、ほかのポケットは試さない
	_queue = _queue.filter(func(c: Dictionary) -> bool: return c["kind"] == "check")


# --- 候補 ---------------------------------------------------------------------------------------

## やさしい順に入れてみる候補: 途中が塞がれていないポケットを狙いやすい順に params["pockets"] 個、届くだけの強さ・撞点の中心で。
func _easy_pot_candidates() -> Array[Dictionary]:
	var cue: BallState = _cue()
	var obj: BallState = _ball(target_id)
	var options: Array[Dictionary] = []
	for i in range(_pockets.size()):
		var shot: Dictionary = pot_geometry(cue.position, obj, i)
		if not shot.is_empty():
			options.append(shot)
	options.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["quality"]) > float(b["quality"]))
	var out: Array[Dictionary] = []
	for shot in options.slice(0, int(params["pockets"])):
		var power: float = clampf(float(shot["power"]), MIN_POWER, MAX_POWER)
		out.append(_candidate(shot["aim"], power, 0.0, "pot", int(shot["pocket"])))
	return out


## 次の位置: 確実に入るポケットで、強さと撞点の縦を変える。
func _refine_candidates() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if _secured < 0:
		return out
	var r: Dictionary = _results[_secured]
	var d: ShotData = r["data"]
	if d.cue_kind != CueType.Kind.PLAY:
		return out
	for m in [1.0] + (params["power_scales"] as Array):
		for s in params["spins"]:
			if is_equal_approx(float(m), 1.0) and is_zero_approx(float(s)):
				continue  # 試した
			var power: float = clampf(d.power * float(m), MIN_POWER, MAX_POWER)
			out.append(_candidate(d.aim_direction, power, float(s), "pot", int(r["pocket"])))
	return out


## 当てる候補(確実に入るポケットが無いとき): 正面・薄め・クッション1回・ジャンプと、
## 手前が塞がれたポケットのジャンプ、届かなかったポケットを強めにもう一度。
func _touch_candidates() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	out.append_array(_safety_candidates())
	for r in _results:
		var d: ShotData = r["data"]
		if r["kind"] == "pot" and bool(r["legal"]) and ((r["pocketed"] as Array).is_empty() or bool(r.get("slow_pot", false))) \
				and d.cue_kind == CueType.Kind.PLAY and d.power < MAX_POWER and is_zero_approx(d.spin_y):
			out.append(_candidate(d.aim_direction, minf(d.power * 1.4, MAX_POWER), 0.0, "pot", int(r["pocket"])))
	# どのポケットも1本目では入らなかった: 狙いやすいポケット(最大 RICH_MAX_POCKETS)で強さと撞点の縦を変えてみる(横は使わない)
	if _best_made().is_empty():
		out.append_array(_rich_candidates(false))
	var cue: BallState = _cue()
	var obj: BallState = _ball(target_id)
	var blocked: Array[Dictionary] = []
	for i in range(_pockets.size()):
		var shot: Dictionary = pot_geometry(cue.position, obj, i, true)
		if not shot.is_empty():
			blocked.append(shot)
	blocked.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["quality"]) > float(b["quality"]))
	for shot in blocked.slice(0, int(params.get("jump_pockets", 0))):
		out.append_array(_jump_candidates(cue.position, shot["ghost"], [0, obj.ball_id], "pot", int(shot["pocket"])))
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
func _rich_candidates(with_side: bool = true) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var scales: Array = params.get("rich_power_scales", [1.0])
	var spins_y: Array = params.get("rich_spins_y", [0.0])
	var spins_x: Array = params.get("rich_spins_x", [0.0]) if with_side else [0.0]
	if spins_y.is_empty():
		return out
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


## 守り(当てる)の候補: 狙う球の正面・左右に薄め・クッションに1回当てて狙う球へ。道が塞がれていればジャンプで正面に。
func _safety_candidates() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var cue: BallState = _cue()
	var obj: BallState = _ball(target_id)
	var r: float = TableGeometry.BALL_RADIUS
	var to_obj: Vector2 = obj.position - cue.position
	var dist: float = to_obj.length()
	if dist < 0.001:
		return out
	var powers: Array = params["safety_powers"]
	# 正面と薄め(当たる位置を横にずらす)
	for offset in [0.0, -1.2, 1.2]:
		var point: Vector2 = obj.position + to_obj.orthogonal().normalized() * r * float(offset)
		for p in powers:
			out.append(_candidate((point - cue.position).normalized(), float(p), 0.0, "safety", -1))
	# クッションに1回(4つのクッションに映した狙う球を狙う)。まっすぐの道が塞がれていれば、当て先を左右にずらしたもの
	# と弱めも試す(クッションの摩擦で跳ね返りが少し狭まるので、映した位置そのままでは外れることがある。ユーザー指示:
	# 塞がれたときはジャンプよりクッション越しに当てる)
	var blocked: bool = _path_blocked(cue.position, obj.position, [0, obj.ball_id])
	var size: Vector2 = TableGeometry.PLAYFIELD_SIZE
	var mirrors: Array[Vector2] = [
		Vector2(2.0 * r - obj.position.x, obj.position.y),
		Vector2(2.0 * (size.x - r) - obj.position.x, obj.position.y),
		Vector2(obj.position.x, 2.0 * r - obj.position.y),
		Vector2(obj.position.x, 2.0 * (size.y - r) - obj.position.y),
	]
	var kick_offsets: Array[float] = [0.0]
	if blocked:
		kick_offsets = KICK_OFFSETS
	var kick_powers: Array = powers if blocked else [powers[powers.size() - 1]]
	for m in mirrors:
		var side: Vector2 = (m - cue.position).orthogonal().normalized()
		for offset in kick_offsets:
			var aim: Vector2 = (m + side * r * offset - cue.position).normalized()
			for p in kick_powers:
				out.append(_candidate(aim, float(p), 0.0, "safety", -1))
	# 狙う球へまっすぐの道が塞がれていれば、跳んで正面に当てる(ほかに当たるショットが無いときの最後の手。選ぶ点で大きく引く)
	if blocked:
		var contact: Vector2 = obj.position - to_obj / dist * r * 2.0
		out.append_array(_jump_candidates(cue.position, contact, [0, obj.ball_id], "safety", -1))
	return out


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
func _jump_candidates(cue_pos: Vector2, target_point: Vector2, ignore: Array, kind: String, pocket: int,
		max_tries: int = -1) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var tries: int = int(params.get("jump_tries", 0))
	if tries <= 0:
		return out
	if max_tries > 0:
		tries = max_tries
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
				# 的球より先に着く: 的球の位置でまだ低ければ、浮いたまま的球に当たる(高すぎると跳び越える)
				var t_hit: float = dist / vxy
				var h_hit: float = vz * t_hit - 0.5 * g * t_hit * t_hit
				if t_hit < t_air and h_hit > r * 1.5:
					continue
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
		"power": _power_to_reach(cue_dist, obj_dist, cut, float(params.get("pocket_speed", 0.0)) * TableGeometry.WORLD_SCALE),
		"quality": quality,
		"pocket": pocket_index,
	}


## 手球が cue_dist 進んで的球に当たり、的球が obj_dist 先のポケットへ速さ arrive_speed(px/s)で入る強さの目安
## (少し余裕を持たせる)。arrive_speed = 0 なら口でちょうど止まる強さ。
static func _power_to_reach(cue_dist: float, obj_dist: float, cut_deg: float, arrive_speed: float = 0.0) -> float:
	var r: float = TableGeometry.BALL_RADIUS
	var rolling: float = FrictionModel.ROLLING_DECELERATION
	# 的球: 当たった直後は滑って速さの約2/7を失い、その後転がって口へ arrive_speed で入る
	var roll_speed: float = sqrt(arrive_speed * arrive_speed + 2.0 * rolling * (obj_dist + r * 4.0))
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
	_rails_before_contact = 0
	_pocketed.clear()
	_entry_speed.clear()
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
	r["kick"] = legal and _rails_before_contact > 0
	r["pocketed"] = objects
	r["cue_pocketed"] = cue_down
	r["legal"] = legal
	# 狙う球が入ったが、口へ入る速さが遅い(やっと届いた)
	var slow_pot: bool = legal and objects.has(target_id) \
			and float(_entry_speed.get(target_id, INF)) < float(params.get("pocket_speed_min", 0.0)) * TableGeometry.WORLD_SCALE
	r["slow_pot"] = slow_pot
	_last_quality = 0.0
	r["score"] = _score(legal, objects)
	if slow_pot and not objects.has(NineBallRules.NINE_BALL_ID):
		r["score"] = float(r["score"]) - SLOW_POT_PENALTY
	r["quality"] = _last_quality
	# ジャンプは同じくらいなら普通のショットを選ぶ(難しいので)
	if (r["data"] as ShotData).cue_kind == CueType.Kind.JUMP and legal:
		r["score"] = float(r["score"]) - JUMP_PENALTY
	_current = {}
	if r["kind"] == "check":
		var parent: int = int(r["parent"])
		(_results[parent]["checks"] as Array).append(r["score"])
		if (_results[parent]["checks"] as Array).size() == 2:
			_on_checked(parent)
		return
	_results.append(r)
	var index: int = _results.size() - 1
	# やさしい順に入れている間: やっと届いただけなら、強めてすぐ打ち直す
	var d: ShotData = r["data"]
	if stage == Stage.EASY_POT and r["kind"] == "pot" and slow_pot and not bool(r.get("boosted", false)) \
			and d.cue_kind == CueType.Kind.PLAY and d.power < MAX_POWER:
		var again: Dictionary = _candidate(d.aim_direction, minf(d.power * SLOW_POT_BOOST, MAX_POWER), d.spin_y, "pot",
				int(r["pocket"]), d.cue_kind, d.cue_elevation, d.spin_x)
		again["boosted"] = true
		_queue.push_front(again)
		return
	# やさしい順に入れている間: 入ったらすぐ確かめる(確かめない段階なら、そのまま確実に入るとみなす)
	if stage == Stage.EASY_POT and r["kind"] == "pot" and legal and objects.has(target_id):
		if int(params.get("robust_checks", 0)) > 0:
			var checks: Array[Dictionary] = _checks_for(index)
			checks.reverse()
			for c in checks:
				_queue.push_front(c)
		else:
			_secure(index)


func _on_collided(a: int, b: int) -> void:
	if _first_contact != -1:
		return
	if a == 0 and b >= 1:
		_first_contact = b
	elif b == 0 and a >= 1:
		_first_contact = a


func _on_cushion_hit(id: int, _speed: float) -> void:
	if id == 0 and _first_contact == -1:
		_rails_before_contact += 1


func _on_pocket_entered(id: int, speed: float) -> void:
	if not _entry_speed.has(id):
		_entry_speed[id] = speed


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
