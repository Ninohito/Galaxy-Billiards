class_name RefrainManager
extends Node
## REFRAIN(同じショットに戻って、くり返して身につける)の進行を担当する。
##
## 本番の試合の直近 HISTORY_SIZE 本のショットを記録しておき(打つ直前の状態・ShotData・軌跡・ファウル)、
## REFRAIN モードでは、ショットのタイムラインを行き来しながら打ち直したり、見返したり(REPLAY)できる。
##   - REFRAIN モードは本番とは別の練習場: 入るときに本番の盤面を記録し、抜けると本番の盤面に戻す。
##     モード中のショットは本番の履歴に入らない(APPLY したときだけ入る)。
##   - タイムライン(timeline): ショットの並び(古い順)。モードに入ると本番の履歴(最大3本)で作る。
##     position(0〜timeline.size())が今いる盤面: position < size なら timeline[position] を打つ前、= size なら最後のショットの後。
##       - back(左矢印): 1つ前の盤面へ(本番の古いショットの前まで遡れる)。ショット中なら、そのショットを打つ前に戻る。
##       - forward(右矢印): 戻したショットを1つ先へ進め、その結果の盤面へすぐ切り替える(打ち直さない)。
##       - タイムラインの途中から新しく打つと、そこより先のショットは捨てて、新しいショットを末尾に足す(元に戻す/やり直しと同じ)。
##   - 盤面を戻すのは GameManager.restore_snapshot 経由(物理を直接書き換えない)。打つ直前の状態は GameManager.pre_shot で受け取り、
##     打った後の状態はショットの結果が出たときに capture_snapshot で記録する。
##     照準・撞点・キュー・ファウルの表示は UI が node_info() を読んでそろえる。本番の UI の状態は UI から預かって、抜けるときに返す。
##   - REPLAY: モード中に打ったショットの記録 attempts(新しい順、最大 MAX_ATTEMPTS。一番古いのはモードに入ったときに選んだ
##     本番のショットで、常に残す)を、押すたびに1つずつ遡って打ち直す(1回目 = 直前に打ったショット)。新しく打つと最初から。
##     物理は固定刻みで決定的なので、同じ実行中なら元と同じ結果になる(tests/refrain_retry.gd で確認)。
##     REPLAY でスクラッチしても手球はすぐ戻さない(GameManager.defer_scratch_respawn。台のクリックで UI が戻す)。
##     終わると、タイムライン上のそのショットの後へ移る。
##   - APPLY: モード中に打ったショットの結果の盤面にいるとき、今の盤面を本番にしてモードを抜ける。
##     本番の履歴は、タイムラインの今の位置までの直近3本になる。
##   - 軌跡: 物理の固定刻み(BilliardPhysicsWorld.stepped)ごとに、動いた球の位置を記録する。
##     表示するのは常に直前のショット(最後に打った・REPLAY した・左右の矢印で行き来したショット)の軌跡。trails_visible でオン/オフ。
## 表示は RefrainTrailRenderer(2D)と TableView3D(3D)が shown_trails() を読むだけ。

## 表示する軌跡が変わったとき(表示の作り直し用)。
signal previous_trails_changed
## REFRAIN モードに入った/抜けた。
signal mode_changed(active: bool)
## 本番のショットの履歴が変わった。
signal history_changed
## 再生の速さ・一時停止が変わった(ツールバーの表示用)。
signal playback_changed

## SLOW で順に切り替える再生の速さ(ユーザー指示: 等速 → 1/2 → 1/4)。
const SLOW_SCALES: Array[float] = [1.0, 0.5, 0.25]
## STEP(コマ送り)1回で進める時間(秒。固定刻み4つ分)。
const STEP_SECONDS: float = 4.0 / 120.0

## 覚えておく本番のショットの数(1〜3つ前を選べる)。
const HISTORY_SIZE: int = 3
## REPLAY で遡れるショットの数(モードに入ったときに選んだショットを含む)。
const MAX_ATTEMPTS: int = 10
## 軌跡に点を足す最小の移動量(px)。
const TRAIL_MIN_STEP: float = 1.0 * TableGeometry.WORLD_SCALE

## 本番のショットの履歴(新しい順)。{ "snapshot", "data": ShotData, "trails", "fouls": Array }。
var history: Array[Dictionary] = []
var mode_active: bool = false
## ラックの振り返りの TRY で入った(タイムラインは振り返りのショット1本から始まる。本番の履歴は使わない)。
var review_mode: bool = false
## 今の盤面から打つショットが本番の何本前のショットか(1 = 1つ前)。練習のショットの上にいるときは 0。
var mode_index: int = 0
## 軌跡を表示するか(モードのツールバーのトグル)。
var trails_visible: bool = true
## 表示する軌跡(直前のショットのもの)。ball_id -> { "points": PackedVector2Array, "pocketed": bool }。動いた球だけ。
var previous_trails: Dictionary = {}
## タイムライン(古い順)。{ "snapshot"(打つ前), "data", "trails", "fouls", "result"(打った後), "live": bool }。
var timeline: Array[Dictionary] = []
## タイムライン上の今の位置(0〜timeline.size())。
var position: int = 0
## モード中に打ったショット(新しい順)。最後はモードに入ったときに選んだ本番のショット。項目は timeline と同じもの。
var attempts: Array[Dictionary] = []
## 新しく打ってから REPLAY を押した回数(0 = まだ。n なら attempts[n - 1] を見せている)。
var replay_step: int = 0
## SLOW の段階(SLOW_SCALES の位置)。
var slow_level: int = 0
## 配置(LAYOUT)から始めたときの盤面(タイムラインが空の間の、今の盤面)。
var _origin_snapshot: Dictionary = {}

## タイムラインの先頭から何本が本番のショットか(途中から打ち直すと減る)。
var _live_steps: int = 0
## モードに入る前の本番の盤面と、UI から預かった本番の UI の状態。
var _live_snapshot: Dictionary = {}
var _live_ui: Dictionary = {}
## 記録中(または記録し終えた)軌跡。形は previous_trails と同じ。
var _trails: Dictionary = {}
var _recording: bool = false
## 本番で打ったばかりで、まだ結果が出ていないショット。
var _pending_live: Dictionary = {}
## モード中に動いているショット(REPLAY のストロークの演出中を含む)。無ければ空。
## { "from": 打つ前の盤面のタイムライン上の位置(-1 = タイムラインに無い), "replay": 遡ったショット(新しいショットなら空),
##   "snapshot", "data"(打った瞬間に入る) }。
var _flight: Dictionary = {}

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


## SLOW: 再生の速さを 等速 → 1/2 → 1/4 → 等速 と切り替える(モード中のみ)。
func cycle_slow() -> void:
	if not mode_active:
		return
	slow_level = (slow_level + 1) % SLOW_SCALES.size()
	_physics.playback_scale = SLOW_SCALES[slow_level]
	playback_changed.emit()


func slow_scale() -> float:
	return SLOW_SCALES[slow_level]


func is_paused() -> bool:
	return _physics.playback_paused


## 一時停止する / 再開する(モード中のみ。止められるかは呼び出し側が確かめる)。
func set_paused(value: bool) -> void:
	if not mode_active and value:
		return
	if _physics.playback_paused == value:
		return
	_physics.set_paused(value)
	playback_changed.emit()


## 一時停止中に STEP_SECONDS だけ進める(コマ送り)。
func step_frame() -> void:
	if mode_active and _physics.playback_paused:
		_physics.request_step(STEP_SECONDS)


## REPLAY できるショットがあるか。
func can_replay() -> bool:
	return mode_active and not attempts.is_empty()


## 配置(LAYOUT)の盤面 snapshot から練習を始める。モード中でなければ REFRAIN モードに入る(live_ui は enter と同じ)。
## タイムラインは空から始まり、打つとその盤面から打ったショットとして足される(左矢印でこの盤面に戻れる)。
## 振り返りの TRY では使わない(呼び出し側で確かめる)。始めたら true。
func start_from_layout(snapshot: Dictionary, live_ui: Dictionary) -> bool:
	if snapshot.is_empty() or review_mode:
		return false
	var entered: bool = not mode_active
	if entered:
		_live_snapshot = _game.capture_snapshot()
		_live_ui = live_ui
		mode_active = true
	else:
		_cancel_flight()
	timeline = []
	_live_steps = 0
	attempts = []
	replay_step = 0
	_origin_snapshot = snapshot
	_go_to(0, {})
	if entered:
		mode_changed.emit(true)
	return true


## index(1 = 1つ前)のショットが履歴にあるか。
func has_shot(index: int) -> bool:
	return index >= 1 and index <= history.size()


## 左矢印(1つ前へ)を押せるか。
func can_back() -> bool:
	return mode_active and (not _flight.is_empty() or position > 0)


## 右矢印(戻したショットを先へ)を押せるか。
func can_forward() -> bool:
	return mode_active and _flight.is_empty() and position < timeline.size()


## APPLY できるか(モード中に打ったショットの結果の盤面にいて、ボールが止まっている)。
func can_apply() -> bool:
	return (mode_active and _flight.is_empty() and not _physics.is_any_moving()
			and position > 0 and position - 1 >= _live_steps)


## APPLY すると捨てられる本番のショットの数。
func discarded_live_shots() -> int:
	return history.size() - mini(_live_steps, position)


## 今の位置の前後のショット。{ "next": この盤面から打つショット(無ければ空), "prev": この盤面になったショット(無ければ空) }。
func node_info() -> Dictionary:
	return {
		"next": timeline[position] if position < timeline.size() else {},
		"prev": timeline[position - 1] if position > 0 else {},
	}


## REFRAIN モードに入る(モード中なら、本番の index 本前のショットを打つ前へ移る)。live_ui: 本番の UI の状態(抜けるときに返す)。
## 本番のボールが動いている間は入れない(呼び出し側で確認する)。入ったら true。
func enter(index: int, live_ui: Dictionary) -> bool:
	if not has_shot(index):
		return false
	var target: int = history.size() - index
	var was_active: bool = mode_active
	if was_active:
		_cancel_flight()
		if target >= _live_steps:
			# その本番のショットは練習で上書きしたので、タイムラインを作り直す(練習のショットは捨てる)
			_build_timeline()
	else:
		_live_snapshot = _game.capture_snapshot()
		_live_ui = live_ui
		mode_active = true
		_build_timeline()
	attempts = [timeline[target]]
	replay_step = 0
	_go_to(target, timeline[target]["trails"])
	if not was_active:
		mode_changed.emit(true)
	return true


## ラックの振り返りの TRY: 記録したショット entry({"snapshot", "data", "trails", "fouls", "result"})の打つ前の盤面から
## REFRAIN モードに入る。タイムラインはそのショット1本から始まる(本番の履歴は使わず、そのまま残す)。live_ui は enter と同じ。
## モード中・本番のボールが動いている間は入れない(呼び出し側で確認する)。入ったら true。
func enter_review(entry: Dictionary, live_ui: Dictionary) -> bool:
	if mode_active or entry.is_empty():
		return false
	_live_snapshot = _game.capture_snapshot()
	_live_ui = live_ui
	mode_active = true
	review_mode = true
	timeline = [{"snapshot": entry["snapshot"], "data": entry["data"], "trails": entry["trails"],
			"fouls": (entry["fouls"] as Array).duplicate(), "result": entry["result"], "live": true}]
	_live_steps = 1
	attempts = [timeline[0]]
	replay_step = 0
	_go_to(0, timeline[0]["trails"])
	mode_changed.emit(true)
	return true


## REFRAIN モードを抜けて、本番の盤面に戻す。預かっていた本番の UI の状態を返す(モード中でなければ空)。
func exit() -> Dictionary:
	if not mode_active:
		return {}
	var ui: Dictionary = _live_ui
	var snapshot: Dictionary = _live_snapshot
	_leave_mode()
	_game.restore_snapshot(snapshot)
	mode_changed.emit(false)
	previous_trails_changed.emit()
	return ui


## 左矢印: 1つ前の盤面へ戻る。ショット中(REPLAY の演出中を含む)なら、そのショットを打つ前に戻る。戻ったら true。
func back() -> bool:
	if not can_back():
		return false
	if not _flight.is_empty():
		var replayed: Dictionary = _flight["replay"]
		var from: int = int(_flight["from"])
		_cancel_flight()
		if from >= 0:
			_go_to(from, previous_trails)
		elif not replayed.is_empty():
			_game.restore_snapshot(replayed["snapshot"])
		return true
	_go_to(position - 1, timeline[position - 1]["trails"])
	return true


## 右矢印: 戻したショットを1つ先へ進め、その結果の盤面へすぐ切り替える。進んだら true。
func forward() -> bool:
	if not can_forward():
		return false
	_go_to(position + 1, timeline[position]["trails"])
	return true


## REPLAY(モード中のみ): 1つ前に遡ったショット(1回目は直前に打ったショット。最も古いものより前には行かない)の
## 打つ前の盤面に戻し、そのショット(timeline と同じ形)を返す(UI が data を打つ)。
## 表示する軌跡はそのショットの軌跡になる。スクラッチしても手球はすぐ戻さない。
func start_replay() -> Dictionary:
	if not can_replay():
		return {}
	_cancel_flight()
	replay_step = mini(replay_step + 1, attempts.size())
	var shot: Dictionary = attempts[replay_step - 1]
	var from: int = _index_of(shot)
	if from < 0:
		from = _node_index_of(shot["snapshot"])
	_game.restore_snapshot(shot["snapshot"])
	_game.defer_scratch_respawn = true
	_flight = {"from": from, "replay": shot}
	_set_trails(shot["trails"])
	return shot


## APPLY(モード中のみ): 今の盤面(モード中に打ったショットの結果)を本番にして、モードを抜ける。
## 本番の履歴は、タイムラインの今の位置までの直近3本になる。反映したショット(timeline と同じ形)を返す(できなければ空)。
func apply() -> Dictionary:
	if not can_apply():
		return {}
	var applied: Dictionary = timeline[position - 1]
	var new_history: Array[Dictionary] = []
	for i in range(position - 1, maxi(position - HISTORY_SIZE, 0) - 1, -1):
		var step: Dictionary = timeline[i]
		new_history.append({"snapshot": step["snapshot"], "data": step["data"],
				"trails": step["trails"], "fouls": step["fouls"]})
	history = new_history
	# REPLAY のスクラッチで待っていた手球は、本番に戻る前に戻す(ファウルなので手球は動かせる状態のまま)
	_game.respawn_pending_cue_ball()
	_leave_mode()
	mode_changed.emit(false)
	previous_trails_changed.emit()
	history_changed.emit()
	return applied


func _build_timeline() -> void:
	_origin_snapshot = {}
	timeline = []
	for i in range(history.size() - 1, -1, -1):
		var entry: Dictionary = history[i]
		var result: Dictionary = history[i - 1]["snapshot"] if i > 0 else _live_snapshot
		timeline.append({"snapshot": entry["snapshot"], "data": entry["data"], "trails": entry["trails"],
				"fouls": entry["fouls"], "result": result, "live": true})
	_live_steps = timeline.size()


## 位置 p の盤面へ移り、trails(直前のショットの軌跡)を表示する。
func _go_to(p: int, trails: Dictionary) -> void:
	position = clampi(p, 0, timeline.size())
	_game.restore_snapshot(_node_snapshot(position))
	_update_mode_index()
	_set_trails(trails)


func _node_snapshot(p: int) -> Dictionary:
	if timeline.is_empty():
		return _origin_snapshot
	if p < timeline.size():
		return timeline[p]["snapshot"]
	return timeline[timeline.size() - 1]["result"]


func _update_mode_index() -> void:
	if review_mode:
		mode_index = 0  # 振り返りのショットは本番の履歴の何本前でもない
		return
	mode_index = history.size() - position if position < _live_steps else 0


func _set_trails(trails: Dictionary) -> void:
	if is_same(previous_trails, trails):
		return
	previous_trails = trails
	previous_trails_changed.emit()


## timeline の中のショットの位置(無ければ -1)。
func _index_of(shot: Dictionary) -> int:
	for i in range(timeline.size()):
		if is_same(timeline[i], shot):
			return i
	return -1


## 盤面 snapshot がタイムラインのどの位置の盤面か(無ければ -1)。
func _node_index_of(snapshot: Dictionary) -> int:
	for p in range(timeline.size() + 1):
		if _node_snapshot(p) == snapshot:
			return p
	return -1


## タイムラインの位置 from から打ったショットを足す(from より先は捨てる)。足したショットを返す。
func _append_step(from: int, snapshot: Dictionary, data: ShotData, trails: Dictionary, fouls: Array) -> Dictionary:
	timeline.resize(from)
	_live_steps = mini(_live_steps, from)
	var step: Dictionary = {"snapshot": snapshot, "data": data, "trails": trails, "fouls": fouls.duplicate(),
			"result": _game.capture_snapshot(), "live": false}
	timeline.append(step)
	return step


## 動いているショットを捨てる(結果は記録しない)。
func _cancel_flight() -> void:
	_finish_recording()
	_trails = {}
	_flight = {}


func _leave_mode() -> void:
	mode_active = false
	review_mode = false
	mode_index = 0
	timeline = []
	position = 0
	_live_steps = 0
	_trails = {}
	_recording = false
	_flight = {}
	attempts = []
	replay_step = 0
	previous_trails = {}
	_live_snapshot = {}
	_live_ui = {}
	_origin_snapshot = {}
	# 再生の速さ・一時停止はモードの中だけ
	slow_level = 0
	_physics.reset_playback()
	playback_changed.emit()


func _on_pre_shot(snapshot: Dictionary, data: ShotData) -> void:
	_trails = {}
	_recording = true
	for state in _physics.balls:
		if not state.is_pocketed:
			_trails[state.ball_id] = {"points": PackedVector2Array([state.position]), "pocketed": false}
	if mode_active:
		_pending_live = {}
		if _flight.is_empty():
			# 新しいショット: 今の位置から打つ
			_flight = {"from": position, "replay": {}}
		_flight["snapshot"] = snapshot
		_flight["data"] = data
	else:
		_pending_live = {"snapshot": snapshot, "data": data, "trails": {}, "fouls": []}


func _on_shot_evaluated(fouls: Array[NineBallRules.FoulReason]) -> void:
	_finish_recording()
	if mode_active:
		_on_attempt_evaluated(fouls)
		return
	if _pending_live.is_empty():
		return
	_pending_live["trails"] = _trails
	_pending_live["fouls"] = fouls.duplicate()
	history.push_front(_pending_live)
	if history.size() > HISTORY_SIZE:
		history.resize(HISTORY_SIZE)
	_pending_live = {}
	history_changed.emit()


func _on_attempt_evaluated(fouls: Array[NineBallRules.FoulReason]) -> void:
	if not _flight.has("snapshot"):
		_flight = {}
		return
	var from: int = int(_flight["from"])
	var replayed: Dictionary = _flight["replay"]
	var snapshot: Dictionary = _flight["snapshot"]
	var data: ShotData = _flight["data"]
	_flight = {}
	if not replayed.is_empty():
		# REPLAY: タイムライン上のそのショットの後へ移る(盤面は今の結果のまま)。
		# タイムラインから外れていたショットなら、打つ前の盤面の位置から打ち直したものとして足す
		var at: int = _index_of(replayed)
		if at < 0 and from >= 0:
			_append_step(from, replayed["snapshot"], replayed["data"], replayed["trails"], replayed["fouls"])
			at = timeline.size() - 1
		if at >= 0:
			position = at + 1
			_update_mode_index()
		_set_trails(replayed["trails"])
		return
	var step: Dictionary = _append_step(maxi(from, 0), snapshot, data, _trails, fouls)
	position = timeline.size()
	_update_mode_index()
	# 新しく打ったショット: REPLAY の遡りは最初から。モードに入ったときのショット(一番古い)は常に残す
	attempts.push_front(step)
	if attempts.size() > MAX_ATTEMPTS:
		attempts.remove_at(attempts.size() - 2)
	replay_step = 0
	_set_trails(step["trails"])


func _on_balls_reset() -> void:
	history.clear()
	_pending_live = {}
	_trails = {}
	_recording = false
	var was_active: bool = mode_active
	_leave_mode()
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
