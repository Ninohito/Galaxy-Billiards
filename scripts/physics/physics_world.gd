class_name BilliardPhysicsWorld
extends Node
## Physics World: ボールの移動・衝突・クッション・摩擦・ポケット進入判定を管理する。
## ジャンプ: 浮いているボール(BallState.height > 0)は重力で落ち、台で跳ねる。浮いている間はクロスの摩擦がなく、ポケットにも落ちない。
##   クッションには高さによらず当たる(台の外へは飛ばない。簡易化)。球どうしは高さを入れた3次元で当たる(BallCollision.resolve_3d)。
## 固定時間刻み(120Hz)で更新し、描画FPSに依存しない。
## ルール判定は行わない。ポケットへの進入は ball_pocketed シグナルで通知するのみ。

## ボールがポケットに入ったときに発行する(ルール側が購読する)。
signal ball_pocketed(ball_id: int)
## 2球が接近衝突したときに発行する(ルール側が購読する)。
signal balls_collided(ball_a_id: int, ball_b_id: int)
## 動いているボールがある間、固定刻みを1回進めるたびに発行する(軌跡の記録などの読み取り用)。
signal stepped
## 当たりの強さの通知(音など表示側の読み取り用。ルールは使わない)。speed: 当たる向きの速さ(px/s)。
## 2球が当たった(balls_collided と同じ時に出る。speed は近づく速さ)。
signal ball_hit(ball_a_id: int, ball_b_id: int, speed: float)
## クッション・ツノに当たった(speed は反射で変わった速度の大きさ)。
signal cushion_hit(ball_id: int, speed: float)
## ポケットに落ちた(ball_pocketed と同じ時に出る。speed は落ちる直前の速さ)。
signal pocket_entered(ball_id: int, speed: float)
## 浮いていたボールが台に着いた(speed は落ちてきた速さ)。
signal ball_landed(ball_id: int, speed: float)

const FIXED_DT: float = 1.0 / 120.0
## 描画が遅れたときに1フレームで進める最大ステップ数(超えた分は捨てる)。
const MAX_STEPS_PER_FRAME: int = 8
## これより弱いクッションへの当たりは cushion_hit を出さない(押し付けられたまま転がっているときなど)。
const CUSHION_HIT_MIN_SPEED: float = 8.0 * TableGeometry.WORLD_SCALE
## 1サブステップで1球が動く最大距離(ボール半径に対する比)。すり抜け防止と、衝突位置の精度のため。
## 小さいほど照準線の予測と実際の衝突のずれが減る(0.5 だと的球の向きが数度ずれる)。
const MAX_MOVE_RATIO: float = 0.1
const MAX_SUBSTEPS: int = 24  # ブレイクキューの最高速(約1200px/s)でも MAX_MOVE_RATIO を守れる数
## 保険の判定: 落ちる深さに、さらにこれだけ外へ出たら落ちた扱いにする(px)。
const OUT_OF_FIELD_EXTRA: float = 4.0 * TableGeometry.WORLD_SCALE
## 同じ瞬間の接触とみなす、接触し始めた時刻の差(秒)。実際の球どうしの衝突が続く時間(約0.2〜0.3ミリ秒)の目安。
## この間に重なって起きた接触は、まとめて同時に解く(BallCollision.resolve_group)。暫定値。
const SIMULTANEOUS_WINDOW: float = 0.00025
## ジャンプ(段階③): 重力の加速度(px/s^2)。実物の 9.8m/s^2 を、球の直径(57mm = 縮尺1.0で12px)に合わせた値。
const GRAVITY: float = 2060.0 * TableGeometry.WORLD_SCALE
## 浮いていたボールが台に着いたとき、跳ね返る速さの割合と、これより遅ければ跳ねずに止まる上向きの速さ(px/s)。暫定値。
const LANDING_RESTITUTION: float = 0.5
const LANDING_SETTLE_SPEED: float = 40.0 * TableGeometry.WORLD_SCALE

var balls: Array[BallState] = []
## 再生の速さ(REFRAIN の SLOW。1 = 等速)。固定刻みの大きさは変えず、1フレームに進める刻みの数だけが変わるので、結果は同じ。
var playback_scale: float = 1.0
## 一時停止(REFRAIN の STEP)。止まっている間は request_step の分だけ等速で進む。
var playback_paused: bool = false
## 一時停止中に、まだ進める時間(秒)。
var _step_budget: float = 0.0

var _accumulator: float = 0.0
var _pockets: Array[PocketShape] = RailGeometry.build_pockets()
var _rails: Array[RailCapsule] = RailGeometry.build_capsules()
## ポケット判定を速くするため、各ポケットの値を配列に写しておく(判定は PocketShape.should_drop と同じ式。
## 関数呼び出しを省くだけで結果は変わらない)。
var _pocket_centers: PackedVector2Array = PackedVector2Array()
var _pocket_outwards: PackedVector2Array = PackedVector2Array()
var _pocket_laterals: PackedVector2Array = PackedVector2Array()
var _pocket_half_widths: PackedFloat64Array = PackedFloat64Array()


func _init() -> void:
	for pocket in _pockets:
		_pocket_centers.append(pocket.mouth_center)
		_pocket_outwards.append(pocket.outward)
		_pocket_laterals.append(pocket.outward.orthogonal())
		_pocket_half_widths.append(pocket.mouth_half_width)


## 物理演算の対象ボールを設定する(状態は呼び出し側と共有する)。
func setup(states: Array[BallState]) -> void:
	balls = states
	_accumulator = 0.0


func _process(delta: float) -> void:
	var dt: float = delta * playback_rate()
	if playback_paused:
		dt = minf(dt, _step_budget)
		_step_budget -= dt
	_accumulator += dt
	var steps: int = 0
	while _accumulator >= FIXED_DT and steps < MAX_STEPS_PER_FRAME:
		step(FIXED_DT)
		_accumulator -= FIXED_DT
		steps += 1
	if steps >= MAX_STEPS_PER_FRAME:
		_accumulator = 0.0


## 今の進み方(実時間1秒あたりに進む時間)。一時停止中は、コマ送りの残りがあれば 1、無ければ 0。
func playback_rate() -> float:
	if playback_paused:
		return 1.0 if _step_budget > 0.0 else 0.0
	return playback_scale


## 表示側(落ちる動きなど)が使う、このフレームに進んだとみなす時間(秒)。
func display_delta(delta: float) -> float:
	return delta * playback_rate()


## 一時停止する / 再開する(コマ送りの残りは捨てる)。
func set_paused(value: bool) -> void:
	playback_paused = value
	_step_budget = 0.0


## 一時停止中に seconds だけ進める(コマ送り)。
func request_step(seconds: float) -> void:
	_step_budget += seconds


## 等速・一時停止なしに戻す。
func reset_playback() -> void:
	playback_scale = 1.0
	playback_paused = false
	_step_budget = 0.0


## 固定時間 dt だけ進める。速いボールがすり抜けないよう内部で分割する。
func step(dt: float) -> void:
	if not is_any_moving():
		return
	var max_speed: float = _get_max_speed()
	var max_move: float = TableGeometry.BALL_RADIUS * MAX_MOVE_RATIO
	var substeps: int = clampi(ceili(max_speed * dt / max_move), 1, MAX_SUBSTEPS)
	var sub_dt: float = dt / float(substeps)
	for _i in range(substeps):
		_substep(sub_dt)
	stepped.emit()


func get_ball(ball_id: int) -> BallState:
	for state in balls:
		if state.ball_id == ball_id:
			return state
	return null


## 指定ボールの速度と回転を設定する(ショットの初速付与など。呼び出すのはShot Controller側)。
## spin は縦回転(BallState.spin、px/s)、side_spin は横回転(BallState.side_spin、px/s)。
## vertical_velocity は上向きの速さ(px/s。ジャンプショット)。
func set_ball_velocity(ball_id: int, velocity: Vector2, spin: Vector2 = Vector2.ZERO, side_spin: float = 0.0,
		vertical_velocity: float = 0.0) -> void:
	var state: BallState = get_ball(ball_id)
	if state != null and not state.is_pocketed:
		state.velocity = velocity
		state.spin = spin
		state.side_spin = side_spin
		state.vertical_velocity = vertical_velocity


## 盤上に動いている(または回転が残っている)ボールがあるか。
func is_any_moving() -> bool:
	for state in balls:
		if not state.is_pocketed and (state.velocity != Vector2.ZERO or state.spin != Vector2.ZERO
				or state.side_spin != 0.0 or state.is_airborne()):
			return true
	return false


func _get_max_speed() -> float:
	var max_speed: float = 0.0
	for state in balls:
		if not state.is_pocketed:
			max_speed = maxf(max_speed, state.velocity.length() + absf(state.vertical_velocity))
	return max_speed


func _substep(sub_dt: float) -> void:
	# 1. 移動(向きは回転 spin・side_spin の分だけ回す。転がっていれば移動量と同じ)
	for state in balls:
		if not state.is_pocketed:
			state.position += state.velocity * sub_dt
			BallRotation.roll(state, state.spin * sub_dt)
			BallRotation.twist(state, state.side_spin * sub_dt)
			if state.is_airborne():
				_fly(state, sub_dt)
	# 2. ボール同士の衝突(同一サブステップ内の複数接触を安定順序で処理・通知する)
	_resolve_ball_collisions()
	# 3. ポケット判定(クッションより先に行う。口の線を十分に越えたボール、または口の上で遅くなったボールは落ちる)
	for state in balls:
		if not state.is_pocketed and state.height <= 0.0:
			_check_pocket(state)
	# 4. クッション・ツノ(ジョー)との衝突。ツノに当たれば、その形に応じて反射する
	for state in balls:
		if not state.is_pocketed:
			var before: Vector2 = state.velocity
			if CushionCollision.resolve(state, _rails, TableGeometry.PLAYFIELD_SIZE):
				var change: float = (state.velocity - before).length()
				if change >= CUSHION_HIT_MIN_SPEED:
					cushion_hit.emit(state.ball_id, change)
			_check_out_of_field(state)
	# 5. 摩擦(滑り → 転がり)。浮いている間はクロスに触れないので効かない
	for state in balls:
		if not state.is_pocketed and state.height <= 0.0:
			FrictionModel.apply(state, sub_dt)
	# 6. 縁で遅くなった(止まった)ボールも落とす(止まると次の刻みが来ないので、摩擦の後にも見る)。
	#    摩擦は位置を変えないので、3. の後で新しく落ちうるのは縁の判定(遅いとき)だけ。速いボールは見なくてよい
	#    (境目の丸めで判定が変わらないよう、少しだけ広めに通す。通した後の判定は _check_pocket の中で厳密に行う)
	var lip_speed_sq: float = TableGeometry.POCKET_LIP_FALL_SPEED * TableGeometry.POCKET_LIP_FALL_SPEED * 1.001
	for state in balls:
		if not state.is_pocketed and state.height <= 0.0 and state.velocity.length_squared() <= lip_speed_sq:
			_check_pocket(state)


func _resolve_ball_collisions() -> void:
	var contacts: Array[Dictionary] = []
	var airborne: Array = []
	for i in range(balls.size()):
		var a: BallState = balls[i]
		if a.is_pocketed:
			continue
		for j in range(i + 1, balls.size()):
			var b: BallState = balls[j]
			if b.is_pocketed:
				continue
			var min_dist: float = a.radius + b.radius
			if a.position.distance_squared_to(b.position) >= min_dist * min_dist:
				continue
			# どちらかが浮いていれば高さも入れて別に解く(台の上の球どうしの処理は変えない)
			if a.is_airborne() or b.is_airborne():
				airborne.append([a, b])
				continue
			var lead: float = BallCollision.get_approach_lead(a, b)
			contacts.append({
				"a": a,
				"b": b,
				"lead": lead,
				"low_id": mini(a.ball_id, b.ball_id),
				"high_id": maxi(a.ball_id, b.ball_id),
			})
	for pair in airborne:
		var pa: BallState = pair[0]
		var pb: BallState = pair[1]
		var hit_speed: float = BallCollision.resolve_3d(pa, pb)
		if hit_speed > 0.0:
			balls_collided.emit(pa.ball_id, pb.ball_id)
			ball_hit.emit(pa.ball_id, pb.ball_id, hit_speed)
	if contacts.is_empty():
		return
	if contacts.size() > 1:
		contacts.sort_custom(_compare_contacts)
	# 接触の早い順に解く。SIMULTANEOUS_WINDOW 内に始まった接触はまとめて同時に解く(BallCollision.resolve_group)
	var i: int = 0
	while i < contacts.size():
		var group_end: int = i + 1
		var lead: float = contacts[i]["lead"]
		if lead >= 0.0:
			while group_end < contacts.size() and _is_same_moment(lead, contacts[group_end]["lead"]):
				group_end += 1
		if group_end - i == 1:
			var a: BallState = contacts[i]["a"]
			var b: BallState = contacts[i]["b"]
			var approaching: bool = BallCollision.get_approach_lead(a, b) >= 0.0
			var closing: float = _closing_speed(a, b)
			if BallCollision.resolve(a, b) and approaching:
				balls_collided.emit(a.ball_id, b.ball_id)
				ball_hit.emit(a.ball_id, b.ball_id, closing)
		else:
			_resolve_simultaneous(contacts.slice(i, group_end))
		i = group_end


## lead は「どれだけ前に接触し始めたか」(秒、大きいほど早い)。グループの最初の接触から窓の中なら同時。
func _is_same_moment(first_lead: float, lead: float) -> bool:
	return lead >= 0.0 and first_lead - lead <= SIMULTANEOUS_WINDOW


func _resolve_simultaneous(group: Array) -> void:
	var pairs: Array = []
	for entry in group:
		var a: BallState = entry["a"]
		var b: BallState = entry["b"]
		# 前の組を解いたことで、もう近づいていない組は重なりの補正だけにする
		if BallCollision.get_approach_lead(a, b) >= 0.0:
			pairs.append([a, b])
		else:
			BallCollision.separate(a, b)
	var closing: Array[float] = []
	for pair in pairs:
		closing.append(_closing_speed(pair[0], pair[1]))
	if pairs.size() == 1:
		BallCollision.resolve(pairs[0][0], pairs[0][1])
	elif pairs.size() > 1:
		BallCollision.resolve_group(pairs)
	for k in range(pairs.size()):
		var a: BallState = pairs[k][0]
		var b: BallState = pairs[k][1]
		balls_collided.emit(a.ball_id, b.ball_id)
		ball_hit.emit(a.ball_id, b.ball_id, closing[k])


## 2球が中心を結ぶ向きに近づく速さ(離れていれば0)。
func _closing_speed(a: BallState, b: BallState) -> float:
	var offset: Vector2 = b.position - a.position
	if offset.length_squared() < 0.000001:
		return (a.velocity - b.velocity).length()
	return maxf((a.velocity - b.velocity).dot(offset.normalized()), 0.0)


func _compare_contacts(x: Dictionary, y: Dictionary) -> bool:
	var lx: float = x["lead"]
	var ly: float = y["lead"]
	if not is_equal_approx(lx, ly):
		return lx > ly
	if x["low_id"] != y["low_id"]:
		return x["low_id"] < y["low_id"]
	return x["high_id"] < y["high_id"]


func _check_pocket(state: BallState) -> void:
	var speed: float = state.velocity.length()
	var lip_ok: bool = speed <= TableGeometry.POCKET_LIP_FALL_SPEED
	for i in range(_pocket_centers.size()):
		# PocketShape.should_drop と同じ判定: 口の線から DROP_DEPTH 以上奥、または(遅ければ)口の線を越えて口の幅の内側
		var rel: Vector2 = state.position - _pocket_centers[i]
		var depth: float = rel.dot(_pocket_outwards[i])
		if depth >= TableGeometry.POCKET_DROP_DEPTH or (
				lip_ok and depth > 0.0 and absf(rel.dot(_pocket_laterals[i])) <= _pocket_half_widths[i]):
			state.is_pocketed = true
			state.velocity = Vector2.ZERO
			state.spin = Vector2.ZERO
			state.side_spin = 0.0
			state.height = 0.0
			state.vertical_velocity = 0.0
			ball_pocketed.emit(state.ball_id)
			pocket_entered.emit(state.ball_id, speed)
			return


## 浮いているボールを上下に動かす(重力・台で跳ねる)。台に着いた瞬間に ball_landed を出す。
func _fly(state: BallState, sub_dt: float) -> void:
	state.vertical_velocity -= GRAVITY * sub_dt
	state.height += state.vertical_velocity * sub_dt
	if state.height > 0.0:
		return
	state.height = 0.0
	if state.vertical_velocity >= 0.0:
		return
	var impact: float = -state.vertical_velocity
	state.vertical_velocity = impact * LANDING_RESTITUTION
	if state.vertical_velocity < LANDING_SETTLE_SPEED:
		state.vertical_velocity = 0.0
	ball_landed.emit(state.ball_id, impact)


## 保険: 落ちる深さを越えても落ちなかったボールが、台の外へ大きくはみ出した場合は、
## ポケットに落ちたものとして扱う(通常は POCKET_DROP_DEPTH の判定が先に働く)。
func _check_out_of_field(state: BallState) -> void:
	var size: Vector2 = TableGeometry.PLAYFIELD_SIZE
	var margin: float = TableGeometry.POCKET_DROP_DEPTH + OUT_OF_FIELD_EXTRA
	if state.position.x < -margin or state.position.x > size.x + margin \
			or state.position.y < -margin or state.position.y > size.y + margin:
		var speed: float = state.velocity.length()
		state.is_pocketed = true
		state.velocity = Vector2.ZERO
		state.spin = Vector2.ZERO
		state.side_spin = 0.0
		state.height = 0.0
		state.vertical_velocity = 0.0
		ball_pocketed.emit(state.ball_id)
		pocket_entered.emit(state.ball_id, speed)
