class_name RefrainManager
extends Node
## REFRAIN(同じショットに戻って、くり返して身につける)の進行を担当する。
##
## 本番の試合の直近 HISTORY_SIZE 本のショットを記録しておき(打つ直前の状態・ShotData・軌跡・ファウル)、
## REFRAIN モードでは、選んだショットの盤面から何度でも打ち直したり(RETRY)、元のショットを見返したり(REPLAY)できる。
##   - REFRAIN モードは本番とは別の練習場: 入るときに本番の盤面を記録し、抜けると本番の盤面に戻す。
##     モード中のショットは履歴にも、本番の試合の数(live_shot_count)にも入らない。
##   - 打つ直前の状態は GameManager.pre_shot で受け取る。戻すのは GameManager.restore_snapshot 経由(物理を直接書き換えない)。
##     照準・撞点・キュー・ブレイクかどうかは UI が base_shot_data / last_shot_was_break() を読んで戻す。
##     本番の UI の状態(照準など)は、UI から受け取ったものをそのまま預かって、抜けるときに返す。
##   - REPLAY: 盤面を戻して、同じ ShotData をもう一度打つ(UI がストロークの演出から打つ)。物理は固定刻みで決定的なので、
##     同じ実行中なら元のショットと同じ結果になる(tests/refrain_retry.gd で確認)。
##   - 軌跡: 物理の固定刻み(BilliardPhysicsWorld.stepped)ごとに、動いた球の位置を記録する。
##     モードに入ると、選んだショットの元の軌跡を「前回の軌跡」として表示する。打ち直してから RETRY すると、
##     そのとき打った軌跡が前回の軌跡になる。REPLAY は前回の軌跡を変えない。表示は trails_visible でオン/オフ。
## 表示は RefrainTrailRenderer(2D)と TableView3D(3D)が shown_trails() を読むだけ。

## 表示する軌跡が変わったとき(表示の作り直し用)。
signal previous_trails_changed
## REFRAIN モードに入った/抜けた。
signal mode_changed(active: bool)
## 本番のショットの履歴が変わった。
signal history_changed

## 覚えておく本番のショットの数(1〜3つ前を選べる)。
const HISTORY_SIZE: int = 3
## 軌跡に点を足す最小の移動量(px)。
const TRAIL_MIN_STEP: float = 1.0

## 本番のショットの履歴(新しい順)。{ "snapshot", "data": ShotData, "trails", "fouls": Array }。
var history: Array[Dictionary] = []
## このラックで本番のショットが何本終わったか(REFRAIN ボタンの明滅に使う)。R で 0 に戻る。
var live_shot_count: int = 0
var mode_active: bool = false
## モード中に練習しているショット(1 = 1つ前)。
var mode_index: int = 0
## 軌跡を表示するか(モードのツールバーのトグル)。
var trails_visible: bool = true
## 前回の軌跡。ball_id -> { "points": PackedVector2Array, "pocketed": bool }。動いた球だけ。
var previous_trails: Dictionary = {}

## モードで練習しているショット(履歴の項目)。
var _base: Dictionary = {}
## モードに入る前の本番の盤面と、UI から預かった本番の UI の状態。
var _live_snapshot: Dictionary = {}
var _live_ui: Dictionary = {}
## 記録中(または記録し終えた)軌跡。形は previous_trails と同じ。
var _trails: Dictionary = {}
var _recording: bool = false
## REPLAY のショット中か。
var _replaying: bool = false
## 本番で打ったばかりで、まだ結果が出ていないショット。
var _pending_live: Dictionary = {}

@onready var _game: GameManager = $"../GameManager"
@onready var _physics: BilliardPhysicsWorld = $"../PhysicsWorld"


func _ready() -> void:
	_game.pre_shot.connect(_on_pre_shot)
	_game.shot_evaluated.connect(_on_shot_evaluated)
	_game.balls_reset.connect(_on_balls_reset)
	_physics.stepped.connect(_record_step)


## 表示する軌跡(モード中で表示がオンのときだけ)。
func shown_trails() -> Dictionary:
	return previous_trails if mode_active and trails_visible else {}


func set_trails_visible(value: bool) -> void:
	if value == trails_visible:
		return
	trails_visible = value
	previous_trails_changed.emit()


## index(1 = 1つ前)のショットが履歴にあるか。
func has_shot(index: int) -> bool:
	return index >= 1 and index <= history.size()


## モードで練習しているショットの ShotData(照準・撞点・キューを戻すため)。無ければ null。
func base_shot_data() -> ShotData:
	return _base.get("data", null)


## 練習しているショットがブレイク(ラックを組んでから最初のショット)だったか。
func last_shot_was_break() -> bool:
	var snapshot: Dictionary = _base.get("snapshot", {})
	return bool(snapshot.get("break_pending", false))


## REFRAIN モードに入る(モード中なら、練習するショットを替える)。live_ui: 本番の UI の状態(抜けるときに返す)。
## 本番のボールが動いている間は入れない(呼び出し側で確認する)。入ったら true。
func enter(index: int, live_ui: Dictionary) -> bool:
	if not has_shot(index):
		return false
	var was_active: bool = mode_active
	if not was_active:
		_live_snapshot = _game.capture_snapshot()
		_live_ui = live_ui
	mode_active = true
	mode_index = index
	_base = history[index - 1]
	_trails = {}
	_recording = false
	_replaying = false
	previous_trails = _base["trails"]
	_game.restore_snapshot(_base["snapshot"])
	if not was_active:
		mode_changed.emit(true)
	previous_trails_changed.emit()
	return true


## REFRAIN モードを抜けて、本番の盤面に戻す。預かっていた本番の UI の状態を返す(モード中でなければ空)。
func exit() -> Dictionary:
	if not mode_active:
		return {}
	mode_active = false
	mode_index = 0
	_base = {}
	_trails = {}
	_recording = false
	_replaying = false
	previous_trails = {}
	_game.restore_snapshot(_live_snapshot)
	var ui: Dictionary = _live_ui
	_live_snapshot = {}
	_live_ui = {}
	mode_changed.emit(false)
	previous_trails_changed.emit()
	return ui


## RETRY(モード中のみ): 練習しているショットの打つ前の盤面に戻す。打ち直した軌跡があれば、それが前回の軌跡になる。
func retry() -> bool:
	if not mode_active:
		return false
	_finish_recording()
	if not _replaying and not _trails.is_empty():
		previous_trails = _trails
		previous_trails_changed.emit()
	_trails = {}
	_replaying = false
	_game.restore_snapshot(_base["snapshot"])
	return true


## REPLAY(モード中のみ): 盤面を戻し、元のショットの ShotData を返す(UI がそれを打つ)。前回の軌跡は変えない。
func start_replay() -> ShotData:
	if not mode_active:
		return null
	_finish_recording()
	_trails = {}
	_game.restore_snapshot(_base["snapshot"])
	_replaying = true
	return _base["data"]


func _on_pre_shot(snapshot: Dictionary, data: ShotData) -> void:
	_trails = {}
	_recording = true
	for state in _physics.balls:
		if not state.is_pocketed:
			_trails[state.ball_id] = {"points": PackedVector2Array([state.position]), "pocketed": false}
	if mode_active:
		_pending_live = {}
	else:
		_pending_live = {"snapshot": snapshot, "data": data, "trails": {}, "fouls": []}


func _on_shot_evaluated(fouls: Array[NineBallRules.FoulReason]) -> void:
	_finish_recording()
	if mode_active:
		_replaying = false
		return
	if _pending_live.is_empty():
		return
	_pending_live["trails"] = _trails
	_pending_live["fouls"] = fouls.duplicate()
	history.push_front(_pending_live)
	if history.size() > HISTORY_SIZE:
		history.resize(HISTORY_SIZE)
	_pending_live = {}
	live_shot_count += 1
	history_changed.emit()


func _on_balls_reset() -> void:
	history.clear()
	live_shot_count = 0
	_pending_live = {}
	_trails = {}
	_recording = false
	_replaying = false
	var was_active: bool = mode_active
	mode_active = false
	mode_index = 0
	_base = {}
	_live_snapshot = {}
	_live_ui = {}
	previous_trails = {}
	if was_active:
		mode_changed.emit(false)
	previous_trails_changed.emit()
	history_changed.emit()


func _record_step() -> void:
	if not _recording:
		return
	for state in _physics.balls:
		var trail: Dictionary = _trails.get(state.ball_id, {})
		if trail.is_empty() or trail["pocketed"]:
			continue
		var points: PackedVector2Array = trail["points"]
		if state.is_pocketed:
			trail["pocketed"] = true
			points.append(state.position)
		elif state.position.distance_to(points[points.size() - 1]) >= TRAIL_MIN_STEP:
			points.append(state.position)
		trail["points"] = points


## 記録を終え、動かなかった球(点が1つだけ)を除く。
func _finish_recording() -> void:
	if not _recording:
		return
	_recording = false
	for id in _trails.keys():
		var trail: Dictionary = _trails[id]
		if not trail["pocketed"]:
			var state: BallState = _physics.get_ball(id)
			if state != null and not state.is_pocketed:
				var points: PackedVector2Array = trail["points"]
				if state.position.distance_to(points[points.size() - 1]) > 0.01:
					points.append(state.position)
					trail["points"] = points
		if (trail["points"] as PackedVector2Array).size() < 2:
			_trails.erase(id)
