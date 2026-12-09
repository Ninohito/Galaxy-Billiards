class_name TutorialAdvisor
extends Node
## チュートリアルの案内(初心者向け)。本番のショットが終わるたびに、練習し直す価値がありそうか(案内の理由)を調べる。
## 理由があると UI が REFRAIN ボタンを明滅させる(REFRAIN でそのショットに戻って打ち直せる)。
## 盤面と結果を読むだけで、物理・ルールは変えない。ファウルかどうかは Rule Manager の結果(shot_evaluated の fouls)を使う。
## REFRAIN モード中のショットは見ない(本番のショットだけ)。チュートリアルが OFF のときも理由は求める(表示側が is_enabled を見る)。
## 理由(数値はすべて暫定):
##   打ったショットについて
##   NO_POCKET     ブレイク以外のショットで、的球が1つも落ちなかった。
##   TOO_STRONG    ブレイク以外で的球が落ちず、どれかの球が台の長い辺の TOO_STRONG_LENGTHS 倍以上転がった(強すぎる)。
##   WEAK_BREAK    ブレイクの散り方が弱い(BreakEvaluator の WEAK)。REFRAIN の明滅はしない(ユーザー指示。案内は別の方法)。
##   SCRATCH       手球が落ちた(ファウル)。
##   WRONG_FIRST   最初に狙う球以外の球へ当てた(ファウル)。
##   NO_CONTACT    どの的球にも当たらなかった(ファウル)。
##   止まった後の盤面(次のショット)について。手球を動かせる状態(ファウルの後)では出さない(置き直せるため)。
##   BLOCKED_PATH  手球から狙う球(最小番号)への当て方の BLOCKED_FRACTION 以上が、ほかの球に遮られている。
##   RAIL_STRAIGHT 狙う球がレールに沿っていて、手球がそのレールにほぼ垂直な向きで遠くにある。
##   THIN_CUT      どのポケットへ入れるにも、カットの角度が THIN_CUT_DEG 以上(薄すぎる)。
## 理由は重なることがある(例: RAIL_STRAIGHT のときは THIN_CUT も出やすい)。どれを案内するかは表示側で決める。

enum Reason { NO_POCKET, TOO_STRONG, WEAK_BREAK, SCRATCH, WRONG_FIRST, NO_CONTACT, BLOCKED_PATH, RAIL_STRAIGHT, THIN_CUT }

const REASON_NAMES: Array[String] = [
	"NO POCKET", "TOO STRONG", "WEAK BREAK", "SCRATCH", "WRONG FIRST CONTACT", "NO CONTACT",
	"BLOCKED PATH", "RAIL STRAIGHT", "THIN CUT",
]
## REFRAIN ボタンを明滅させない理由(ブレイクの案内は REFRAIN を使わない)。
const NO_BLINK_REASONS: Array[Reason] = [Reason.WEAK_BREAK]
## 強すぎる: どれかの球が転がった道のりが、台の長い辺のこの倍数以上。
## 目安(手球だけを打ったとき): PLAY 100% で約0.7、125% で約1.0、BREAK 200% で約3.0(tests/tutorial_advice.gd の表)。
const TOO_STRONG_LENGTHS: float = 0.9
## 薄すぎる: いちばん厚く狙えるポケットでもカットの角度がこの値(度)以上。
const THIN_CUT_DEG: float = 70.0
## 当て方(厚み)を何通り調べるか、どこまで薄く当てるか(度。手球から見た的球の中心からの角度のおおよそ)。
const PATH_SAMPLES: int = 31
const MAX_CUT_DEG: float = 75.0
## 当て方のうちこの割合以上が遮られていたら「大きく妨げる」。
const BLOCKED_FRACTION: float = 0.5
## レールに沿っている: 球の端からクッションまでがこの距離(球の半径の倍率)以内。
const RAIL_GAP_RATIO: float = 1.0
## ほぼ垂直: 手球から狙う球への向きと、レールへまっすぐ向かう向きの差がこの角度(度)以内。
const RAIL_STRAIGHT_DEG: float = 20.0
## 遠く: 手球と狙う球の距離が、台の短い辺のこの割合以上。
const RAIL_FAR_RATIO: float = 0.5

## 直前の本番のショットの案内の理由(無ければ空)。次の本番のショットを打つと消える。
var reasons: Array[Reason] = []
## 直前の本番のショットで、球ごとに転がった道のり(ball_id -> px)。
var travel: Dictionary = {}
## 直前の本番のショットがブレイクなら、その評価(BreakEvaluator.evaluate の結果)。それ以外は空。
var last_break: Dictionary = {}
## REFRAIN を明滅させる案内が新しく出るたびに進む番号(UI が「この案内を見たか」を覚えるのに使う)。
var serial: int = 0

var _pending: Dictionary = {}
var _last_positions: Dictionary = {}
static var _pockets: Array[PocketShape] = []

@onready var _game: GameManager = $"../GameManager"
@onready var _physics: BilliardPhysicsWorld = $"../PhysicsWorld"
@onready var _refrain: RefrainManager = $"../RefrainManager"


## チュートリアルの案内を出すか。今は設定(GameSettings.tutorial_mode)だけを見る。
## 今後ストーリーが入ったら、最初の試合だけ特別にする判定をここに足す。
static func is_enabled() -> bool:
	GameSettings.ensure_loaded()
	return GameSettings.tutorial_mode


func _ready() -> void:
	_game.pre_shot.connect(_on_pre_shot)
	_game.shot_evaluated.connect(_on_shot_evaluated)
	_game.balls_reset.connect(_clear)
	_physics.stepped.connect(_track_travel)


## REFRAIN ボタンを明滅させる理由があるか(NO_BLINK_REASONS 以外)。
func should_blink() -> bool:
	return has_blink_reason(reasons)


static func has_blink_reason(list: Array) -> bool:
	for reason in list:
		if not reason in NO_BLINK_REASONS:
			return true
	return false


func _clear() -> void:
	_pending = {}
	reasons.clear()
	last_break = {}


func _on_pre_shot(snapshot: Dictionary, _data: ShotData) -> void:
	# AI 対戦の AI のショットは見ない(案内はプレイヤーのショットだけ)
	var match_manager: MatchManager = get_node_or_null("../MatchManager") as MatchManager
	if match_manager != null and match_manager.is_ai_turn():
		_pending = {}
		return
	if _refrain.mode_active:
		return
	_clear()
	_pending = snapshot
	travel = {}
	_last_positions = {}
	for state in _physics.balls:
		if not state.is_pocketed:
			_last_positions[state.ball_id] = state.position
			travel[state.ball_id] = 0.0


## 打ってから止まるまで、球ごとに転がった道のりを足していく(固定刻みごと)。
func _track_travel() -> void:
	if _pending.is_empty():
		return
	for state in _physics.balls:
		if not _last_positions.has(state.ball_id):
			continue
		travel[state.ball_id] = float(travel[state.ball_id]) + (state.position - (_last_positions[state.ball_id] as Vector2)).length()
		_last_positions[state.ball_id] = state.position


func _on_shot_evaluated(fouls: Array[NineBallRules.FoulReason]) -> void:
	if _refrain.mode_active or _pending.is_empty():
		return
	var result: Dictionary = analyze(_pending, _physics.balls, fouls, _game.ball_in_hand, travel)
	_pending = {}
	reasons.assign(result["reasons"])
	last_break = result["break"]
	if should_blink():
		serial += 1


## 1本のショットの案内の理由を求める(テストからも呼ぶ)。
## snapshot: 打つ直前の状態(GameManager.capture_snapshot)。balls: 止まった後の球。ball_in_hand: 次に手球を動かせるか。
## distances: 球ごとに転がった道のり(ball_id -> px。無ければ TOO_STRONG は見ない)。
## 返り値: {"reasons": Array[Reason], "break": Dictionary(ブレイクなら評価、それ以外は空)}
static func analyze(snapshot: Dictionary, balls: Array[BallState], fouls: Array[NineBallRules.FoulReason],
		ball_in_hand: bool, distances: Dictionary = {}) -> Dictionary:
	var found: Array[Reason] = []
	var before: Dictionary = {}
	var was_pocketed: Dictionary = {}
	for entry in snapshot["balls"]:
		var id: int = int(entry["id"])
		was_pocketed[id] = bool(entry["pocketed"])
		if not bool(entry["pocketed"]):
			before[id] = entry["position"]
	var newly_pocketed: int = 0
	for state in balls:
		if state.ball_id >= 1 and state.is_pocketed and not bool(was_pocketed.get(state.ball_id, false)):
			newly_pocketed += 1
	var report: Dictionary = {}
	if bool(snapshot.get("break_pending", false)):
		report = BreakEvaluator.evaluate(before, balls)
		if report["grade"] == BreakEvaluator.Grade.WEAK:
			found.append(Reason.WEAK_BREAK)
	elif newly_pocketed == 0:
		found.append(Reason.NO_POCKET)
		var longest: float = 0.0
		for id in distances:
			longest = maxf(longest, float(distances[id]))
		if longest >= TableGeometry.PLAYFIELD_SIZE.x * TOO_STRONG_LENGTHS:
			found.append(Reason.TOO_STRONG)
	if NineBallRules.FoulReason.SCRATCH in fouls:
		found.append(Reason.SCRATCH)
	if NineBallRules.FoulReason.WRONG_FIRST_CONTACT in fouls:
		found.append(Reason.WRONG_FIRST)
	if NineBallRules.FoulReason.NO_BALL_CONTACT in fouls:
		found.append(Reason.NO_CONTACT)
	var cue: BallState = null
	for state in balls:
		if state.ball_id == 0:
			cue = state
	var target: BallState = NineBallRules.get_lowest_target(balls)
	if not ball_in_hand and cue != null and not cue.is_pocketed and target != null:
		var others: Array[Vector2] = []
		for state in balls:
			if state != cue and state != target and not state.is_pocketed:
				others.append(state.position)
		if blocked_fraction(cue.position, target.position, others) >= BLOCKED_FRACTION:
			found.append(Reason.BLOCKED_PATH)
		if is_rail_straight(cue.position, target.position):
			found.append(Reason.RAIL_STRAIGHT)
		if best_cut_angle(cue.position, target.position) >= deg_to_rad(THIN_CUT_DEG):
			found.append(Reason.THIN_CUT)
	return {"reasons": found, "break": report}


## 手球から狙う球への当て方(厚いものから薄いものまで PATH_SAMPLES 通り)のうち、ほかの球に遮られている割合(0〜1)。
## 当て方 = 手球が当たる瞬間の位置(ゴーストボール)。狙う球の手球側の半円(±MAX_CUT_DEG)に並べる。
## 台の外になる位置や、途中で狙う球そのものに当たってしまう位置は数えない。クッションは考えない(まっすぐの経路だけ)。
static func blocked_fraction(cue: Vector2, target: Vector2, others: Array[Vector2]) -> float:
	var r: float = TableGeometry.BALL_RADIUS
	var contact: float = r * 2.0 - 0.01
	var size: Vector2 = TableGeometry.PLAYFIELD_SIZE
	var toward_cue: Vector2 = (cue - target).normalized()
	if toward_cue == Vector2.ZERO:
		return 0.0
	var valid: int = 0
	var blocked: int = 0
	for k in range(PATH_SAMPLES):
		var angle: float = deg_to_rad(lerpf(-MAX_CUT_DEG, MAX_CUT_DEG, float(k) / float(PATH_SAMPLES - 1)))
		var ghost: Vector2 = target + toward_cue.rotated(angle) * r * 2.0
		if ghost.x < r or ghost.y < r or ghost.x > size.x - r or ghost.y > size.y - r:
			continue
		if _segment_distance(target, cue, ghost) < contact:
			continue
		valid += 1
		for p in others:
			if _segment_distance(p, cue, ghost) < contact:
				blocked += 1
				break
	if valid == 0:
		return 0.0
	return float(blocked) / float(valid)


## 狙う球がレールに沿っていて(球の端からクッションまで半径 × RAIL_GAP_RATIO 以内)、
## 手球がそのレールにほぼ垂直な向き(RAIL_STRAIGHT_DEG 以内)で遠く(短い辺 × RAIL_FAR_RATIO 以上)にあるか。
static func is_rail_straight(cue: Vector2, target: Vector2) -> bool:
	var r: float = TableGeometry.BALL_RADIUS
	var size: Vector2 = TableGeometry.PLAYFIELD_SIZE
	var offset: Vector2 = target - cue
	if offset.length() < size.y * RAIL_FAR_RATIO:
		return false
	var heading: Vector2 = offset.normalized()
	var limit: float = cos(deg_to_rad(RAIL_STRAIGHT_DEG))
	# [クッションまでの中心の距離, レールへ向かう向き]
	var rails: Array = [
		[target.y, Vector2.UP], [size.y - target.y, Vector2.DOWN],
		[target.x, Vector2.LEFT], [size.x - target.x, Vector2.RIGHT],
	]
	for rail in rails:
		if float(rail[0]) <= r * (1.0 + RAIL_GAP_RATIO) and heading.dot(rail[1] as Vector2) >= limit:
			return true
	return false


## 狙う球をどれかのポケット(口の中央)へ入れるときの、いちばん小さいカットの角度(ラジアン。0 = まっすぐ、PI/2 = 当てられない)。
## カットの角度 = 手球が当たる瞬間の位置(ゴーストボール)へ向かう向きと、狙う球がポケットへ向かう向きの差。
## 途中の球やツノ・クッションは考えない。
static func best_cut_angle(cue: Vector2, target: Vector2) -> float:
	if _pockets.is_empty():
		_pockets = RailGeometry.build_pockets()
	var best: float = PI * 0.5
	for pocket in _pockets:
		var to_pocket: Vector2 = (pocket.mouth_center - target).normalized()
		var ghost: Vector2 = target - to_pocket * TableGeometry.BALL_RADIUS * 2.0
		var approach: Vector2 = ghost - cue
		if approach.length() < 0.001 or approach.dot(to_pocket) <= 0.0:
			continue
		best = minf(best, absf(approach.angle_to(to_pocket)))
	return best


static func _segment_distance(p: Vector2, a: Vector2, b: Vector2) -> float:
	return p.distance_to(Geometry2D.get_closest_point_to_segment(p, a, b))
