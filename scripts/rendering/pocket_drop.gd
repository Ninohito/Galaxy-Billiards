class_name PocketDrop
extends RefCounted
## ボールがポケットに落ちる動き(表示のみ)。物理では落ちた瞬間に is_pocketed になって止まるが、
## 表示ではそこから DURATION 秒かけて、入ってきた向きに少し転がり込みながら穴の奥へ寄り、沈んで消える。
## 2D(BallRenderer)と3D(TableView3D)が同じ動きを使う。物理状態は変更しない。

const DURATION: float = 0.42
## 穴の奥の目標: 口の中央から、ジョーの長さのこの割合だけ奥。
const TARGET_DEPTH_RATIO: float = 0.55
## 入ってきた速さを、動きの最初にどれだけ引き継ぐか(落ちる前に動いていた向きへ少し進む)。
const CARRY_TIME: float = 0.06
## 2Dで沈んだときの大きさと明るさ(穴の奥で小さく暗く見える)。
const SINK_SCALE_2D: float = 0.6
const SINK_BRIGHTNESS_2D: float = 0.15
## 縁を越えて倒れ込む回転(沈みきるまでに、穴の奥へ向かってこの角度だけ前に転がる。ラジアン)。
## 実際の回転に忠実である必要はない(見た目用)。表示上の移動による転がりに上乗せする。
const TIP_OVER_ANGLE: float = PI * 0.9

static var _pockets: Array[PocketShape] = []


## 一番近いポケット(口の中央が近いもの)。
static func nearest_pocket(position: Vector2) -> PocketShape:
	if _pockets.is_empty():
		_pockets = RailGeometry.build_pockets()
	var best: PocketShape = _pockets[0]
	for pocket in _pockets:
		if pocket.mouth_center.distance_squared_to(position) < best.mouth_center.distance_squared_to(position):
			best = pocket
	return best


## 落ちる動きの、時刻 t(秒)での位置(プレイフィールド座標)と沈み具合(0 = 台の高さ 〜 1 = 穴の底)。
## start: 落ちた位置、velocity: 落ちる直前の速度(表示側で見積もった値)。
static func sample(start: Vector2, velocity: Vector2, t: float) -> Dictionary:
	var pocket: PocketShape = nearest_pocket(start)
	var u: float = clampf(t / DURATION, 0.0, 1.0)
	# 入ってきた向きへ少し進んだ点を経由して、穴の奥へ(2次ベジェ)
	var carry: Vector2 = start + velocity.limit_length(400.0 * TableGeometry.WORLD_SCALE) * CARRY_TIME
	var target: Vector2 = pocket.mouth_center + pocket.outward * (TableGeometry.JAW_LENGTH * TARGET_DEPTH_RATIO)
	var e: float = 1.0 - pow(1.0 - u, 2.0)  # 最初は速く、奥で止まる
	var pos: Vector2 = start * ((1.0 - e) * (1.0 - e)) + carry * (2.0 * (1.0 - e) * e) + target * (e * e)
	var sink: float = u * u  # 縁を越えてから加速して沈む
	return {"position": pos, "sink": sink, "done": u >= 1.0}


## 向き orientation を、画面上の移動 move(転がり)と、horizontal 方向へ angle だけ倒れ込む回転の分だけ回す。
## 座標系は BallRotation と同じ(X=右, Y=上, Z=手前。画面のYは下向き)。
static func rotate(orientation: Basis, move: Vector2, tip_direction: Vector2, tip_angle: float) -> Basis:
	var basis: Basis = orientation
	var r: float = TableGeometry.BALL_RADIUS
	var dist: float = move.length()
	if dist > 0.0:
		basis = Basis(Vector3(move.y, move.x, 0.0) / dist, dist / r) * basis
	if absf(tip_angle) > 0.0 and tip_direction.length_squared() > 0.0:
		var d: Vector2 = tip_direction.normalized()
		basis = Basis(Vector3(d.y, d.x, 0.0), tip_angle) * basis
	return basis.orthonormalized()


## ボール1個ぶんの落ちる動きを追う(表示側が毎フレーム update を呼ぶ)。
## 向きは落ちた瞬間の向きから、表示上の移動ぶん転がり、縁を越えて穴の奥へ倒れ込むように回る(TIP_OVER_ANGLE)。
## 落ちる直前の速度は、表示のフレームごとの位置の変化から見積もる(物理は落ちた瞬間に速度を0にするため)。
## 盤面を戻したとき(REFRAIN・R)に is_pocketed が変わっても、位置が飛んでいれば動きは出さない。
class Tracker:
	extends RefCounted

	## これより大きく位置が飛んだら、落ちたのではなく盤面を戻したとみなす(1フレームで動ける距離より十分大きい)。
	const TELEPORT_DISTANCE: float = 40.0 * TableGeometry.WORLD_SCALE

	var _initialized: bool = false
	var _was_pocketed: bool = false
	var _last_position: Vector2 = Vector2.ZERO
	var _velocity: Vector2 = Vector2.ZERO
	var _active: bool = false
	var _time: float = 0.0
	var _start: Vector2 = Vector2.ZERO
	var _shown_position: Vector2 = Vector2.ZERO
	var _shown_sink: float = 0.0
	var _orientation: Basis = Basis.IDENTITY
	var _tip_direction: Vector2 = Vector2.ZERO

	## 戻り値: { "visible": bool, "position": Vector2, "sink": float(0〜1), "orientation": Basis }。
	func update(state: BallState, delta: float) -> Dictionary:
		if not _initialized:
			_initialized = true
			_was_pocketed = state.is_pocketed
			_last_position = state.position
		if not state.is_pocketed:
			if delta > 0.0:
				_velocity = (state.position - _last_position) / delta
			_last_position = state.position
			_was_pocketed = false
			_active = false
			return {"visible": true, "position": state.position, "sink": 0.0, "orientation": state.orientation}
		if not _was_pocketed:
			_was_pocketed = true
			if state.position.distance_to(_last_position) <= TELEPORT_DISTANCE:
				_active = true
				_time = 0.0
				_start = state.position
				_shown_position = state.position
				_shown_sink = 0.0
				_orientation = state.orientation
				_tip_direction = PocketDrop.nearest_pocket(state.position).outward
		if not _active:
			return {"visible": false, "position": state.position, "sink": 1.0, "orientation": state.orientation}
		_time += delta
		var s: Dictionary = PocketDrop.sample(_start, _velocity, _time)
		var pos: Vector2 = s["position"]
		var sink: float = s["sink"]
		_orientation = PocketDrop.rotate(_orientation, pos - _shown_position, _tip_direction,
				(sink - _shown_sink) * PocketDrop.TIP_OVER_ANGLE)
		_shown_position = pos
		_shown_sink = sink
		if s["done"]:
			_active = false
		return {"visible": not s["done"], "position": pos, "sink": sink, "orientation": _orientation}

	func is_animating() -> bool:
		return _active
