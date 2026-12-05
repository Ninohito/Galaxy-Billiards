extends SceneTree
## チュートリアルの案内(TutorialAdvisor)とブレイクの評価(BreakEvaluator)を確かめる(ヘッドレス)。
##  - ブレイクの評価の表: キュー・強さごとに、ラック8種で打った点数(点数/散らばり(直径単位)/落ちた数)。
##  - 案内の理由: 入らなかった・強すぎる・弱いブレイク・スクラッチ・違う球へ・空振り・遮られた経路・レール沿いの球へ垂直で遠い・薄すぎる、
##    を作った盤面で確かめる。強すぎるの目安(手球だけを打った道のり)も表にする。
##  - main.tscn で、弱いブレイクだけでは明滅せず、ほかの理由で明滅し、開くと止まり、OFF なら明滅しないこと。
## 実行: <Godot> --headless --path . -s res://tests/tutorial_advice.gd

var _problems: int = 0
var _evaluated: int = 0


func _init() -> void:
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	print("%s %s" % ["ok  " if ok else "FAIL", label])
	if not ok:
		_problems += 1


func _run() -> void:
	_break_table()
	_reason_cases()
	await _blink_in_game()
	print("problems=%d" % _problems)
	quit()


# --- ブレイクの評価 -------------------------------------------------------------

func _break_table() -> void:
	var r: float = TableGeometry.BALL_RADIUS
	var world: BilliardPhysicsWorld = BilliardPhysicsWorld.new()
	var gm: GameManager = GameManager.new()
	var configs: Array = [
		[CueType.Kind.BREAK, 2.0], [CueType.Kind.BREAK, 1.6], [CueType.Kind.BREAK, 1.2], [CueType.Kind.BREAK, 0.8],
		[CueType.Kind.PLAY, 1.25], [CueType.Kind.PLAY, 0.8], [CueType.Kind.PLAY, 0.5],
	]
	var weak_counts: Dictionary = {}
	print("break evaluation (score/spread/pocketed, WEAK < %d <= FAIR < %d <= GOOD):"
			% [BreakEvaluator.FAIR_SCORE, BreakEvaluator.GOOD_SCORE])
	for cfg in configs:
		var cells: PackedStringArray = []
		var weak: int = 0
		for k in range(8):
			var states: Array[BallState] = gm._create_initial_layout(GameManager.RACK_JITTER, k)
			var cue: BallState = states[0]
			cue.position.y += float(k % 3 - 1) * 20.0 * TableGeometry.WORLD_SCALE
			world.setup(states)
			var before: Dictionary = {}
			for s in states:
				before[s.ball_id] = s.position
			var aim: Vector2 = states[1].position + Vector2(0.0, float(k % 2) * 0.3 * r)
			cue.velocity = (aim - cue.position).normalized() * ShotController.shot_speed(cfg[1], cfg[0])
			cue.spin = ShotController.spin_for(cue.velocity, 0.0, cfg[0])
			var steps: int = 0
			while world.is_any_moving() and steps < 120 * 60:
				world.step(BilliardPhysicsWorld.FIXED_DT)
				steps += 1
			var report: Dictionary = BreakEvaluator.evaluate(before, states)
			if report["grade"] == BreakEvaluator.Grade.WEAK:
				weak += 1
			cells.append("%d/%.1f/%d" % [report["score"], report["spread"], report["pocketed"]])
		weak_counts["%s%d" % [CueType.Kind.keys()[cfg[0]], roundi(cfg[1] * 100.0)]] = weak
		print("  %-5s %3d%%: %s  (WEAK %d/8)" % [CueType.Kind.keys()[cfg[0]], roundi(cfg[1] * 100.0), "  ".join(cells), weak])
	world.free()
	gm.free()
	_check(int(weak_counts["BREAK200"]) == 0, "full-power break is never WEAK")
	_check(int(weak_counts["BREAK80"]) == 8 and int(weak_counts["PLAY50"]) == 8, "soft breaks are WEAK")


# --- 案内の理由 -----------------------------------------------------------------

func _snapshot(states: Array[BallState], break_pending: bool) -> Dictionary:
	var balls: Array[Dictionary] = []
	for s in states:
		balls.append({"id": s.ball_id, "position": s.position, "orientation": s.orientation, "pocketed": s.is_pocketed})
	return {"balls": balls, "break_pending": break_pending}


func _reasons(states: Array[BallState], snapshot: Dictionary, fouls: Array[NineBallRules.FoulReason] = [],
		in_hand: bool = false) -> Array:
	return TutorialAdvisor.analyze(snapshot, states, fouls, in_hand)["reasons"]


func _reason_cases() -> void:
	var size: Vector2 = TableGeometry.PLAYFIELD_SIZE
	var r: float = TableGeometry.BALL_RADIUS
	# 手球(0)・狙う球(1)・ほかの球(2)。中央の横一列
	var cue: BallState = BallState.new(0, Vector2(size.x * 0.25, size.y * 0.5))
	var one: BallState = BallState.new(1, Vector2(size.x * 0.75, size.y * 0.5))
	var two: BallState = BallState.new(2, Vector2(size.x * 0.5, size.y * 0.2))
	var states: Array[BallState] = [cue, one, two]
	var snap: Dictionary = _snapshot(states, false)

	var found: Array = _reasons(states, snap)
	_check(found == [TutorialAdvisor.Reason.NO_POCKET], "no pocket, clear path: only NO_POCKET (%s)" % str(found))

	# 2番を落とした(打つ前は盤上)なら NO_POCKET は出ない
	two.is_pocketed = true
	found = _reasons(states, snap)
	_check(found.is_empty(), "a ball went in: no advice")
	two.is_pocketed = false

	# ファウルは種類ごとに区別する
	var fouls: Array[NineBallRules.FoulReason] = [NineBallRules.FoulReason.WRONG_FIRST_CONTACT]
	found = _reasons(states, snap, fouls, true)
	_check(TutorialAdvisor.Reason.WRONG_FIRST in found and not TutorialAdvisor.Reason.SCRATCH in found, "wrong first contact: WRONG_FIRST")
	fouls = [NineBallRules.FoulReason.SCRATCH]
	found = _reasons(states, snap, fouls, true)
	_check(TutorialAdvisor.Reason.SCRATCH in found and not TutorialAdvisor.Reason.WRONG_FIRST in found, "scratch: SCRATCH")
	fouls = [NineBallRules.FoulReason.NO_BALL_CONTACT, NineBallRules.FoulReason.SCRATCH]
	found = _reasons(states, snap, fouls, true)
	_check(TutorialAdvisor.Reason.NO_CONTACT in found and TutorialAdvisor.Reason.SCRATCH in found, "no contact + scratch: both")

	# 強すぎる: 入らず、どれかの球が長い辺の TOO_STRONG_LENGTHS 倍以上転がった
	var far: Dictionary = {0: size.x * (TutorialAdvisor.TOO_STRONG_LENGTHS + 0.1), 1: size.x * 0.5}
	var near: Dictionary = {0: size.x * (TutorialAdvisor.TOO_STRONG_LENGTHS - 0.1), 1: size.x * 0.5}
	_check(TutorialAdvisor.Reason.TOO_STRONG in TutorialAdvisor.analyze(snap, states, [], false, far)["reasons"]
			and not TutorialAdvisor.Reason.TOO_STRONG in TutorialAdvisor.analyze(snap, states, [], false, near)["reasons"],
			"TOO_STRONG by the longest travel")
	two.is_pocketed = true
	_check(not TutorialAdvisor.Reason.TOO_STRONG in TutorialAdvisor.analyze(snap, states, [], false, far)["reasons"],
			"a ball went in: no TOO_STRONG")
	two.is_pocketed = false
	_too_strong_table()

	# 薄すぎる: どのポケットへもカットが THIN_CUT_DEG 以上
	var t: Vector2 = Vector2(size.x * 0.5, size.y * 0.5)
	var straight: float = rad_to_deg(TutorialAdvisor.best_cut_angle(t - (Vector2(size.x, size.y) - t).normalized() * size.y * 0.4, t))
	_check(straight < 1.0, "cue behind the ball toward a corner: cut %.1f deg" % straight)
	cue.position = Vector2(size.x * 0.5, size.y * 0.9)
	one.position = Vector2(size.x * 0.5, size.y * 0.5)
	two.position = Vector2(size.x * 0.1, size.y * 0.1)
	var up_cut: float = rad_to_deg(TutorialAdvisor.best_cut_angle(cue.position, one.position))
	_check(up_cut < 1.0 and not TutorialAdvisor.Reason.THIN_CUT in _reasons(states, _snapshot(states, false)),
			"straight into the side pocket: cut %.1f, no THIN_CUT" % up_cut)
	cue.position = Vector2(size.x * 0.5, size.y * 0.1)
	one.position = Vector2(size.x * 0.5 + r * 0.5, size.y * 0.5)
	var thin: float = rad_to_deg(TutorialAdvisor.best_cut_angle(cue.position, one.position))
	found = _reasons(states, _snapshot(states, false))
	_check(thin < TutorialAdvisor.THIN_CUT_DEG and not TutorialAdvisor.Reason.THIN_CUT in found,
			"center ball from above, slightly off: %.1f deg, no THIN_CUT" % thin)
	# 足元のレールの少し手前(レール沿いではない)の中央の球を、頭の側からまっすぐ: コーナーへもほぼ真横で薄い
	cue.position = Vector2(size.x * 0.1, size.y * 0.5)
	one.position = Vector2(size.x * 0.95, size.y * 0.5)
	var foot_cut: float = rad_to_deg(TutorialAdvisor.best_cut_angle(cue.position, one.position))
	found = _reasons(states, _snapshot(states, false))
	_check(foot_cut >= TutorialAdvisor.THIN_CUT_DEG and TutorialAdvisor.Reason.THIN_CUT in found
			and not TutorialAdvisor.Reason.RAIL_STRAIGHT in found,
			"ball near the foot rail from the head side: %.1f deg -> THIN_CUT" % foot_cut)
	cue.position = Vector2(size.x * 0.25, size.y * 0.5)
	one.position = Vector2(size.x * 0.75, size.y * 0.5)
	two.position = Vector2(size.x * 0.5, size.y * 0.2)

	# 2番を手球と1番の間の線上へ: 経路が遮られる。ファウルの後(手球を置ける)なら出さない
	two.position = Vector2(size.x * 0.5, size.y * 0.5)
	found = _reasons(states, _snapshot(states, false))
	_check(TutorialAdvisor.Reason.BLOCKED_PATH in found, "ball on the line: BLOCKED_PATH (%.2f)"
			% TutorialAdvisor.blocked_fraction(cue.position, one.position, [two.position]))
	found = _reasons(states, _snapshot(states, false), [], true)
	_check(not TutorialAdvisor.Reason.BLOCKED_PATH in found, "ball in hand: no BLOCKED_PATH")
	# 途中で線から少しずらす(厚い当たりの一部だけ遮る)、大きくずらす(遮らない)
	two.position = Vector2(size.x * 0.5, size.y * 0.5 + r * 2.5)
	var partial: float = TutorialAdvisor.blocked_fraction(cue.position, one.position, [two.position])
	two.position = Vector2(size.x * 0.5, size.y * 0.5 + r * 4.0)
	var clear: float = TutorialAdvisor.blocked_fraction(cue.position, one.position, [two.position])
	_check(partial > 0.0 and partial < TutorialAdvisor.BLOCKED_FRACTION and clear == 0.0,
			"blocked fraction: offset 2.5R %.2f (< %.2f), offset 4R %.2f" % [partial, TutorialAdvisor.BLOCKED_FRACTION, clear])
	two.position = Vector2(size.x * 0.5, size.y * 0.2)

	# 1番を上のレールに付け、手球を真下の遠くへ: RAIL_STRAIGHT
	one.position = Vector2(size.x * 0.6, r + 1.0)
	cue.position = Vector2(size.x * 0.6, size.y - r * 3.0)
	found = _reasons(states, _snapshot(states, false))
	_check(TutorialAdvisor.Reason.RAIL_STRAIGHT in found, "rail ball, cue straight and far: RAIL_STRAIGHT")
	# 斜め45度からなら出ない
	cue.position = Vector2(size.x * 0.6 - size.y * 0.8, size.y - r * 3.0)
	_check(not TutorialAdvisor.is_rail_straight(cue.position, one.position), "rail ball from 45 deg: no RAIL_STRAIGHT")
	# 近ければ出ない
	cue.position = Vector2(size.x * 0.6, size.y * 0.3)
	_check(not TutorialAdvisor.is_rail_straight(cue.position, one.position), "rail ball, cue near: no RAIL_STRAIGHT")
	# レールから離れていれば出ない
	one.position = Vector2(size.x * 0.6, r * 5.0)
	cue.position = Vector2(size.x * 0.6, size.y - r * 3.0)
	_check(not TutorialAdvisor.is_rail_straight(cue.position, one.position), "ball off the rail: no RAIL_STRAIGHT")
	# 横(短い)レールでも
	one.position = Vector2(size.x - r - 1.0, size.y * 0.5)
	cue.position = Vector2(size.x * 0.3, size.y * 0.55)
	_check(TutorialAdvisor.is_rail_straight(cue.position, one.position), "short rail: RAIL_STRAIGHT")

	# ブレイク: ほとんど動かないラックなら WEAK_BREAK(NO_POCKET はブレイクでは出さない)
	var gm: GameManager = GameManager.new()
	var rack: Array[BallState] = gm._create_initial_layout(0.0, 1)
	gm.free()
	var rack_snap: Dictionary = _snapshot(rack, true)
	found = _reasons(rack, rack_snap)
	_check(TutorialAdvisor.Reason.WEAK_BREAK in found and not TutorialAdvisor.Reason.NO_POCKET in found,
			"unmoved rack: WEAK_BREAK, no NO_POCKET (%s)" % str(found))
	_check(not TutorialAdvisor.has_blink_reason([TutorialAdvisor.Reason.WEAK_BREAK]), "WEAK_BREAK does not blink REFRAIN")


## 強すぎるの目安: 手球だけを台の中央から長い辺に沿って打ち、止まるまでの道のり(長い辺の何倍か)。
func _too_strong_table() -> void:
	var size: Vector2 = TableGeometry.PLAYFIELD_SIZE
	var world: BilliardPhysicsWorld = BilliardPhysicsWorld.new()
	var cells: PackedStringArray = []
	for cfg in [[CueType.Kind.PLAY, 0.5], [CueType.Kind.PLAY, 0.8], [CueType.Kind.PLAY, 1.0], [CueType.Kind.PLAY, 1.25],
			[CueType.Kind.JUMP, 1.5], [CueType.Kind.BREAK, 2.0]]:
		var cue: BallState = BallState.new(0, size * 0.5)
		var states: Array[BallState] = [cue]
		world.setup(states)
		cue.velocity = Vector2.from_angle(0.12) * ShotController.shot_speed(cfg[1], cfg[0])
		cue.spin = ShotController.spin_for(cue.velocity, 0.0, cfg[0])
		var last: Vector2 = cue.position
		var total: float = 0.0
		while world.is_any_moving() and not cue.is_pocketed:
			world.step(BilliardPhysicsWorld.FIXED_DT)
			total += cue.position.distance_to(last)
			last = cue.position
		cells.append("%s %d%% %.1f" % [CueType.Kind.keys()[cfg[0]], roundi(cfg[1] * 100.0), total / size.x])
	world.free()
	print("  cue ball travel / long side (TOO_STRONG at %.1f): %s" % [TutorialAdvisor.TOO_STRONG_LENGTHS, ",  ".join(cells)])


# --- ゲームの中の明滅 -----------------------------------------------------------

func _blink_in_game() -> void:
	GameSettings.ensure_loaded()
	var saved: bool = GameSettings.tutorial_mode
	GameSettings.tutorial_mode = true
	var main: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	for i in range(3):
		await process_frame
	var ui: UIController = main.get_node("GameUI")
	var gm: GameManager = main.get_node("GameManager")
	var sc: ShotController = main.get_node("ShotController")
	var advisor: TutorialAdvisor = main.get_node("TutorialAdvisor")
	gm.shot_evaluated.connect(func(_f: Array[NineBallRules.FoulReason]) -> void: _evaluated += 1)
	_check(not ui.is_refrain_attention(), "no blink before any shot")

	# 弱いブレイク(BREAK 80% で1番へまっすぐ): WEAK_BREAK。これだけでは明滅しない
	var brk: ShotData = ShotData.new()
	brk.aim_direction = Vector2.RIGHT
	brk.power = 0.8
	brk.cue_kind = CueType.Kind.BREAK
	sc.fire(brk)
	while _evaluated < 1:
		await process_frame
	for i in range(3):
		await process_frame
	_check(TutorialAdvisor.Reason.WEAK_BREAK in advisor.reasons, "soft break in game: WEAK_BREAK (score %d, %s)"
			% [int(advisor.last_break.get("score", -1)), str(advisor.reasons)])
	_check(ui.is_refrain_attention() == advisor.should_blink(), "blink only for reasons other than WEAK_BREAK")

	# 何にも当てない弱いショット(頭のレールへ): NO_CONTACT・NO_POCKET で明滅する
	gm.ball_in_hand = false
	var data: ShotData = ShotData.new()
	data.aim_direction = Vector2.LEFT
	data.power = 0.1
	sc.fire(data)
	while _evaluated < 2:
		await process_frame
	for i in range(3):
		await process_frame
	_check(TutorialAdvisor.Reason.NO_CONTACT in advisor.reasons and TutorialAdvisor.Reason.NO_POCKET in advisor.reasons,
			"no contact in game: NO_CONTACT + NO_POCKET (%s)" % str(advisor.reasons))
	_check(ui.is_refrain_attention() and ui._refrain_halo.visible, "REFRAIN blinks after the advice")

	# REFRAIN 画面の ADVICE: ファウルが先、全部をページめくりで見られる
	ui._sync_refrain_panel()
	var panel: RefrainPanel = ui._refrain_panel
	var expected: Array[TutorialAdvisor.Reason] = TutorialHints.for_refrain(advisor.reasons)
	var seen: Array[int] = []
	for k in range(panel.advice_count()):
		seen.append(panel.shown_advice())
		panel._turn_advice(1)
	_check(panel.advice_count() == expected.size() and expected.size() >= 2 and seen == Array(expected, TYPE_INT, "", null)
			and panel.shown_advice() == expected[0], "ADVICE pages: %s" % str(seen))
	_check(TutorialHints.genre_of(expected[0]) == TutorialHints.Genre.FOUL, "ADVICE shows the foul first")
	panel.set_advice([TutorialAdvisor.Reason.WEAK_BREAK], true)
	_check(panel.advice_count() == 0, "ADVICE leaves out WEAK_BREAK")
	panel.set_advice(advisor.reasons, false)
	_check(panel.advice_count() == 0 and panel.shown_advice() == -1, "ADVICE hidden when the tutorial is OFF")

	# OFF にすると明滅しない
	GameSettings.tutorial_mode = false
	await process_frame
	_check(not ui.is_refrain_attention() and not ui._refrain_halo.visible
			and ui._refrain_button.self_modulate == Color.WHITE, "tutorial OFF: no blink")
	GameSettings.tutorial_mode = true
	await process_frame

	# REFRAIN メニューを開くと止まる
	ui._open_panel(ui._refrain_panel)
	ui._refrain_panel.close()
	await process_frame
	_check(not ui.is_refrain_attention(), "opening REFRAIN stops the blink")

	# 次の本番のショットで案内は作り直される
	var serial_before: int = advisor.serial
	gm.ball_in_hand = false
	sc.fire(data)
	await process_frame
	_check(advisor.reasons.is_empty(), "advice cleared when the next shot starts")
	while _evaluated < 3:
		await process_frame
	await process_frame
	_check(advisor.should_blink() and advisor.serial != serial_before and ui.is_refrain_attention(),
			"new advice blinks again with a new serial")
	GameSettings.tutorial_mode = saved
	main.queue_free()
	await process_frame
