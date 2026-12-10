class_name MatchManager
extends Node
## 対戦の進行(手番・ラックの勝ち負け・得点・ブレイクの順番)。Game Manager の一部として、進行だけを管理する。
## 手番の結果(続けて打つ・交代・勝ち・9番を戻す・3ファウル負け)の判定は Rule Manager(NineBallRules)に任せ、
## ここはその結果を当てはめるだけ。物理には触れない(9番を台に戻すのは GameManager.respot_ball)。
## モード: PRACTICE(従来どおりの1人の練習。手番はない)/ VS_AI(プレイヤー対 AI)。
##   ブレイクはラックごとに交互(ユーザー指示。最初のラックはプレイヤー)。得点はラックを取った数。
##   REFRAIN モード中のショットは数えない(本番の盤面と手番はモードの外のまま)。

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

## 今のショットを打った人(打った瞬間に決まる)。
var _shooter: int = HUMAN

@onready var _game: GameManager = $"../GameManager"
@onready var _refrain: RefrainManager = $"../RefrainManager"


func _ready() -> void:
	_game.pre_shot.connect(_on_pre_shot)
	_game.shot_evaluated.connect(_on_shot_evaluated)


func is_match() -> bool:
	return mode == Mode.VS_AI


## 今 AI が打つ番か(REFRAIN モード中・ラックの決着後は false)。
func is_ai_turn() -> bool:
	if not is_match() or rack_over or _refrain.mode_active:
		return false
	return current == AI or ai_plays_both


## プレイヤーが操作して打てる番か(練習・REFRAIN モード中は常に true)。
## REFRAIN モード中か(ラックの振り返りの TRY で、決着の表示を隠すため)。
func refrain_active() -> bool:
	return _refrain.mode_active


func is_human_turn() -> bool:
	if not is_match() or _refrain.mode_active:
		return true
	return not rack_over and current == HUMAN and not ai_plays_both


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
	_shooter = current
	# プレイヤーのブレイク(REFRAIN モード中は数えない)の手球の位置を覚える
	if is_match() and not _refrain.mode_active and current == HUMAN and not ai_plays_both and bool(snapshot["break_pending"]):
		for entry in snapshot["balls"]:
			if int(entry["id"]) == 0:
				last_human_break_position = entry["position"]


func _on_shot_evaluated(fouls: Array[NineBallRules.FoulReason]) -> void:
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


func _finish_rack(winner: int, reason: RackEnd) -> void:
	rack_over = true
	last_winner = winner
	last_rack_end = reason
	scores[winner] += 1
	rack_finished.emit(winner, reason)
