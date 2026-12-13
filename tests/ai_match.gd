extends SceneTree
## AI 対戦の確認(ヘッドレス)。
##  1) 手番の判定(NineBallRules.turn_result / loses_by_fouls)の表。
##  2) AI の打ち方(AiShotPlanner): ランダムな盤面(的球3〜9個、種は固定)で、強さの段階ごとに考えさせて打ち、
##     的球が入った割合・ファウルの割合・候補の数・考えた時間(ネイティブ)を出す。
##  3) 手球の置き場所(AiPlayer.choose_cue_position)が置ける位置で、そこから入れる狙いがあるか。
##  3b) AI のブレイクの打ち方: 打ち方ごとの結果(入った的球・スクラッチ・1番に当たったか)と、
##     プレイヤーのブレイクと違う位置の区分を選ぶこと。
##  4) main.tscn で AI 対戦: プレイヤーの手番では AI が打たない、交代、9番を戻す、3ファウル負け、
##     AI どうしで数ラック最後まで打って止まらないこと、対戦中は REFRAIN を使えないこと、ラックの振り返り(REVIEW)。
## 実行: <Godot> --headless --path . -s res://tests/ai_match.gd

const BOARDS: int = 60
## 1盤面あたり、照準の誤差を変えて打つ回数(当てられない割合を見る)と、遅い端末のつもりで時間切れにする本数。
const TRIALS: int = 8
const SLOW_SIMS: int = 30

var _problems: int = 0


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	# `-- rates` で AI の成功率の表だけ(調整中に速く回すため)
	if OS.get_cmdline_user_args().has("rates"):
		_planner_rates()
		quit()
		return
	_rules_table()
	_break_patterns()
	_planner_rates()
	await _match_flow()
	print("problems=%d" % _problems)
	quit()


func _check(ok: bool, label: String) -> void:
	if not ok:
		_problems += 1
		print("  NG: " + label)


func _rules_table() -> void:
	print("turn_result:")
	var none: Array[NineBallRules.FoulReason] = []
	var scratch: Array[NineBallRules.FoulReason] = [NineBallRules.FoulReason.SCRATCH]
	var cases: Array = [
		["legal, nothing in", none, [] as Array[int], false, false, false],
		["legal, 3 in", none, [3] as Array[int], false, true, false],
		["legal, 9 in (combo)", none, [9] as Array[int], true, true, false],
		["legal, 4 and 9 in", none, [4, 9] as Array[int], true, true, false],
		["foul, 3 in", scratch, [3] as Array[int], false, false, false],
		["foul, 9 in", scratch, [9] as Array[int], false, false, true],
	]
	for c in cases:
		var pocketed: Array[int] = c[2]
		var r: Dictionary = NineBallRules.turn_result(c[1], pocketed)
		var ok: bool = r["win"] == c[3] and r["continue"] == c[4] and r["respot_nine"] == c[5]
		print("  %-22s win=%s continue=%s respot=%s" % [c[0], r["win"], r["continue"], r["respot_nine"]])
		_check(ok, "turn_result " + str(c[0]))
	_check(not NineBallRules.loses_by_fouls(2) and NineBallRules.loses_by_fouls(3), "three fouls")


func _break_patterns() -> void:
	var world: BilliardPhysicsWorld = BilliardPhysicsWorld.new()
	root.add_child(world)
	world.set_process(false)
	var layout_source: GameManager = GameManager.new()
	var player: AiPlayer = AiPlayer.new()
	player.rng.seed = 9
	print("AI break patterns (8 racks, aim error sd 0.2 deg):")
	for i in range(AiPlayer.BREAK_PATTERNS.size()):
		var pattern: Dictionary = AiPlayer.BREAK_PATTERNS[i]
		var line: String = "  %-15s zone %d" % [pattern["name"], AiPlayer.break_zone(AiPlayer.break_position(i))]
		for power in [1.6, 1.85, 2.0]:
			var balls_in: int = 0
			var scratches: int = 0
			var first_one: int = 0
			for rack in range(8):
				var states: Array[BallState] = layout_source._create_initial_layout(GameManager.RACK_JITTER, rack)
				states[0].position = AiPlayer.break_position(i)
				var data: ShotData = ShotData.new()
				data.aim_direction = (states[1].position - states[0].position).normalized()
				data.power = power
				data.spin_y = float(pattern["spin_y"])
				data.cue_kind = CueType.Kind.BREAK
				var result: Dictionary = _play(world, states, player.with_error(data, {"aim_sd": 0.2, "power_sd": 0.0}))
				balls_in += (result["pocketed"] as Array).size()
				scratches += 1 if result["cue_down"] else 0
				first_one += 1 if result["first"] == 1 else 0
			line += "  %d%%: in %.2f scr %d/8 hit1 %d/8" % [roundi(power * 100.0), balls_in / 8.0, scratches, first_one]
			_check(first_one == 8, "break %s %d%% hits the 1 ball first" % [pattern["name"], roundi(power * 100.0)])
		print(line)
	# 選び方: プレイヤーの区分は避ける
	for zone in [-1, 0, 1, 2]:
		var seen: Dictionary = {}
		var bad: int = 0
		for _k in range(300):
			var index: int = player.choose_break_pattern(zone)
			seen[index] = true
			if AiPlayer.break_zone(AiPlayer.break_position(index)) == zone:
				bad += 1
		print("  avoid zone %d: patterns used %s" % [zone, str(seen.keys())])
		_check(bad == 0 and seen.size() >= 3, "break pattern choice avoids zone %d" % zone)
	layout_source.free()
	player.free()
	world.queue_free()


## ランダムな盤面: 手球と的球 count 個(番号は 9 を含む連番の後ろから)。
func _make_board(rng: RandomNumberGenerator, count: int) -> Array[BallState]:
	var r: float = TableGeometry.BALL_RADIUS
	var size: Vector2 = TableGeometry.PLAYFIELD_SIZE
	var ids: Array[int] = [0]
	for i in range(count):
		ids.append(10 - count + i)
	var states: Array[BallState] = []
	for id in ids:
		var pos: Vector2
		var tries: int = 0
		while true:
			pos = Vector2(rng.randf_range(r * 1.5, size.x - r * 1.5), rng.randf_range(r * 1.5, size.y - r * 1.5))
			var free: bool = true
			for s in states:
				if s.position.distance_to(pos) < r * 2.2:
					free = false
			tries += 1
			if free or tries > 200:
				break
		states.append(BallState.new(id, pos))
	return states


func _planner_rates() -> void:
	var world: BilliardPhysicsWorld = BilliardPhysicsWorld.new()
	root.add_child(world)
	var check_world: BilliardPhysicsWorld = BilliardPhysicsWorld.new()
	root.add_child(check_world)
	check_world.set_process(false)
	var player: AiPlayer = AiPlayer.new()
	player.rng.seed = 5
	var planner: AiShotPlanner = AiShotPlanner.new(world, player.rng)
	print("AI shots on %d random boards (3-9 object balls):" % BOARDS)
	# 各盤面で決めたショットを、照準の誤差を変えて TRIALS 回打つ(当てられない割合を見るため)。
	# slow: 遅い端末のつもりで、SLOW_SIMS 本試したところで時間切れ(wrap_up)にする
	for mode in [[AiPlayer.Level.EASY, false], [AiPlayer.Level.NORMAL, false], [AiPlayer.Level.HARD, false],
			[AiPlayer.Level.NORMAL, true], [AiPlayer.Level.HARD, true]]:
		var level: int = mode[0]
		var slow: bool = mode[1]
		var p: Dictionary = AiPlayer.PARAMS[level]
		var rng: RandomNumberGenerator = RandomNumberGenerator.new()
		rng.seed = 11
		var no_touch: int = 0
		var scratch: int = 0
		var trial_pots: int = 0
		var trial_short: int = 0
		var entry_sum: float = 0.0
		var entry_n: int = 0
		var trials_total: int = 0
		var made: int = 0
		var fouls: int = 0
		var planned_made: int = 0
		var planned_foul: int = 0
		var jumps: int = 0
		var jump_made: int = 0
		var kicks: int = 0
		var candidates: int = 0
		var usec: int = 0
		var max_usec: int = 0
		for b in range(BOARDS):
			var board: Array[BallState] = _make_board(rng, 3 + b % 7)
			var t0: int = Time.get_ticks_usec()
			planner.start(board, p)
			if slow:
				while not planner.is_done() and planner.result_count() < SLOW_SIMS:
					planner.advance(1)
				planner.wrap_up()
			while not planner.advance(1000000):
				pass
			var spent: int = Time.get_ticks_usec() - t0
			usec += spent
			max_usec = maxi(max_usec, spent)
			candidates += planner.result_count()
			var top: Dictionary = planner.best_result()
			if not top.is_empty() and bool(top.get("kick", false)):
				kicks += 1
			if not top.is_empty() and bool(top["legal"]) and not (top["pocketed"] as Array).is_empty():
				planned_made += 1
			if top.is_empty() or not bool(top["legal"]):
				planned_foul += 1
			var data: ShotData = planner.best()
			if data == null:
				fouls += 1
				continue
			var target: int = NineBallRules.get_lowest_target_id(board)
			for _t in range(TRIALS):
				var trial: Dictionary = _play(check_world, board, player.with_error(data, p))
				trials_total += 1
				if trial["first"] != target:
					no_touch += 1
				elif trial["cue_down"]:
					scratch += 1
				elif not (trial["pocketed"] as Array).is_empty():
					trial_pots += 1
				if bool(trial["short"]):
					trial_short += 1
				if float(trial["entry_speed"]) >= 0.0:
					entry_sum += float(trial["entry_speed"])
					entry_n += 1
			var shot: ShotData = player.with_error(data, p)
			var result: Dictionary = _play(check_world, board, shot)
			var legal: bool = result["first"] == target and not result["cue_down"]
			var is_jump: bool = shot.cue_kind == CueType.Kind.JUMP
			jumps += 1 if is_jump else 0
			if not legal:
				fouls += 1
			elif not (result["pocketed"] as Array).is_empty():
				made += 1
				jump_made += 1 if is_jump else 0
		print("  %-6s%s pot %4.1f%% no-touch %4.1f%% scratch %4.1f%% short %4.1f%% entry %3.0f px/s (of %d tries)" % [AiPlayer.LEVEL_NAMES[level], " slow" if slow else "     ",
				100.0 * trial_pots / trials_total, 100.0 * no_touch / trials_total, 100.0 * scratch / trials_total,
				100.0 * trial_short / trials_total, entry_sum / maxf(float(entry_n), 1.0) / TableGeometry.WORLD_SCALE, trials_total])
		print("  %-6s made %2d%%  foul %2d%%  (planned: pocket %2d%% foul %2d%%)  jumps %d (in %d) kicks %d  candidates %.1f  think avg %.0f ms max %.0f ms" % [
				AiPlayer.LEVEL_NAMES[level], roundi(100.0 * made / BOARDS), roundi(100.0 * fouls / BOARDS),
				roundi(100.0 * planned_made / BOARDS), roundi(100.0 * planned_foul / BOARDS), jumps, jump_made, kicks, float(candidates) / BOARDS, usec / 1000.0 / BOARDS, max_usec / 1000.0])
	# 手前を塞がれた盤面: 手球・塞ぐ球・的球を一直線に、的球はポケットの近く(ジャンプで入れられるか)
	var blocked_rng: RandomNumberGenerator = RandomNumberGenerator.new()
	blocked_rng.seed = 21
	var pockets: Array[PocketShape] = RailGeometry.build_pockets()
	var r: float = TableGeometry.BALL_RADIUS
	for level in [AiPlayer.Level.NORMAL, AiPlayer.Level.HARD]:
		var p2: Dictionary = AiPlayer.PARAMS[level]
		var tries: int = 0
		var jumped: int = 0
		var kicked: int = 0
		var potted: int = 0
		var legal_count: int = 0
		blocked_rng.seed = 21
		for b in range(30):
			var pocket: PocketShape = pockets[[0, 2, 3, 5][b % 4]]
			var obj_pos: Vector2 = pocket.mouth_center - pocket.outward * r * blocked_rng.randf_range(4.0, 10.0)
			var away: Vector2 = (-pocket.outward).rotated(deg_to_rad(blocked_rng.randf_range(-25.0, 25.0)))
			var ghost: Vector2 = obj_pos - (pocket.mouth_center - obj_pos).normalized() * r * 2.0
			var cue_pos: Vector2 = ghost - (pocket.mouth_center - obj_pos).normalized().rotated(deg_to_rad(blocked_rng.randf_range(-20.0, 20.0))) * r * blocked_rng.randf_range(10.0, 20.0)
			var blocker_pos: Vector2 = cue_pos.lerp(ghost, blocked_rng.randf_range(0.3, 0.6))
			var size: Vector2 = TableGeometry.PLAYFIELD_SIZE
			var inside: bool = true
			for q in [obj_pos, cue_pos, blocker_pos]:
				if q.x < r * 2.0 or q.y < r * 2.0 or q.x > size.x - r * 2.0 or q.y > size.y - r * 2.0:
					inside = false
			if not inside:
				continue
			tries += 1
			var board: Array[BallState] = [BallState.new(0, cue_pos), BallState.new(1, obj_pos), BallState.new(5, blocker_pos)]
			planner.start(board, p2)
			while not planner.advance(1000000):
				pass
			var data: ShotData = planner.best()
			if data == null:
				continue
			kicked += 1 if bool(planner.best_result().get("kick", false)) else 0
			var shot: ShotData = player.with_error(data, p2)
			jumped += 1 if shot.cue_kind == CueType.Kind.JUMP else 0
			var result: Dictionary = _play(check_world, board, shot)
			if result["first"] == 1 and not result["cue_down"]:
				legal_count += 1
				if (result["pocketed"] as Array).has(1):
					potted += 1
		print("  blocked path %-6s: boards %d, chose jump %d, kick %d, legal %d, potted %d" % [AiPlayer.LEVEL_NAMES[level], tries, jumped, kicked, legal_count, potted])
		# ジャンプは最後の手で、塞がれたときはクッション越しに当てる(ユーザー指示)
		_check(kicked >= tries * 2 / 3 and jumped <= tries / 4 and legal_count >= tries - 2,
				"%s: a blocked path is solved mostly by kicking (kick %d, jump %d, legal %d/%d)" % [
				AiPlayer.LEVEL_NAMES[level], kicked, jumped, legal_count, tries])
	# 手球の置き場所
	var rng2: RandomNumberGenerator = RandomNumberGenerator.new()
	rng2.seed = 3
	var placed: int = 0
	var pot_ok: int = 0
	var gm: GameManager = GameManager.new()
	for b in range(30):
		var board: Array[BallState] = _make_board(rng2, 3 + b % 7)
		gm.ball_states = board
		var pos: Variant = _choose_position(player, planner, gm, board)
		if pos == null:
			continue
		placed += 1
		board[0].position = pos
		planner.start(board, AiPlayer.PARAMS[AiPlayer.Level.HARD])
		while not planner.advance(1000000):
			pass
		var top: Dictionary = planner.best_result()
		if not top.is_empty() and bool(top["legal"]) and not (top["pocketed"] as Array).is_empty():
			pot_ok += 1
	print("  ball in hand: placed %d/30, pottable from there %d/%d" % [placed, pot_ok, placed])
	_check(placed >= 27 and pot_ok >= placed * 8 / 10, "ball in hand placement")
	# 時間切れ(wrap_up): 試していない候補を捨てても、確かめを経て打てるショットが残る
	var wrapped: int = 0
	var wrapped_ok: int = 0
	for b in range(20):
		var board2: Array[BallState] = _make_board(rng2, 9)
		planner.start(board2, AiPlayer.PARAMS[AiPlayer.Level.HARD])
		planner.advance(3000)
		planner.wrap_up()
		while not planner.advance(1000000):
			pass
		wrapped += 1
		var top2: Dictionary = planner.best_result()
		if planner.best() != null and (top2.is_empty() or top2.has("score")):
			wrapped_ok += 1
	_check(wrapped_ok == wrapped, "wrap_up still gives a shot (%d/%d)" % [wrapped_ok, wrapped])
	gm.free()
	player.free()
	world.queue_free()
	check_world.queue_free()


## AiPlayer.choose_cue_position と同じ考えで置き場所を選ぶ(main.tscn の外なので GameManager を直に渡す)。
func _choose_position(player: AiPlayer, planner: AiShotPlanner, gm: GameManager, board: Array[BallState]) -> Variant:
	player.set("_planner", planner)
	player.set("_game", gm)
	return player.choose_cue_position(board)


func _play(world: BilliardPhysicsWorld, board: Array[BallState], data: ShotData) -> Dictionary:
	var states: Array[BallState] = []
	for s in board:
		states.append(BallState.new(s.ball_id, s.position))
	world.setup(states)
	var first: Array[int] = [-1]
	var pocketed: Array[int] = []
	var on_hit: Callable = func(a: int, b: int) -> void:
		if first[0] == -1:
			if a == 0 and b >= 1:
				first[0] = b
			elif b == 0 and a >= 1:
				first[0] = a
	var on_pocket: Callable = func(id: int) -> void: pocketed.append(id)
	var entry: Dictionary = {}
	var on_enter: Callable = func(id: int, speed: float) -> void: entry[id] = speed
	world.balls_collided.connect(on_hit)
	world.ball_pocketed.connect(on_pocket)
	world.pocket_entered.connect(on_enter)
	var shot: Dictionary = ShotController.shot_state(data.aim_direction, data.power, data.spin_x, data.spin_y,
			data.cue_elevation, data.cue_kind)
	world.set_ball_velocity(0, shot["velocity"], shot["spin"], shot["side_spin"], shot["vertical_velocity"])
	var steps: int = 0
	while world.is_any_moving() and steps < 120 * 20:
		world.step(BilliardPhysicsWorld.FIXED_DT)
		steps += 1
	world.balls_collided.disconnect(on_hit)
	world.ball_pocketed.disconnect(on_pocket)
	world.pocket_entered.disconnect(on_enter)
	var objects: Array[int] = []
	for id in pocketed:
		if id != 0:
			objects.append(id)
	# 狙う球(最初に当てた球)が、どこかのポケットの口から2直径以内で止まったか(弱すぎて届かなかった)
	var short: bool = false
	var hit: BallState = world.get_ball(first[0]) if first[0] >= 1 else null
	if hit != null and not hit.is_pocketed:
		for pocket in RailGeometry.build_pockets():
			if hit.position.distance_to(pocket.mouth_center) < TableGeometry.BALL_RADIUS * 4.0:
				short = true
	return {"first": first[0], "cue_down": pocketed.has(0), "pocketed": objects, "short": short,
			"entry_speed": float(entry.get(first[0], -1.0))}


var _evaluated: Array = []
var _shooters: Array[int] = []
## AI のショットで、SPIN の図に出ていた撞点と打った撞点が違った数・撞点を外した(中心以外)ショットの数。
var _ai_spin_mismatch: int = 0
var _ai_spin_shots: int = 0
var _ai_shots: int = 0


func _match_flow() -> void:
	var main: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await process_frame
	var gm: GameManager = main.get_node("GameManager")
	var sc: ShotController = main.get_node("ShotController")
	var phys: BilliardPhysicsWorld = main.get_node("PhysicsWorld")
	var match_manager: MatchManager = main.get_node("MatchManager")
	var ai: AiPlayer = main.get_node("AiPlayer")
	ai.think_seconds_range = Vector2(0.7, 0.7)
	var ui: UIController = main.get_node("GameUI")
	var refrain: RefrainManager = main.get_node("RefrainManager")
	var title: TitleScreen = main.get_node("TitleScreen")
	gm.shot_evaluated.connect(func(f: Array[NineBallRules.FoulReason]) -> void: _evaluated.append(f.duplicate()))
	gm.pre_shot.connect(func(_s: Dictionary, _d: ShotData) -> void: _shooters.append(match_manager.current))
	var spin_view: SpinControl = ui.get("_spin_control")
	gm.pre_shot.connect(func(_s: Dictionary, d: ShotData) -> void:
		if match_manager.is_ai_turn():
			_ai_shots += 1
			if not is_zero_approx(d.spin_x) or not is_zero_approx(d.spin_y):
				_ai_spin_shots += 1
			if not is_equal_approx(spin_view.spin_x, d.spin_x) or not is_equal_approx(spin_view.spin_y, d.spin_y):
				_ai_spin_mismatch += 1)
	print("match flow:")
	_check(not title.is_shown() and not match_manager.is_match(), "tests start in practice without the title")
	# ラックを組むと撞点は中央に戻る(前のラックのひねりが BREAK のスクワートでブレイクを狂わせないように)
	(ui.get("_spin_control") as SpinControl).set_spin(0.6, -0.4)
	gm.setup_balls()
	await process_frame
	_check(is_zero_approx(ui.spin_x) and is_zero_approx(ui.spin_y), "rack setup returns the tip to the center")

	match_manager.start_vs_ai(AiPlayer.Level.NORMAL)
	_check(match_manager.current == MatchManager.HUMAN and gm.is_break_pending() and gm.ball_in_hand, "first rack: human breaks")
	for _i in range(30):
		await process_frame
	_check(ai.phase == AiPlayer.Phase.IDLE and gm.can_shoot(), "AI waits on the human's turn")
	_check(ui.call("_player_can_shoot"), "human can shoot on their turn")

	# プレイヤーが空振り(どの球にも当てない): ファウルで AI の番、AI は手球を動かせる
	_clear_rack(gm, [1, 2, 9])
	var cue: BallState = phys.get_ball(0)
	cue.position = Vector2(60.0, 60.0) * TableGeometry.WORLD_SCALE
	await _human_shot(sc, Vector2.UP, 0.3)
	_check(match_manager.current == MatchManager.AI and match_manager.foul_streaks[0] == 1 and gm.ball_in_hand,
			"human foul passes the turn with ball in hand")
	_check(not ui.call("_player_can_shoot"), "human cannot shoot on the AI's turn")
	for _i in range(5):
		await process_frame
	# AI の番: AI が考えて構えて打つ(ストロークを経て Shot Controller へ)
	var before: int = _evaluated.size()
	var frames: int = 0
	Engine.time_scale = 4.0
	while _evaluated.size() == before and frames < 4000:
		await process_frame
		frames += 1
	_check(_evaluated.size() > before and _shooters.back() == MatchManager.AI, "AI took its shot")
	print("  AI shot: fouls=%s pocketed=%s candidates=%d think=%.0f ms -> turn=%s" % [
			str(_evaluated.back()), str(gm.last_pocketed_ids()), ai.last_candidates, ai.last_think_usec / 1000.0,
			"AI" if match_manager.current == MatchManager.AI else "HUMAN"])
	Engine.time_scale = 1.0

	# 9番を戻す: プレイヤーの番で、最初に9番へ当てて(ファウル)9番を落とす
	match_manager.start_vs_ai(AiPlayer.Level.NORMAL)
	_clear_rack(gm, [1, 9])
	cue = phys.get_ball(0)
	var nine: BallState = phys.get_ball(9)
	var one: BallState = phys.get_ball(1)
	one.position = Vector2(200.0, 200.0) * TableGeometry.WORLD_SCALE
	var mouth: Vector2 = RailGeometry.build_pockets()[0].mouth_center
	nine.position = mouth + Vector2(30.0, 30.0) * TableGeometry.WORLD_SCALE
	cue.position = nine.position + Vector2(40.0, 40.0) * TableGeometry.WORLD_SCALE
	await _human_shot(sc, (mouth - cue.position).normalized(), 0.6)
	_check(not nine.is_pocketed and nine.position.distance_to(TableGeometry.get_foot_spot()) < TableGeometry.BALL_RADIUS * 4.0,
			"9 pocketed on a foul is respotted (pos %s)" % str(nine.position))
	_check(match_manager.current == MatchManager.AI and not match_manager.rack_over, "foul with the 9: no win, turn passes")

	# 3ファウル負け
	match_manager.start_vs_ai(AiPlayer.Level.NORMAL)
	_clear_rack(gm, [1, 9])
	match_manager.foul_streaks[0] = 2
	cue = phys.get_ball(0)
	cue.position = Vector2(60.0, 60.0) * TableGeometry.WORLD_SCALE
	await _human_shot(sc, Vector2.UP, 0.3)
	_check(match_manager.rack_over and match_manager.last_winner == MatchManager.AI
			and match_manager.last_rack_end == MatchManager.RackEnd.THREE_FOULS and match_manager.scores == [0, 1],
			"three fouls in a row lose the rack")
	ui.next_rack()
	_check(not match_manager.rack_over and match_manager.breaker == MatchManager.AI and match_manager.current == MatchManager.AI,
			"next rack: breaks alternate")

	# 9番を正しく落として勝ち
	match_manager.start_vs_ai(AiPlayer.Level.NORMAL)
	_clear_rack(gm, [9])
	cue = phys.get_ball(0)
	nine = phys.get_ball(9)
	nine.position = mouth + Vector2(30.0, 30.0) * TableGeometry.WORLD_SCALE
	cue.position = nine.position + Vector2(40.0, 40.0) * TableGeometry.WORLD_SCALE
	await _human_shot(sc, (mouth - cue.position).normalized(), 0.6)
	_check(match_manager.rack_over and match_manager.last_winner == MatchManager.HUMAN and match_manager.scores == [1, 0],
			"legal 9 wins the rack")

	# REFRAIN: AI 対戦中は使えない(ユーザー指示: ラックの決着後の振り返り REVIEW にする)
	var review: MatchReview = main.get_node("MatchReview")
	match_manager.start_vs_ai(AiPlayer.Level.NORMAL)
	_clear_rack(gm, [1, 2, 9])
	cue = phys.get_ball(0)
	cue.position = Vector2(60.0, 60.0) * TableGeometry.WORLD_SCALE
	await _human_shot(sc, Vector2.UP, 0.3)  # 的球に当たらない(ファウル)。AI の番へ
	match_manager.current = MatchManager.HUMAN
	ai.call("_reset")
	await process_frame
	ui.call("_enter_refrain", 1)
	_check(not refrain.mode_active and (ui.get("_refrain_button") as Button).disabled, "no REFRAIN during a CPU match")
	_check(not ui.is_refrain_attention(), "the REFRAIN button does not blink in a match")

	# 振り返り: プレイヤーのショットを記録して分析し、ファウルは改善の余地があるショットとして選ぶ
	_check(review.shots.size() == 1 and bool(review.shots[0]["human"]) and not (review.shots[0]["fouls"] as Array).is_empty(),
			"the review records the human's shot with its foul")
	var t0: int = Time.get_ticks_msec()
	while not review.advance(20000) and Time.get_ticks_msec() - t0 < 30000:
		pass
	var analysis: Dictionary = review.shots[0]["analysis"]
	print("  review of the foul: gap %.0f kind %d (%d ms)" % [float(analysis.get("gap", 0.0)), int(analysis.get("kind", -1)),
			Time.get_ticks_msec() - t0])
	_check(not analysis.is_empty() and int(analysis["kind"]) == MatchReview.Kind.FOUL
			and float(analysis["gap"]) >= MatchReview.MIN_GAP and review.picks().size() == 1, "the foul is picked for review")
	ui.open_review()
	var panel: ReviewPanel = ui.get("_review_panel")
	_check(not panel.is_open(), "no review before the rack is over")
	match_manager.call("_finish_rack", MatchManager.AI, MatchManager.RackEnd.NINE_BALL)
	await process_frame
	ui.open_review()
	await process_frame
	_check(panel.is_open() and String(panel.get("_result_label").text).begins_with(TranslationServer.translate("FOUL : "))
			and String(panel.get("_headline").text).contains("1"), "the review panel shows the picked shot")
	var options: Array = analysis.get("options", [])
	var names: PackedStringArray = []
	for o in options:
		names.append(ReviewPanel.pattern_texts(int(o["pattern"]))[0])
	print("  review options for the foul: %s" % ", ".join(names))
	var options_ok: bool = options.size() >= 1
	for o in options:
		options_ok = options_ok and not (o["trails"] as Dictionary).is_empty() \
				and AiShotPlanner.touch_rank(o["result"]) >= 1 and int(o["contact_ball"]) == 1
	_check(options_ok, "the foul gets other ways that hit the 1 first, with their paths")
	_check(analysis.get("actual_contact") == null, "the missed shot has no contact point")
	_check((panel.get("_option_tabs") as Array)[0].visible and String(panel.get("_option_title").text) != "",
			"the first other way is shown")
	panel.call("_select", -1)
	_check(String(panel.get("_option_title").text) == tr("YOUR SHOT"), "the YOUR SHOT tab")
	# TRY: そのショットを打つ前の盤面から REFRAIN で練習し、抜けると振り返りに戻る
	var hud: MatchHud = ui.get("_match_hud")
	var live_cue: Vector2 = phys.get_ball(0).position
	var scores_before: Array[int] = match_manager.scores.duplicate()
	var shots_before: int = review.shots.size()
	panel.call("_select", 0)
	(panel.get("_try_button") as Button).pressed.emit()
	await _frames(3)
	var reviewed: Dictionary = review.shots[0]
	var start_cue: Vector2 = Vector2.ZERO
	for entry in (reviewed["snapshot"] as Dictionary)["balls"]:
		if int(entry["id"]) == 0:
			start_cue = entry["position"]
	var option_data: ShotData = (analysis["options"] as Array)[0]["data"]
	_check(refrain.mode_active and refrain.review_mode and not panel.is_open()
			and phys.get_ball(0).position.is_equal_approx(start_cue), "TRY enters REFRAIN at the reviewed shot's table")
	_check(ui.aim_direction.is_equal_approx(option_data.aim_direction.normalized())
			and is_equal_approx(ui.spin_y, option_data.spin_y), "TRY starts with the other way's aim and tip")
	_check(not (hud.get("_result_panel") as Panel).visible and (hud.get("_try_panel") as Panel).visible,
			"the rack result is hidden and the TRY card is shown")
	await _human_shot(sc, ui.aim_direction, option_data.power)
	await process_frame
	_check(match_manager.scores == scores_before and match_manager.rack_over and review.shots.size() == shots_before,
			"practice shots do not count in the match or the review")
	refrain.back()
	ui.call("_sync_to_timeline", false)
	_check(ui.aim_direction.is_equal_approx(option_data.aim_direction.normalized()), "going back keeps the other way's aim")
	# TRY の練習: CPU の強さ(練習の中だけ)・CPU に打たせる・交代制
	var live_level: int = match_manager.ai_level
	_check(not match_manager.try_alternate and match_manager.try_ai_level == live_level and match_manager.is_human_turn(),
			"TRY starts on your turn, turns off, CPU at the match level")
	(hud.get("_try_level") as Button).pressed.emit()
	_check(match_manager.try_ai_level == (live_level + 1) % 3 and match_manager.ai_level == live_level
			and match_manager.effective_ai_level() == match_manager.try_ai_level,
			"the level button changes only the practice CPU")
	var try_shots: int = review.shots.size()
	before = _evaluated.size()
	(hud.get("_try_cpu") as Button).pressed.emit()
	_check(match_manager.is_ai_turn() and not ui.call("_player_can_shoot"), "LET CPU SHOOT hands the turn to the CPU")
	frames = 0
	Engine.time_scale = 4.0
	while _evaluated.size() == before and frames < 4000:
		await process_frame
		frames += 1
	Engine.time_scale = 1.0
	await process_frame
	_check(_evaluated.size() > before and match_manager.try_current == MatchManager.HUMAN and match_manager.is_human_turn(),
			"the CPU shoots once and, with turns off, gives the turn back")
	_check(match_manager.scores == scores_before and match_manager.rack_over and review.shots.size() == try_shots
			and refrain.mode_active, "the CPU's practice shot does not count")
	# 交代制: 空振り(ファウル)すると CPU の番になる。タイムラインを戻すとあなたの番に戻る
	(hud.get("_try_turns") as Button).pressed.emit()
	_check(match_manager.try_alternate, "the TURNS button turns alternating on")
	gm.ball_in_hand = false
	var away: Vector2 = -(phys.get_ball(1).position - phys.get_ball(0).position).normalized()
	ai.set_process(false)  # CPU が打ち始めないように止めて手番だけ見る
	await _human_shot(sc, away.rotated(0.3), 0.15)
	await process_frame
	_check(match_manager.try_current == MatchManager.AI and match_manager.is_ai_turn(),
			"with turns on, a foul in practice passes the turn to the CPU")
	ui.call("_timeline_back")
	_check(match_manager.try_current == MatchManager.HUMAN, "moving the timeline gives the turn back to you")
	ai.set_process(true)
	panel.call("_select", 0)
	(hud.get("_try_back") as Button).pressed.emit()  # 練習の枠の BACK TO REVIEW
	await _frames(3)
	_check(not refrain.mode_active and phys.get_ball(0).position.is_equal_approx(live_cue) and panel.is_open()
			and panel.current_state() == Vector2i(0, 0) and (hud.get("_result_panel") as Panel).visible
			and not (hud.get("_try_panel") as Panel).visible, "BACK TO REVIEW on the TRY card returns to the review")
	_check(not match_manager.try_alternate and match_manager.try_current == MatchManager.HUMAN
			and match_manager.effective_ai_level() == live_level and not match_manager.is_ai_turn(),
			"leaving TRY resets the practice turn, turns and level")
	panel.close()
	_option_checks()
	# 当たる・入るショットは記録されても、差が小さければ選ばれない(どれも選ばれなければその旨)
	_check(MatchReview.analyze({"score": 140.0, "legal": true}, {"score": 150.0, "legal": true})["gap"] < MatchReview.MIN_GAP,
			"a small gap is not a mistake")
	_check(int(MatchReview.analyze({"score": 10.0, "legal": true}, {"score": 140.0, "legal": true})["kind"])
			== MatchReview.Kind.MISSED_POT, "no pot when a pot was possible: MISSED_POT")
	_check(int(MatchReview.analyze({"score": 101.0, "legal": true}, {"score": 145.0, "legal": true})["kind"])
			== MatchReview.Kind.POSITION, "potted with poor position: POSITION")

	# プレイヤーが中央からブレイクしたら、AI は次のラックで中央以外から(位置の区分が違う打ち方)
	match_manager.start_vs_ai(AiPlayer.Level.NORMAL)
	cue = phys.get_ball(0)
	_check(AiPlayer.break_zone(cue.position) == 1, "human break from the head spot")
	await _human_shot(sc, (phys.get_ball(1).position - cue.position).normalized(), 1.8)
	_check(match_manager.last_human_break_position != null, "the human break position is recorded")
	match_manager.set("rack_over", true)
	ui.next_rack()  # AI がブレイク
	ai.last_break_pattern = -1  # 前の手番の構え(AIMING)が残っていても、新しいブレイクを待つ
	Engine.time_scale = 4.0
	frames = 0
	while (ai.phase != AiPlayer.Phase.AIMING or ai.last_break_pattern < 0) and frames < 2000:
		await process_frame
		frames += 1
	Engine.time_scale = 1.0
	var ai_zone: int = AiPlayer.break_zone(phys.get_ball(0).position)
	print("  AI break after a centre break: %s (zone %d)" % [AiPlayer.BREAK_PATTERNS[ai.last_break_pattern]["name"], ai_zone])
	_check(ai_zone != 1 and AiPlayer.break_zone(AiPlayer.break_position(ai.last_break_pattern)) == ai_zone,
			"AI breaks from a different zone and the cue ball was placed there")

	# 手前を塞がれた盤面で、AI(HARD)が正しく当てる(クッション越しが多い。ジャンプなら JUMP キューに持ち替えて跳ぶ)
	match_manager.start_vs_ai(AiPlayer.Level.HARD)
	_clear_rack(gm, [1, 5])
	var corner: PocketShape = RailGeometry.build_pockets()[5]
	var r: float = TableGeometry.BALL_RADIUS
	one = phys.get_ball(1)
	one.position = corner.mouth_center - corner.outward * r * 6.0
	var line_dir: Vector2 = (corner.mouth_center - one.position).normalized()
	var ghost: Vector2 = one.position - line_dir * r * 2.0
	cue = phys.get_ball(0)
	cue.position = ghost - line_dir * r * 14.0
	phys.get_ball(5).position = cue.position.lerp(ghost, 0.45)
	match_manager.current = MatchManager.AI
	var airborne: Array[bool] = [false]
	var watch: Callable = func() -> void:
		if phys.get_ball(0).is_airborne():
			airborne[0] = true
	phys.stepped.connect(watch)
	before = _evaluated.size()
	Engine.time_scale = 4.0
	frames = 0
	while _evaluated.size() == before and frames < 4000:
		await process_frame
		frames += 1
	Engine.time_scale = 1.0
	phys.stepped.disconnect(watch)
	var jump_shot: ShotData = ai.last_shot
	print("  AI on a blocked path: cue %s %.0f deg %d%%, airborne=%s, fouls=%s, pocketed=%s" % [
			CueType.display_name(jump_shot.cue_kind), jump_shot.cue_elevation, roundi(jump_shot.power * 100.0),
			airborne[0], str(_evaluated.back()), str(gm.last_pocketed_ids())])
	var blocked_fouls: Array = _evaluated.back()
	_check(blocked_fouls.is_empty() and ui.cue_kind == jump_shot.cue_kind
			and (jump_shot.cue_kind != CueType.Kind.JUMP or airborne[0]),
			"AI hits the ball on a blocked path in the game (the UI shows its cue; a jump is airborne)")

	# AI どうしで最後まで(止まらないこと)
	match_manager.start_vs_ai(AiPlayer.Level.HARD)
	match_manager.ai_plays_both = true
	Engine.time_scale = 8.0
	var racks: int = 0
	var shots_at_start: int = _evaluated.size()
	var guard: int = 0
	var start_ms: int = Time.get_ticks_msec()
	while racks < 3 and guard < 60000:
		await process_frame
		guard += 1
		if match_manager.rack_over:
			racks += 1
			print("  AI vs AI rack %d: winner %s by %s, shots so far %d" % [racks, "P0" if match_manager.last_winner == 0 else "P1",
					"9" if match_manager.last_rack_end == MatchManager.RackEnd.NINE_BALL else "3 fouls", _evaluated.size() - shots_at_start])
			ui.next_rack()
	Engine.time_scale = 1.0
	match_manager.ai_plays_both = false
	_check(racks == 3, "AI vs AI finished 3 racks (%d frames, %.1f s)" % [guard, (Time.get_ticks_msec() - start_ms) / 1000.0])
	match_manager.start_practice()
	print("  AI shots %d, with spin %d" % [_ai_shots, _ai_spin_shots])
	_check(_ai_shots > 0 and _ai_spin_mismatch == 0, "SPIN view shows the AI's tip position (mismatch %d)" % _ai_spin_mismatch)
	_check(not match_manager.is_match() and match_manager.is_human_turn(), "back to practice")
	main.queue_free()
	await process_frame


## keep 以外の的球を落とした扱いにする(盤面を作るため)。
## 別の打ち方の選び方(作った候補で)。
func _frames(count: int) -> void:
	for i in range(count):
		await process_frame


func _option_checks() -> void:
	var make: Callable = func(power: float, sx: float, sy: float, score: float, checks: Array, pocketed: Array) -> Dictionary:
		var d: ShotData = ShotData.new()
		d.aim_direction = Vector2.RIGHT.rotated(score * 0.001)
		d.power = power
		d.spin_x = sx
		d.spin_y = sy
		return {"data": d, "legal": true, "score": score, "checks": checks, "quality": 0.5, "pocketed": pocketed}
	var center_pot: Dictionary = make.call(0.6, 0.0, 0.0, 140.0, [130.0, 135.0], [1])
	var draw_pot: Dictionary = make.call(1.0, 0.0, -0.8, 150.0, [148.0, 152.0], [1])
	var safety: Dictionary = make.call(0.5, 0.0, 0.0, 25.0, [], [])
	var foul: Dictionary = make.call(0.5, 0.0, 0.0, -100.0, [], [])
	foul["legal"] = false
	var results: Array[Dictionary] = [center_pot, draw_pot, safety, foul]
	var pos: Array[Dictionary] = MatchReview.choose_options(MatchReview.Kind.POSITION, results, 105.0)
	_check(pos.size() == 2 and pos[0]["pattern"] == MatchReview.Pattern.CHANCE and is_same(pos[0]["result"], draw_pot)
			and pos[1]["pattern"] == MatchReview.Pattern.NINETY and is_same(pos[1]["result"], center_pot),
			"POSITION: best position first, then the 90-degree line; no worse options")
	var fl: Array[Dictionary] = MatchReview.choose_options(MatchReview.Kind.FOUL, results, -100.0)
	_check(fl.size() == 3 and fl[0]["pattern"] == MatchReview.Pattern.CONTACT and is_same(fl[0]["result"], center_pot)
			and fl[1]["pattern"] == MatchReview.Pattern.SIMPLE and is_same(fl[1]["result"], safety)
			and fl[2]["pattern"] == MatchReview.Pattern.CHANCE, "FOUL: contact point, a simple shot, then the rest; no fouls")


func _clear_rack(gm: GameManager, keep: Array) -> void:
	for state in gm.ball_states:
		if state.ball_id != 0 and not keep.has(state.ball_id):
			state.is_pocketed = true
	gm.ball_in_hand = false
	gm.set("_break_pending", false)


func _human_shot(sc: ShotController, dir: Vector2, power: float) -> void:
	var before: int = _evaluated.size()
	var data: ShotData = ShotData.new()
	data.aim_direction = dir
	data.power = power
	if not sc.fire(data):
		print("  fire failed")
		return
	var frames: int = 0
	while _evaluated.size() == before and frames < 4000:
		await process_frame
		frames += 1
