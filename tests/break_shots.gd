extends SceneTree
## ブレイクの確認(ヘッドレス)。まっすぐのブレイクと、サイドブレイク(ヘッドストリング上で手球を横にずらす)を
## キューの種類・強さ・撞点の縦を変えて打ち、入った球・スクラッチ・ルール判定・停止までの時間を見る。
## 各パターンは照準を少しずつずらして JITTER_COUNT 回打つ(結果のばらつきを見るため)。
## 問題(すり抜け・NaN・台の外・止まらない・静止時の重なり)があれば problems に数える。
## 実行: <Godot> --headless --path . -s res://tests/break_shots.gd

const JITTER_DEG: Array[float] = [-0.4, -0.2, 0.0, 0.2, 0.4]
const MAX_STEPS: int = 120 * 30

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
		["side-rail T", Vector2(head.x, TableGeometry.BALL_RADIUS + 10.0)],
		["side-rail B", Vector2(head.x, h - TableGeometry.BALL_RADIUS - 10.0)],
		["side-near T", Vector2(head.x - 40.0, TableGeometry.BALL_RADIUS + 20.0)],
	]
	# [キュー, 強さ, 撞点の縦]
	var setups: Array = [
		[CueType.Kind.PLAY, 1.0, 0.0],  # PLAY の上限は100%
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
				var states: Array[BallState] = layout_source._create_initial_layout()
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
	layout_source.free()
	print("problems=%d" % problems)
	quit()


## まっすぐのブレイクを照準 +a / -a で打ち、結果が台の中心線で左右反転になっているか(同時衝突の処理の確認)。
## ラックは中心線に対して 2⇔3、4⇔5、6⇔7 が入れ替わる配置。
func _check_mirror(world: BilliardPhysicsWorld, layout_source: GameManager) -> int:
	var mirror_id: Dictionary = {0: 0, 1: 1, 2: 3, 3: 2, 4: 5, 5: 4, 6: 7, 7: 6, 8: 8, 9: 9}
	var h: float = TableGeometry.PLAYFIELD_SIZE.y
	var count: int = 0
	for angle in [0.2, 0.4]:
		var results: Array[Dictionary] = []
		for sign_value in [1.0, -1.0]:
			var states: Array[BallState] = layout_source._create_initial_layout()
			world.setup(states)
			var dir: Vector2 = (states[1].position - states[0].position).normalized().rotated(deg_to_rad(angle * sign_value))
			world.set_ball_velocity(0, dir * ShotController.shot_speed(2.0, CueType.Kind.BREAK))
			var steps: int = 0
			while world.is_any_moving() and steps < MAX_STEPS:
				world.step(BilliardPhysicsWorld.FIXED_DT)
				steps += 1
			var final: Dictionary = {}
			for st in states:
				final[st.ball_id] = st.position if not st.is_pocketed else Vector2(-1000.0, -1000.0)
			results.append(final)
		var worst: float = 0.0
		for id in mirror_id.keys():
			var p: Vector2 = results[0][id]
			var q: Vector2 = results[1][mirror_id[id]]
			if q.x > -999.0:
				q.y = h - q.y
			worst = maxf(worst, p.distance_to(q))
		print("mirror check +/-%.1f deg: worst mismatch %.2fpx" % [angle, worst])
		if worst > 1.0:
			count += 1
	return count


func _check(states: Array[BallState]) -> int:
	var count: int = 0
	var size: Vector2 = TableGeometry.PLAYFIELD_SIZE
	var m: float = TableGeometry.POCKET_DROP_DEPTH + 4.0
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
