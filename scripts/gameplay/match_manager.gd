class_name MatchManager
extends Node
## 対戦の進行(手番・ラックの勝ち負け・得点・ブレイクの順番)。Game Manager の一部として、進行だけを管理する。
## 手番の結果(続けて打つ・交代・勝ち・9番を戻す・3ファウル負け)の判定は Rule Manager(NineBallRules)に任せ、
## ここはその結果を当てはめるだけ。物理には触れない(9番を台に戻すのは GameManager.respot_ball)。
## モード: PRACTICE(従来どおりの1人の練習。手番はない)/ VS_AI(プレイヤー対 AI)。
##   ブレイクはラックごとに交互(ユーザー指示。最初のラックはプレイヤー)。得点はラックを取った数。
##   REFRAIN モード中のショットは数えない(本番の盤面と手番はモードの外のまま)。
## 振り返りの TRY の練習(ユーザー指示): CPU に手番を渡せる(hand_try_turn_to_ai)。交代制(try_alternate)をオンにすると、
##   本番と同じルール(ファウルなしで落とせば続けて打つ、それ以外は交代、ファウル中の9番は戻す)で CPU と交代する。
##   9番が落ちたら CPU は打たない。3ファウル負けは無い。CPU の強さは練習の中だけ(try_ai_level)で、本番の強さは変えない。
##   練習の手番は得点・本番の手番・振り返りの記録に入らない。REPLAY のショットでは交代しない。

signal mode_changed(mode: Mode)
## 手番が替わった(player: 0 = プレイヤー、1 = AI)。
signal turn_changed(player: int)
## ラックが決着した(winner: 0 / 1、reason: RackEnd)。
signal rack_finished(winner: int, reason: RackEnd)

enum Mode { PRACTICE, VS_AI }
enum RackEnd { NINE_BALL, THREE_FOULS }

const HUMAN: int = 0
const AI: int = 1

var mode: Mode = Mode.PRACTICE
## AI の強さ(AiPlayer.Level)。
var ai_level: int = 1
## 今打つ人。
var current: int = HUMAN
## このラックをブレイクする(した)人。
var breaker: int = HUMAN
## ラックを取った数。
var scores: Array[int] = [0, 0]
## 続けてのファウルの回数(人ごと)。
var foul_streaks: Array[int] = [0, 0]
## ラックが決着して、次のラックを待っている。
var rack_over: bool = false
var last_winner: int = -1
var last_rack_end: RackEnd = RackEnd.NINE_BALL
## プレイヤーが直前に打ったブレイクの手球の位置(まだなら null)。AI は別の打ち方を選ぶ(AiPlayer.plan_break)。
var last_human_break_position: Variant = null
## テスト用: AI が両方を打つ(AI どうしで最後まで打たせて、止まらないか確かめる)。
var ai_plays_both: bool = false

## 振り返りの TRY の練習の手番・交代制・CPU の強さ(練習に入るたびに、手番はプレイヤー・交代制はオフ・強さは本番と同じにする)。
var try_current: int = HUMAN
var try_alternate: bool = false
var try_ai_level: int = 1

## 今のショットを打った人(打った瞬間に決まる)。
var _shooter: int = HUMAN

@onready var _game: GameManager = $"../GameManager"
@onready var _refrain: RefrainManager = $"../RefrainManager"


func _ready() -> void:
	_game.pre_shot.connect(_on_pre_shot)
	_game.shot_evaluated.connect(_on_shot_evaluated)
	_refrain.mode_changed.connect(_on_refrain_mode_changed)


func is_match() -> bool:
	return mode == Mode.VS_AI


## 今 AI が打つ番か(REFRAIN モード中は振り返りの TRY で CPU に渡したときだけ。ラックの決着後は false)。
func is_ai_turn() -> bool:
	if _refrain.mode_active:
		return in_try() and try_current == AI
	if not is_match() or rack_over:
		return false
	return current == AI or ai_plays_both


## プレイヤーが操作して打てる番か(練習・REFRAIN モード中は常に true)。
## REFRAIN モード中か(ラックの振り返りの TRY で、決着の表示を隠すため)。
func refrain_active() -> bool:
	return _refrain.mode_active


func is_human_turn() -> bool:
	if _refrain.mode_active:
		return not (in_try() and try_current == AI)
	if not is_match():
		return true
	return not rack_over and current == HUMAN and not ai_plays_both


## 振り返りの TRY の練習中か(対戦のラックの決着後に、振り返りから REFRAIN に入っている)。
func in_try() -> bool:
	return is_match() and _refrain.mode_active and _refrain.review_mode


## CPU が使う強さ(TRY の練習中は練習の強さ)。
func effective_ai_level() -> int:
	return try_ai_level if in_try() else ai_level


## TRY の練習で、今の盤面から CPU に打たせられるか(プレイヤーの番で、打てる状態で、狙う球が残っている)。
func can_hand_try_turn_to_ai() -> bool:
	return in_try() and try_current == HUMAN and _game.can_shoot() \
			and NineBallRules.get_lowest_target_id(_game.ball_states) >= 0


## TRY の練習: CPU に手番を渡す(CPU が考えて打つ)。
func hand_try_turn_to_ai() -> void:
	if can_hand_try_turn_to_ai():
		_set_try_turn(AI)


## TRY の練習: 交代制のオン/オフ。
func set_try_alternate(value: bool) -> void:
	try_alternate = value


## TRY の練習: CPU の強さを順送り(本番の強さは変えない)。
func cycle_try_ai_level() -> void:
	try_ai_level = (try_ai_level + 1) % AiPlayer.LEVEL_NAMES.size()


## TRY の練習: 手番をプレイヤーに戻す(タイムラインを動かしたとき・REPLAY のとき)。
func reset_try_turn() -> void:
	if in_try():
		_set_try_turn(HUMAN)


func _set_try_turn(player: int) -> void:
	if player == try_current:
		return
	try_current = player
	turn_changed.emit(player)


func _on_refrain_mode_changed(_active: bool) -> void:
	try_alternate = false
	try_ai_level = ai_level
	if try_current != HUMAN:
		try_current = HUMAN
		turn_changed.emit(HUMAN)  # 練習を抜けるときは UI がこの後で本番の状態に戻す


## 練習を始める(ラックを組み直す)。
func start_practice() -> void:
	mode = Mode.PRACTICE
	rack_over = false
	current = HUMAN
	ai_plays_both = false
	mode_changed.emit(mode)
	_game.setup_balls()


## AI 対戦を始める(得点を 0 に、最初のラックはプレイヤーがブレイク)。
func start_vs_ai(level: int) -> void:
	mode = Mode.VS_AI
	ai_level = level
	scores = [0, 0]
	breaker = HUMAN
	last_human_break_position = null
	mode_changed.emit(mode)
	_start_rack()


## 次のラック(ブレイクは交互)。決着していないときは何もしない。
func next_rack() -> void:
	if not is_match() or not rack_over:
		return
	breaker = 1 - breaker
	_start_rack()


func _start_rack() -> void:
	rack_over = false
	current = breaker
	foul_streaks = [0, 0]
	_game.setup_balls()
	turn_changed.emit(current)


func _on_pre_shot(snapshot: Dictionary, _data: ShotData) -> void:
	_shooter = try_current if in_try() else current
	# プレイヤーのブレイク(REFRAIN モード中は数えない)の手球の位置を覚える
	if is_match() and not _refrain.mode_active and current == HUMAN and not ai_plays_both and bool(snapshot["break_pending"]):
		for entry in snapshot["balls"]:
			if int(entry["id"]) == 0:
				last_human_break_position = entry["position"]


func _on_shot_evaluated(fouls: Array[NineBallRules.FoulReason]) -> void:
	if in_try():
		_on_try_shot_evaluated(fouls)
		return
	if not is_match() or _refrain.mode_active or rack_over:
		return
	var result: Dictionary = NineBallRules.turn_result(fouls, _game.last_pocketed_ids())
	if fouls.is_empty():
		foul_streaks[_shooter] = 0
	else:
		foul_streaks[_shooter] += 1
	if result["respot_nine"]:
		_game.respot_ball(NineBallRules.NINE_BALL_ID)
	if result["win"]:
		_finish_rack(_shooter, RackEnd.NINE_BALL)
	elif NineBallRules.loses_by_fouls(foul_streaks[_shooter]):
		_finish_rack(1 - _shooter, RackEnd.THREE_FOULS)
	elif not result["continue"]:
		current = 1 - _shooter
		turn_changed.emit(current)


## TRY の練習のショットが終わった: 交代制なら本番と同じルールで次の手番を決める。交代制でなければプレイヤーに戻す。
func _on_try_shot_evaluated(fouls: Array[NineBallRules.FoulReason]) -> void:
	var next: int = HUMAN
	if try_alternate and _refrain.replay_step == 0:
		var result: Dictionary = NineBallRules.turn_result(fouls, _game.last_pocketed_ids())
		if result["respot_nine"]:
			_game.respot_ball(NineBallRules.NINE_BALL_ID)
		if result["win"]:
			next = HUMAN  # 9番が落ちた: 練習の盤面はここで止まる(CPU は打たない)
		elif result["continue"]:
			next = _shooter
		else:
			next = 1 - _shooter
	_set_try_turn(next)


func _finish_rack(winner: int, reason: RackEnd) -> void:
	rack_over = true
	last_winner = winner
	last_rack_end = reason
	scores[winner] += 1
	rack_finished.emit(winner, reason)
