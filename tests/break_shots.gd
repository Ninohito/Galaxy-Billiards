extends SceneTree
## ブレイクの確認(ヘッドレス)。まっすぐのブレイクと、サイドブレイク(ヘッドストリング上で手球を横にずらす)を
## キューの種類・強さ・撞点の縦を変えて打ち、入った球・スクラッチ・ルール判定・停止までの時間を見る。
## 各パターンは照準を少しずつずらして JITTER_COUNT 回打つ(結果のばらつきを見るため)。
## 問題(すり抜け・NaN・台の外・止まらない・静止時の重なり)があれば problems に数える。
## 実行: <Godot> --headless --path . -s res://tests/break_shots.gd

const JITTER_DEG: Array[float] = [-0.4, -0.2, 0.0, 0.2, 0.4]
const MAX_STEPS: int = 120 * 30
const MIRROR_CHECK_STEPS: int = 120

var _rules: NineBallRules = NineBallRules.new()
var _pocketed: Array[int] = []


func _init() -> void:
	var world: BilliardPhysicsWorld = BilliardPhysicsWorld.new()
	root.add_child(world)
	world.set_process(false)
	world.ball_pocketed.connect(func(id: int) -> void:
		_pocketed.append(id)
		_rules.on_ball_pocketed(id))
	world.balls_collided.connect(func(a: int, b: int) -> void: _rules.on_balls_collided(a, b))

	var head: Vector2 = TableGeometry.get_head_spot()
	var h: float = TableGeometry.PLAYFIELD_SIZE.y
	# [名前, 手球の位置]
	var positions: Array = [
		["straight", head],
		["side-mid T", Vector2(head.x, h * 0.25)],
		["side-mid B", Vector2(head.x, h * 0.75)],
		["side-rail T", Vector2(head.x, TableGeometry.BALL_RADIUS + 10.0 * TableGeometry.WORLD_SCALE)],
		["side-rail B", Vector2(head.x, h - TableGeometry.BALL_RADIUS - 10.0 * TableGeometry.WORLD_SCALE)],
		["side-near T", Vector2(head.x - 40.0 * TableGeometry.WORLD_SCALE, TableGeometry.BALL_RADIUS + 20.0 * TableGeometry.WORLD_SCALE)],
	]
	# [キュー, 強さ, 撞点の縦]
	var setups: Array = [
		[CueType.Kind.PLAY, 1.0, 0.0],  # PLAY 100%(既定の上限は125%)
		[CueType.Kind.BREAK, 1.6, 0.0],
		[CueType.Kind.BREAK, 1.8, 0.0],
		[CueType.Kind.BREAK, 2.0, 0.0],
		[CueType.Kind.BREAK, 2.0, -0.3],
	]
	var problems: int = 0
	var layout_source: GameManager = GameManager.new()
	for pos_entry in positions:
		for setup in setups:
			var kind: CueType.Kind = setup[0]
			var power: float = setup[1]
			var spin_y: float = setup[2]
			var total_in: int = 0
			var nine_in: int = 0
			var scratches: int = 0
			var legal_first: int = 0
			var max_time: float = 0.0
			var detail: String = ""
			for jitter in JITTER_DEG:
				# 本番と同じ不揃いのラック(結果が毎回変わらないよう種は固定)
				var states: Array[BallState] = layout_source._create_initial_layout(
						GameManager.RACK_JITTER, JITTER_DEG.find(jitter))
				states[0].position = pos_entry[1]
				world.setup(states)
				_rules.reset()
				_rules.begin_shot(states)
				_pocketed.clear()
				var one: BallState = world.get_ball(1)
				var dir: Vector2 = (one.position - states[0].position).normalized().rotated(deg_to_rad(jitter))
				var v: Vector2 = dir * ShotController.shot_speed(power, kind)
				world.set_ball_velocity(0, v, ShotController.spin_for(v, spin_y))
				var steps: int = 0
				while world.is_any_moving() and steps < MAX_STEPS:
					world.step(BilliardPhysicsWorld.FIXED_DT)
					steps += 1
					problems += _check(states)
				if world.is_any_moving():
					problems += 1
					print("  NOT STOPPED")
				problems += _check_rest_overlap(states)
				var fouls: Array[NineBallRules.FoulReason] = _rules.finish_shot()
				var objects_in: int = _pocketed.filter(func(id: int) -> bool: return id != 0).size()
				total_in += objects_in
				if 9 in _pocketed:
					nine_in += 1
				if 0 in _pocketed:
					scratches += 1
				if not NineBallRules.FoulReason.WRONG_FIRST_CONTACT in fouls \
						and not NineBallRules.FoulReason.NO_BALL_CONTACT in fouls:
					legal_first += 1
				max_time = maxf(max_time, float(steps) / 120.0)
				detail += " %d%s" % [objects_in, "S" if 0 in _pocketed else ""]
			print("%-12s %-5s %3d%% y%+.1f v0=%4dpx/s | balls in(avg) %.1f [%s] 9-in %d scratch %d first-hit-ok %d/%d  stop<=%.1fs" % [
				pos_entry[0], CueType.display_name(kind), roundi(power * 100.0), spin_y,
				roundi(ShotController.shot_speed(power, kind)),
				float(total_in) / float(JITTER_DEG.size()), detail.strip_edges(), nine_in, scratches,
				legal_first, JITTER_DEG.size(), max_time])
	problems += _check_mirror(world, layout_source)
	problems += _check_rack_jitter(world, layout_source)
	layout_source.free()
	print("problems=%d" % problems)
	quit()


## まっすぐのブレイクを照準 +a / -a で打ち、結果が台の中心線で左右反転になっているか(同時衝突の処理の確認)。
## ラックは中心線に対して 2⇔3、4⇔5、6⇔7 が入れ替わる配置。
## 判定は打ってから MIRROR_CHECK_STEPS(1秒)後の位置で行う。止まるまで待つと、クッションに何度も当たるうちに
## 計算の丸めの差が数px に広がる(ポケットを狭めてから顕著)ため、止まった位置のずれは参考として表示するだけ。
func _check_mirror(world: BilliardPhysicsWorld, layout_source: GameManager) -> int:
	var mirror_id: Dictionary = {0: 0, 1: 1, 2: 3, 3: 2, 4: 5, 5: 4, 6: 7, 7: 6, 8: 8, 9: 9}
	var h: float = TableGeometry.PLAYFIELD_SIZE.y
	var count: int = 0
	for angle in [0.2, 0.4]:
		var results: Array[Dictionary] = []
		for sign_value in [1.0, -1.0]:
			var states: Array[BallState] = layout_source._create_initial_layout(0.0)  # 完全に揃ったラック
			world.setup(states)
			var dir: Vector2 = (states[1].position - states[0].position).normalized().rotated(deg_to_rad(angle * sign_value))
			world.set_ball_velocity(0, dir * ShotController.shot_speed(2.0, CueType.Kind.BREAK))
			var steps: int = 0
			var early: Dictionary = {}
			while world.is_any_moving() and steps < MAX_STEPS:
				world.step(BilliardPhysicsWorld.FIXED_DT)
				steps += 1
				if steps == MIRROR_CHECK_STEPS:
					early = _positions_of(states)
			if early.is_empty():
				early = _positions_of(states)
			results.append({"early": early, "final": _positions_of(states)})
		var worst: float = _mirror_mismatch(results[0]["early"], results[1]["early"], mirror_id, h)
		var worst_rest: float = _mirror_mismatch(results[0]["final"], results[1]["final"], mirror_id, h)
		print("mirror check +/-%.1f deg: worst mismatch %.2fpx after 1s (at rest %.2fpx, info only)" % [angle, worst, worst_rest])
		if worst > 1.0:
			count += 1
	return count


func _positions_of(states: Array[BallState]) -> Dictionary:
	var out: Dictionary = {}
	for st in states:
		out[st.ball_id] = st.position if not st.is_pocketed else Vector2(-1000.0, -1000.0)
	return out


func _mirror_mismatch(a: Dictionary, b: Dictionary, mirror_id: Dictionary, h: float) -> float:
	var worst: float = 0.0
	for id in mirror_id.keys():
		var p: Vector2 = a[id]
		var q: Vector2 = b[mirror_id[id]]
		if q.x > -999.0:
			q.y = h - q.y
		worst = maxf(worst, p.distance_to(q))
	return worst


## 不揃いのラック(GameManager.RACK_JITTER)で、手球・照準ともに初期位置のまっすぐなブレイクを打つ。
## 完全に揃ったラック(perfect)ではほぼ左右対称に散る(計算の丸め程度のずれ。止まった位置で数px)。
## 不揃いなら目に見えて非対称になり(JITTER_MIN_ASYMMETRY 以上)、ラックごとに結果が変わることを確認する。
## 非対称の度合い = 止まった位置を中心線で反転した自分自身とのずれ(番号 2⇔3 などを入れ替えて比べる)の最大値。
## 片方だけポケットに落ちた組は除く(落ちたかどうかは丸め程度の差でも変わるため)。
const JITTER_MIN_ASYMMETRY: float = 20.0 * TableGeometry.WORLD_SCALE


func _check_rack_jitter(world: BilliardPhysicsWorld, layout_source: GameManager) -> int:
	var mirror_id: Dictionary = {0: 0, 1: 1, 2: 3, 3: 2, 4: 5, 5: 4, 6: 7, 7: 6, 8: 8, 9: 9}
	var h: float = TableGeometry.PLAYFIELD_SIZE.y
	var count: int = 0
	var line: String = ""
	var finals: Array[Dictionary] = []
	for seed_value in [-2, 1, 2, 3, 4, 5, 6]:
		var jitter: float = 0.0 if seed_value < 0 else GameManager.RACK_JITTER
		var states: Array[BallState] = layout_source._create_initial_layout(jitter, maxi(seed_value, 0))
		world.setup(states)
		_pocketed.clear()
		var dir: Vector2 = (states[1].position - states[0].position).normalized()
		world.set_ball_velocity(0, dir * ShotController.shot_speed(2.0, CueType.Kind.BREAK))
		var steps: int = 0
		while world.is_any_moving() and steps < MAX_STEPS:
			world.step(BilliardPhysicsWorld.FIXED_DT)
			steps += 1
			count += _check(states)
		count += _check_rest_overlap(states)
		var final: Dictionary = {}
		for st in states:
			final[st.ball_id] = st.position if not st.is_pocketed else Vector2(-1000.0, -1000.0)
		var asym: float = 0.0
		for id in mirror_id.keys():
			var p: Vector2 = final[id]
			var q: Vector2 = final[mirror_id[id]]
			if p.x < -999.0 or q.x < -999.0:
				continue
			asym = maxf(asym, p.distance_to(Vector2(q.x, h - q.y)))
		var objects_in: int = _pocketed.filter(func(id: int) -> bool: return id != 0).size()
		line += " %s:%.0fpx/%din" % ["perfect" if seed_value < 0 else "seed%d" % seed_value, asym, objects_in]
		if seed_value >= 0:
			finals.append(final)
			if asym < JITTER_MIN_ASYMMETRY:
				count += 1
				print("  rack jitter seed %d: still nearly symmetric" % seed_value)
	# ラックごとに結果が違う(seed1 と seed2 の止まった位置が同じではない)
	var differ: bool = false
	for id in finals[0].keys():
		if (finals[0][id] as Vector2).distance_to(finals[1][id]) > 5.0 * TableGeometry.WORLD_SCALE:
			differ = true
	if not differ:
		count += 1
	print("rack jitter (straight break, asymmetry / balls in):%s  differ=%s" % [line, differ])
	return count


func _check(states: Array[BallState]) -> int:
	var count: int = 0
	var size: Vector2 = TableGeometry.PLAYFIELD_SIZE
	var m: float = TableGeometry.POCKET_DROP_DEPTH + BilliardPhysicsWorld.OUT_OF_FIELD_EXTRA
	for s in states:
		if s.is_pocketed:
			continue
		if is_nan(s.position.x) or is_nan(s.position.y) or is_nan(s.spin.x):
			count += 1
		elif s.position.x < -m or s.position.y < -m or s.position.x > size.x + m or s.position.y > size.y + m:
			count += 1
	return count


func _check_rest_overlap(states: Array[BallState]) -> int:
	var count: int = 0
	for i in range(states.size()):
		for j in range(i + 1, states.size()):
			var a: BallState = states[i]
			var b: BallState = states[j]
			if a.is_pocketed or b.is_pocketed:
				continue
			if a.position.distance_to(b.position) < a.radius + b.radius - 0.5:
				count += 1
	return count
