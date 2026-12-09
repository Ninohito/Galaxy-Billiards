extends SceneTree
## ジャンプ(段階③)の確認(ヘッドレス)。
##  - 水平に撞けば跳ばない。JUMP キューを立てて撞くと跳び、高く立てるほど高く跳ぶ。PLAY を立てても少ししか跳ばない。
##  - 浮いている間はクロスの摩擦がなく、台の速さは変わらない。台に着くと跳ねて、やがて台の上に戻る(ball_landed)。
##  - 手前の球を跳び越えて奥の球に当たる(水平に撞くと手前の球に当たる)。
##  - 道を塞がれたとき: 的球が手前の球の6直径以上奥なら、手前の球までの距離(1.5〜12直径)によらず、
##    強さと角度を選べば跳び越えて直接当てられる(クッションから戻って当てたものは数えない)。100% で跳べるのは近い球だけ。ゲームの中(main.tscn)で跳び越えて当てたショットはファウルにならない。
##  - ランダムなジャンプショット(浮いた球が他の球の上に落ちることもある)で、NaN・すり抜け・止まらない・静止時の重なりがない。
##  - 同じショットは同じ結果(決定的)。JUMP キューはラックを組むと 30° 立ててあり、カメラは引いて見る。
## 実行: <Godot> --headless --path . -s res://tests/jump_shots.gd

const RANDOM_SHOTS: int = 200

var _problems: int = 0
var _world: BilliardPhysicsWorld


func _init() -> void:
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	print("%s %s" % ["ok  " if ok else "FAIL", label])
	if not ok:
		_problems += 1


func _frames(count: int) -> void:
	for i in range(count):
		await process_frame


func _run() -> void:
	_world = BilliardPhysicsWorld.new()
	root.add_child(_world)
	_world.set_process(false)
	_heights()
	_flight()
	_jump_over()
	_blocked_paths()
	_random_soak()
	_world.queue_free()
	await _ui_checks()
	await _game_jump()
	print("problems=%d" % _problems)
	quit()


func _shoot(states: Array[BallState], aim: Vector2, power: float, elevation: float, kind: CueType.Kind) -> void:
	_world.setup(states)
	var shot: Dictionary = ShotController.shot_state(aim, power, 0.0, 0.0, elevation, kind)
	_world.set_ball_velocity(0, shot["velocity"], shot["spin"], shot["side_spin"], shot["vertical_velocity"])


## 手球だけを撞いて、いちばん高く上がった高さ(px)を返す。
func _max_height(power: float, elevation: float, kind: CueType.Kind) -> float:
	var cue: BallState = BallState.new(0, TableGeometry.PLAYFIELD_SIZE * Vector2(0.2, 0.5))
	var states: Array[BallState] = [cue]
	_shoot(states, Vector2.RIGHT, power, elevation, kind)
	var top: float = 0.0
	var steps: int = 0
	while _world.is_any_moving() and steps < 120 * 20:
		_world.step(BilliardPhysicsWorld.FIXED_DT)
		top = maxf(top, cue.height)
		steps += 1
	return top


func _heights() -> void:
	var d: float = TableGeometry.BALL_RADIUS * 2.0
	var line: String = "max height (ball diameters):"
	var results: Dictionary = {}
	for setup in [[CueType.Kind.JUMP, 0.0], [CueType.Kind.JUMP, 30.0], [CueType.Kind.JUMP, 45.0], [CueType.Kind.JUMP, 60.0],
			[CueType.Kind.PLAY, 45.0], [CueType.Kind.PLAY, 80.0]]:
		var top: float = _max_height(CueType.default_power_limit(setup[0]), setup[1], setup[0])
		results[setup] = top
		line += "  %s %d deg:%.2f" % [CueType.display_name(setup[0]), setup[1], top / d]
	print(line)
	_check(results[[CueType.Kind.JUMP, 0.0]] == 0.0, "a level cue does not jump")
	_check(results[[CueType.Kind.JUMP, 30.0]] < results[[CueType.Kind.JUMP, 45.0]]
			and results[[CueType.Kind.JUMP, 45.0]] < results[[CueType.Kind.JUMP, 60.0]], "the steeper the cue, the higher the jump")
	_check(results[[CueType.Kind.JUMP, 60.0]] > d, "JUMP at full power and 60 deg rises over a ball diameter")
	_check(results[[CueType.Kind.PLAY, 80.0]] < TableGeometry.BALL_RADIUS, "a raised PLAY cue only hops a little")


func _flight() -> void:
	var cue: BallState = BallState.new(0, TableGeometry.PLAYFIELD_SIZE * Vector2(0.2, 0.5))
	var states: Array[BallState] = [cue]
	var landings: Array[float] = []
	var on_land: Callable = func(_id: int, speed: float) -> void: landings.append(speed)
	_world.ball_landed.connect(on_land)
	_shoot(states, Vector2.RIGHT, 1.5, 60.0, CueType.Kind.JUMP)
	var launch: Vector2 = cue.velocity
	var steady: bool = true
	var below: bool = false
	var steps: int = 0
	while _world.is_any_moving() and steps < 120 * 20:
		var was_flying: bool = landings.is_empty()
		_world.step(BilliardPhysicsWorld.FIXED_DT)
		steps += 1
		if was_flying and landings.is_empty() and not cue.velocity.is_equal_approx(launch):
			steady = false
		below = below or cue.height < 0.0
	_world.ball_landed.disconnect(on_land)
	print("landings: %d  speeds %s" % [landings.size(), str(landings.map(func(v: float) -> int: return roundi(v)))])
	_check(steady, "in the air the speed along the table does not change (no cloth friction)")
	_check(landings.size() >= 2 and landings[1] < landings[0], "lands, bounces lower, and lands again")
	_check(not below and cue.height == 0.0 and cue.vertical_velocity == 0.0 and not _world.is_any_moving(),
			"never below the cloth and back on the table at rest")


## 手球 → 手前の球(じゃまな球)→ 奥の球を一直線に置く。
func _jump_over() -> void:
	var r: float = TableGeometry.BALL_RADIUS
	var start: Vector2 = TableGeometry.PLAYFIELD_SIZE * Vector2(0.2, 0.5)
	for setup in [[CueType.Kind.JUMP, 60.0, 2.0, 2], [CueType.Kind.PLAY, 0.0, 1.0, 1]]:
		var cue: BallState = BallState.new(0, start)
		var blocker: BallState = BallState.new(1, start + Vector2(r * 6.0, 0.0))
		var target: BallState = BallState.new(2, start + Vector2(r * 30.0, 0.0))
		var states: Array[BallState] = [cue, blocker, target]
		var first: Array[int] = []
		var on_hit: Callable = func(a: int, b: int) -> void:
			if first.is_empty():
				first.append(b if a == 0 else a)
		_world.balls_collided.connect(on_hit)
		_shoot(states, Vector2.RIGHT, setup[2], setup[1], setup[0])
		var steps: int = 0
		while _world.is_any_moving() and steps < 120 * 20:
			_world.step(BilliardPhysicsWorld.FIXED_DT)
			steps += 1
		_world.balls_collided.disconnect(on_hit)
		var hit: int = first[0] if not first.is_empty() else -1
		_check(hit == setup[3], "%s %d deg: first ball hit is %d (expected %d)" % [
				CueType.display_name(setup[0]), setup[1], hit, setup[3]])


## 手球と手前の球(中心の距離 gap 直径)と、その behind 直径奥の的球(少し横にずらす)。
## 手球が最初に当たった球の番号を返す。先にクッションに当たったら(戻ってきて当てたもの)-1、何にも当たらなければ -1。
func _first_hit(gap: float, behind: float, power: float, elevation: float) -> int:
	var d: float = TableGeometry.BALL_RADIUS * 2.0
	var start: Vector2 = TableGeometry.PLAYFIELD_SIZE * Vector2(0.15, 0.5)
	var states: Array[BallState] = [BallState.new(0, start), BallState.new(1, start + Vector2(d * gap, 0.0)),
			BallState.new(2, start + Vector2(d * (gap + behind), d * 0.3))]
	var first: Array[int] = []
	var on_hit: Callable = func(a: int, b: int) -> void:
		if first.is_empty() and (a == 0 or b == 0):
			first.append(b if a == 0 else a)
	var on_cushion: Callable = func(id: int, _speed: float) -> void:
		if first.is_empty() and id == 0:
			first.append(-1)
	_world.balls_collided.connect(on_hit)
	_world.cushion_hit.connect(on_cushion)
	_shoot(states, Vector2.RIGHT, power, elevation, CueType.Kind.JUMP)
	var steps: int = 0
	while _world.is_any_moving() and steps < 120 * 30 and first.is_empty():
		_world.step(BilliardPhysicsWorld.FIXED_DT)
		steps += 1
	_world.balls_collided.disconnect(on_hit)
	_world.cushion_hit.disconnect(on_cushion)
	return first[0] if not first.is_empty() else -1


func _blocked_paths() -> void:
	var gaps: Array[float] = [1.5, 2.0, 3.0, 4.0, 6.0, 8.0, 12.0]
	var angles: Array[float] = [30.0, 40.0, 50.0, 60.0, 70.0]
	print("blocked path: angles that jump the blocker and hit the target directly")
	print("  (g = blocker centre distance, b = target behind the blocker, in diameters)")
	var unsolved: Array[String] = []
	var easy_at_100: int = 0
	for behind in [3.0, 6.0, 12.0]:
		var solvable: Dictionary = {}
		for power in [1.0, 1.5, 2.0]:
			var line: String = "  b%d JUMP %d%%:" % [behind, roundi(power * 100.0)]
			for gap in gaps:
				var ok: Array[String] = []
				for angle in angles:
					if _first_hit(gap, behind, power, angle) == 2:
						ok.append(str(roundi(angle)))
				line += "  g%s:%s" % [str(gap), ",".join(ok) if not ok.is_empty() else "-"]
				if not ok.is_empty():
					solvable[gap] = true
					if power == 1.0:
						easy_at_100 += 1
			print(line)
		for gap in gaps:
			if not solvable.has(gap) and behind >= 6.0:
				unsolved.append("b%d g%s" % [behind, str(gap)])
	_check(unsolved.is_empty(), "with the target 6+ diameters behind, every blocker distance can be jumped with some power and angle %s" % str(unsolved))
	_check(easy_at_100 <= 6, "at 100%% only close blockers can be jumped (%d cases)" % easy_at_100)


## ランダムなジャンプショット(台の上に的球を散らし、JUMP で 30°〜上限に立てて撞く)。
func _random_soak() -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 2027
	var r: float = TableGeometry.BALL_RADIUS
	var size: Vector2 = TableGeometry.PLAYFIELD_SIZE
	var issues: int = 0
	var flights: int = 0
	var ball_landings: Array[int] = [0]
	var on_land: Callable = func(_id: int, _speed: float) -> void: ball_landings[0] += 1
	_world.ball_landed.connect(on_land)
	for shot in range(RANDOM_SHOTS):
		var states: Array[BallState] = []
		for id in range(10):
			var p: Vector2 = Vector2.ZERO
			for attempt in range(100):
				p = Vector2(rng.randf_range(r * 2.0, size.x - r * 2.0), rng.randf_range(r * 2.0, size.y - r * 2.0))
				var free: bool = true
				for other in states:
					free = free and other.position.distance_to(p) > r * 2.2
				if free:
					break
			states.append(BallState.new(id, p))
		var aim: Vector2 = Vector2.from_angle(rng.randf() * TAU)
		_shoot(states, aim, rng.randf_range(0.6, CueType.default_power_limit(CueType.Kind.JUMP)),
				rng.randf_range(30.0, CueType.max_elevation(CueType.Kind.JUMP)), CueType.Kind.JUMP)
		if states[0].vertical_velocity > 0.0:
			flights += 1
		var steps: int = 0
		while _world.is_any_moving() and steps < 120 * 30:
			_world.step(BilliardPhysicsWorld.FIXED_DT)
			steps += 1
			for s in states:
				if not s.position.is_finite() or is_nan(s.height) or s.height < 0.0:
					issues += 1
		if _world.is_any_moving():
			issues += 1
			print("  shot %d did not stop" % shot)
		for i in range(states.size()):
			var a: BallState = states[i]
			if a.is_pocketed:
				continue
			if a.height != 0.0:
				issues += 1
			for j in range(i + 1, states.size()):
				var b: BallState = states[j]
				if not b.is_pocketed and a.position.distance_to(b.position) < r * 2.0 - 0.05:
					issues += 1
					print("  shot %d: balls %d and %d overlap at rest" % [shot, a.ball_id, b.ball_id])
	_world.ball_landed.disconnect(on_land)
	print("random jump shots=%d flights=%d landings=%d issues=%d" % [RANDOM_SHOTS, flights, ball_landings[0], issues])
	_check(issues == 0, "random jump shots: no NaN, no stuck balls, no overlap at rest")

	# 決定的
	var a: Array[Vector2] = _one_shot()
	var b: Array[Vector2] = _one_shot()
	_check(a == b, "same jump shot, same result")


func _one_shot() -> Array[Vector2]:
	var r: float = TableGeometry.BALL_RADIUS
	var start: Vector2 = TableGeometry.PLAYFIELD_SIZE * Vector2(0.2, 0.5)
	var states: Array[BallState] = [BallState.new(0, start), BallState.new(1, start + Vector2(r * 5.0, r * 0.5)),
			BallState.new(2, start + Vector2(r * 9.0, -r * 0.3))]
	_shoot(states, Vector2.RIGHT, 1.4, 50.0, CueType.Kind.JUMP)
	var steps: int = 0
	while _world.is_any_moving() and steps < 120 * 30:
		_world.step(BilliardPhysicsWorld.FIXED_DT)
		steps += 1
	var out: Array[Vector2] = []
	for s in states:
		out.append(s.position)
	return out


func _ui_checks() -> void:
	var main: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await _frames(5)
	var ui: UIController = main.get_node("GameUI")
	var gm: GameManager = main.get_node("GameManager")
	var view: TableView3D = ui._view3d
	gm.ball_in_hand = false
	ui.set_cue_kind(CueType.Kind.PLAY)
	await _frames(60)
	var play_distance: float = view._camera._goal_distance()
	ui.assist_enabled = true
	await _frames(2)
	_check(view._ghost.visible and not ui._guide.table_line_only, "PLAY cue: the ghost ball is shown (assist on)")
	ui.set_cue_kind(CueType.Kind.JUMP)
	await _frames(60)
	_check(is_equal_approx(ui.cue_elevation(), CueType.default_elevation(CueType.Kind.JUMP)) and ui.cue_elevation() > 0.0,
			"JUMP cue starts raised (%d deg)" % roundi(ui.cue_elevation()))
	_check(view._camera._goal_distance() > play_distance * 1.3, "the camera pulls back for the JUMP cue")
	# 立てたキューでも視点を上下に動かせる(以前は角度+12°が毎フレームの下限で、下へ動かせなかった)
	var cam: CameraRig3D = view._camera
	var raised: float = rad_to_deg(cam._goal_pitch())
	_check(raised >= ui.cue_elevation() + 11.0, "JUMP cue: the camera starts above the cue (%.0f deg)" % raised)
	cam.orbit(0.0, deg_to_rad(-15.0))
	var lowered: float = rad_to_deg(cam._goal_pitch())
	cam.orbit(0.0, deg_to_rad(25.0))
	var higher: float = rad_to_deg(cam._goal_pitch())
	_check(lowered < raised - 10.0 and higher > lowered + 20.0,
			"JUMP cue: the view moves down and up (%.0f -> %.0f -> %.0f deg)" % [raised, lowered, higher])
	cam.set_cue_mode(true)
	var base: float = rad_to_deg(cam._goal_pitch())
	cam.look(0.0, deg_to_rad(-60.0))
	var look_down: float = rad_to_deg(cam._goal_pitch())
	cam.look(0.0, deg_to_rad(120.0))
	var look_up: float = rad_to_deg(cam._goal_pitch())
	cam.set_cue_mode(false)
	_check(look_down < base - 3.0 and look_up > base + 3.0,
			"JUMP cue, cue mode: the view moves down and up (%.0f / %.0f / %.0f deg)" % [look_down, base, look_up])
	_check(not view._ghost.visible and ui._guide.table_line_only and view._table_line_only,
			"JUMP cue: no ghost ball, only the line along the table (2D and 3D)")
	# 台の線はほかの球で止まらずクッションまで(手前に球を置いても同じ長さ)
	var cue_ball: BallState = gm.get_node("../PhysicsWorld").get_ball(0)
	var no_balls: Array[BallState] = []
	var free_end: Vector2 = ShotPrediction.compute(cue_ball.position, ui.aim_direction, no_balls, TableGeometry.PLAYFIELD_SIZE).end_position
	var blocker: BallState = gm.get_node("../PhysicsWorld").get_ball(5)
	var saved: Vector2 = blocker.position
	blocker.position = cue_ball.position + ui.aim_direction.normalized() * TableGeometry.BALL_RADIUS * 5.0
	var with_ball: ShotPrediction = ShotPrediction.compute(cue_ball.position, ui.aim_direction, gm.get_node("../PhysicsWorld").balls, TableGeometry.PLAYFIELD_SIZE)
	blocker.position = saved
	_check(with_ball.hit_ball != null and free_end.distance_to(cue_ball.position) > with_ball.end_position.distance_to(cue_ball.position),
			"the JUMP line ignores balls in the way (runs to the cushion)")
	_check(is_equal_approx(ui.build_shot_data().cue_elevation, ui.cue_elevation()), "the shot uses the JUMP angle")
	main.queue_free()
	await _frames(2)


## ゲームの中: 1番(狙う球)の手前を2番で塞ぎ、JUMP で跳び越えて1番に当てる。ファウルにならない。
func _game_jump() -> void:
	var main: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await _frames(5)
	var gm: GameManager = main.get_node("GameManager")
	var snapshot: Dictionary = gm.capture_snapshot()
	var d: float = TableGeometry.BALL_RADIUS * 2.0
	var start: Vector2 = TableGeometry.PLAYFIELD_SIZE * Vector2(0.25, 0.5)
	var places: Dictionary = {0: start, 2: start + Vector2(d * 3.0, 0.0), 1: start + Vector2(d * 9.0, d * 0.3)}
	var far: float = TableGeometry.PLAYFIELD_SIZE.x * 0.75
	for entry in snapshot["balls"]:
		var id: int = int(entry["id"])
		entry["pocketed"] = false
		if places.has(id):
			entry["position"] = places[id]
		else:
			# 残りは台の右側に縦に並べる
			entry["position"] = Vector2(far + d * 1.5 * float(id % 3), d * 2.0 + d * 1.6 * float(id))
	snapshot["ball_in_hand"] = false
	snapshot["break_pending"] = false
	gm.restore_snapshot(snapshot)
	await _frames(2)
	var fouls_seen: Array = []
	gm.shot_evaluated.connect(func(f: Array[NineBallRules.FoulReason]) -> void: fouls_seen.append(f))
	var data: ShotData = ShotData.new()
	data.aim_direction = Vector2.RIGHT
	data.power = 1.5
	data.cue_kind = CueType.Kind.JUMP
	data.cue_elevation = 50.0
	var fired: bool = (main.get_node("ShotController") as ShotController).fire(data)
	var guard: int = 0
	while fouls_seen.is_empty() and guard < 60 * 30:
		await process_frame
		guard += 1
	_check(fired and fouls_seen.size() == 1 and (fouls_seen[0] as Array).is_empty(),
			"in the game: jumping a blocking ball to hit the 1 ball is not a foul %s" % str(fouls_seen))
	main.queue_free()
	await _frames(2)
