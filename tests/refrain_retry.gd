extends SceneTree
## REFRAIN モードを確認する(main.tscn を使う、ヘッドレス)。
##  - 本番のショットが履歴(最大3本)に入り、本番の試合の数が増える
##  - 2つ前(ブレイク)を選んでモードに入ると、そのショットを打つ前の配置・照準・撞点・キューに戻り、元の軌跡が出る
##  - モード中に同じショットを打つと元と同じ結果になる(物理が決定的)。モード中のショットは履歴に入らない
##  - RETRY で打つ前に戻り、打ち直した軌跡が前回の軌跡になる。REPLAY で元のショットと同じ結果になる
##  - ショット中の RETRY、軌跡の表示のオン/オフ、モード中は R が効かないこと
##  - EXIT で本番の盤面と UI の状態に戻る
##  - タイムライン(ボタンと ←→ キー): 左矢印で本番の古いショットの前まで遡れ、右矢印で戻したショットの結果へすぐ進む
##  - 表示する軌跡は常に直前のショット(打った直後から)
##  - REPLAY は押すたびに遡る(直前のショット → … → 元のショット)。表示する軌跡もそのショットのもの。最大 MAX_ATTEMPTS
##  - REPLAY でスクラッチしたら手球は落ちたまま待ち、台のクリックで戻る(動かせる状態)
##  - APPLY でモード中のショットの結果が本番になり、履歴が置き換わる。R で履歴が消える
## 実行: <Godot> --headless --path . -s res://tests/refrain_retry.gd

var _problems: int = 0
var _evaluated: int = 0


func _init() -> void:
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	print(("ok   " if ok else "FAIL ") + what)
	if not ok:
		_problems += 1


func _positions(phys: BilliardPhysicsWorld) -> Dictionary:
	var out: Dictionary = {}
	for s in phys.balls:
		out[s.ball_id] = [s.position, s.is_pocketed]
	return out


func _same(a: Dictionary, b: Dictionary, tol: float) -> bool:
	for id in a.keys():
		if a[id][1] != b[id][1]:
			return false
		if not a[id][1] and (a[id][0] as Vector2).distance_to(b[id][0]) > tol:
			return false
	return true


func _wait_evaluated() -> void:
	var before: int = _evaluated
	var frames: int = 0
	while _evaluated == before and frames < 4000:
		await process_frame
		frames += 1


## REPLAY のストロークの演出(打った後の表示・消える演出)が終わるまで待つ。
func _wait_stroke(ui: UIController) -> void:
	var frames: int = 0
	while ui._stroke.is_active() and frames < 1000:
		await process_frame
		frames += 1


func _key(code: Key) -> void:
	var e: InputEventKey = InputEventKey.new()
	e.keycode = code
	e.physical_keycode = code
	e.pressed = true
	root.push_input(e)
	var r: InputEventKey = e.duplicate()
	r.pressed = false
	root.push_input(r)


func _run() -> void:
	# チュートリアルは ON で確かめる(保存はしない)
	GameSettings.ensure_loaded()
	GameSettings.tutorial_mode = true
	var main: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	for i in range(5):
		await process_frame
	var ui: UIController = main.get_node("GameUI")
	var gm: GameManager = main.get_node("GameManager")
	var sc: ShotController = main.get_node("ShotController")
	var phys: BilliardPhysicsWorld = main.get_node("PhysicsWorld")
	var refrain: RefrainManager = main.get_node("RefrainManager")
	gm.shot_evaluated.connect(func(_f: Array[NineBallRules.FoulReason]) -> void: _evaluated += 1)

	_check(not refrain.has_shot(1), "no history before the first shot")
	var start: Dictionary = _positions(phys)
	var brk: ShotData = ShotData.new()
	brk.aim_direction = Vector2(1.0, 0.004).normalized()
	brk.power = 2.0
	brk.spin_x = 0.3
	brk.spin_y = -0.4
	brk.cue_kind = CueType.Kind.BREAK
	sc.fire(brk)
	await _wait_evaluated()
	var after_break: Dictionary = _positions(phys)
	_check(refrain.history.size() == 1 and refrain.live_shot_count == 1, "break recorded in history")

	await process_frame
	var cue: BallState = phys.get_ball(0)
	var second: ShotData = ShotData.new()
	second.aim_direction = Vector2(0, 1) if cue.position.y < TableGeometry.PLAYFIELD_SIZE.y * 0.5 else Vector2(0, -1)
	second.power = 0.3
	sc.fire(second)
	await _wait_evaluated()
	await process_frame
	var live: Dictionary = _positions(phys)
	var live_cue: CueType.Kind = ui.cue_kind
	_check(refrain.history.size() == 2 and refrain.live_shot_count == 2, "second shot recorded (count 2)")
	await process_frame
	# 2本目は的球を落とさない弱いショット: チュートリアルの案内(NO_POCKET)で明滅する
	var advisor: TutorialAdvisor = ui._tutorial
	_check(TutorialAdvisor.Reason.NO_POCKET in advisor.reasons, "tutorial: no-pocket advice after the 2nd shot")
	_check(ui._refrain_button.self_modulate != Color.WHITE and ui._refrain_halo.visible, "REFRAIN button blinks with the halo")

	# 2つ前(ブレイク)の練習
	ui._enter_refrain(2)
	await process_frame
	_check(refrain.mode_active and refrain.mode_index == 2, "entered REFRAIN on shot -2")
	_check(_same(start, _positions(phys), 0.0001), "layout is the one before the break")
	_check(ui.cue_kind == CueType.Kind.BREAK and ui.aim_direction.is_equal_approx(brk.aim_direction), "cue and aim restored")
	_check(is_equal_approx(ui.spin_x, 0.3) and is_equal_approx(ui.spin_y, -0.4), "spin restored")
	_check(not refrain.shown_trails().is_empty(), "original trails shown")
	_check(ui._refrain_toolbar.visible, "toolbar visible in REFRAIN")
	# モード中は常に、控えめに明滅する(本番の案内の明滅より弱い)
	var mode_blink: bool = false
	var mode_peak_ok: bool = true
	for k in range(90):
		await process_frame
		var m: Color = ui._refrain_button.self_modulate
		mode_blink = mode_blink or m != Color.WHITE
		mode_peak_ok = mode_peak_ok and m.r <= UIController.REFRAIN_MODE_BLINK_COLOR.r + 0.001
	_check(mode_blink and mode_peak_ok and not ui._refrain_halo.visible, "REFRAIN button blinks subtly in the mode")

	sc.fire(brk)
	await _wait_evaluated()
	_check(_same(after_break, _positions(phys), 0.001), "same shot in REFRAIN gives the original result")
	_check(refrain.history.size() == 2 and refrain.live_shot_count == 2, "REFRAIN shots do not touch history")

	ui._timeline_back()
	await process_frame
	_check(_same(start, _positions(phys), 0.0001) and gm.can_shoot(), "RETRY restores the layout")
	_check(gm.ball_in_hand and gm.ball_in_hand_behind_head_string, "break ball-in-hand restored")

	ui._replay()
	_check(ui._stroke.is_active(), "REPLAY starts the stroke")
	await _wait_evaluated()
	_check(_same(after_break, _positions(phys), 0.001), "REPLAY gives the original result")

	ui._timeline_back()
	await process_frame
	sc.fire(brk)
	for i in range(20):
		await process_frame
	_check(phys.is_any_moving(), "balls moving before mid-shot RETRY")
	ui._timeline_back()
	await process_frame
	_check(_same(start, _positions(phys), 0.0001) and not phys.is_any_moving(), "mid-shot RETRY restores and stops")

	refrain.set_trails_visible(false)
	_check(refrain.shown_trails().is_empty(), "trail toggle off hides trails")
	refrain.set_trails_visible(true)

	_key(KEY_R)
	await process_frame
	_check(refrain.mode_active and _same(start, _positions(phys), 0.0001), "R is ignored in REFRAIN")

	ui._exit_refrain()
	await process_frame
	_check(not refrain.mode_active and _same(live, _positions(phys), 0.0001), "EXIT returns to the live layout")
	_check(ui.cue_kind == live_cue, "EXIT restores the live cue")
	_check(refrain.shown_trails().is_empty() and not ui._refrain_toolbar.visible, "no trails / toolbar after EXIT")
	ui._refrain_seen_serial = ui._tutorial.serial
	await process_frame
	_check(ui._refrain_button.self_modulate == Color.WHITE, "no blink after EXIT once the menu was opened")

	# --- タイムライン(左右の矢印) ---
	ui._enter_refrain(1)
	await process_frame
	_check(_same(after_break, _positions(phys), 0.0001) and refrain.mode_index == 1, "enter on shot -1")
	ui._timeline_back()
	await process_frame
	_check(_same(start, _positions(phys), 0.0001) and refrain.mode_index == 2, "back goes before the older game shot")
	_check(ui.cue_kind == CueType.Kind.BREAK and ui.aim_direction.is_equal_approx(brk.aim_direction), "back sets the cue of that shot")
	_check(not refrain.can_back(), "cannot go back before the first shot")
	_key(KEY_RIGHT)
	await process_frame
	_check(_same(after_break, _positions(phys), 0.0001) and refrain.mode_index == 1, "right key jumps to the result")
	_key(KEY_LEFT)
	await process_frame
	_check(_same(start, _positions(phys), 0.0001), "left key goes back")
	_key(KEY_RIGHT)
	await process_frame
	ui._timeline_forward()
	await process_frame
	_check(_same(live, _positions(phys), 0.0001) and not refrain.can_forward(), "forward to the latest game shot")
	ui._exit_refrain()
	await process_frame

	# --- REPLAY で遡る ---
	ui._enter_refrain(2)
	await process_frame
	var soft: ShotData = ShotData.new()
	soft.aim_direction = brk.aim_direction
	soft.spin_x = brk.spin_x
	soft.spin_y = brk.spin_y
	soft.power = 1.0
	soft.cue_kind = CueType.Kind.PLAY
	sc.fire(soft)
	await _wait_evaluated()
	var after_soft: Dictionary = _positions(phys)
	var soft_trails: Dictionary = refrain.attempts[0]["trails"]
	_check(is_same(refrain.shown_trails(), soft_trails), "trails switch to the shot just taken")
	ui._timeline_back()
	await process_frame
	_check(_same(start, _positions(phys), 0.0001) and is_same(refrain.shown_trails(), soft_trails), "back keeps that shot's trails")
	ui._timeline_forward()
	await process_frame
	_check(_same(after_soft, _positions(phys), 0.0001) and refrain.can_apply(), "forward restores the practice result")
	_check(refrain.attempts.size() == 2 and refrain.can_apply(), "practice shot recorded, APPLY available")
	ui._timeline_back()
	await process_frame
	_check(not refrain.can_apply(), "no APPLY after RETRY")
	ui._replay()
	_check(refrain.replay_step == 1 and refrain.shown_trails() == soft_trails, "1st REPLAY shows the last shot's trails")
	_check(is_equal_approx(ui.power, 1.0) and ui.cue_kind == CueType.Kind.PLAY, "1st REPLAY uses the last shot")
	await _wait_evaluated()
	_check(_same(after_soft, _positions(phys), 0.001), "1st REPLAY repeats the last shot")
	ui._replay()
	await _wait_evaluated()
	_check(refrain.replay_step == 2 and _same(after_break, _positions(phys), 0.001), "2nd REPLAY goes back to the original shot")
	ui._replay()
	_check(refrain.replay_step == 2, "REPLAY stops at the original shot")
	await _wait_evaluated()
	for i in range(RefrainManager.MAX_ATTEMPTS + 2):
		ui._timeline_back()
		sc.fire(soft)
		await _wait_evaluated()
	_check(refrain.attempts.size() == RefrainManager.MAX_ATTEMPTS and refrain.replay_step == 0, "attempts capped, new shot resets REPLAY")
	_check(refrain.attempts[refrain.attempts.size() - 1]["data"] == brk, "original shot kept as the oldest")

	# --- REPLAY のスクラッチは手球を戻さず待つ。台のクリックで戻す ---
	ui._timeline_back()
	await process_frame
	var cue0: BallState = phys.get_ball(0)
	var corner: PocketShape = null
	for pocket in RailGeometry.build_pockets():
		if corner == null or pocket.mouth_center.distance_to(cue0.position) < corner.mouth_center.distance_to(cue0.position):
			corner = pocket
	var into: ShotData = ShotData.new()
	into.aim_direction = (corner.mouth_center + corner.outward * 8.0 * TableGeometry.WORLD_SCALE - cue0.position).normalized()
	into.power = 0.6
	sc.fire(into)
	await _wait_evaluated()
	_check(not phys.get_ball(0).is_pocketed and not gm.cue_respawn_pending, "normal practice scratch respawns at once")
	ui._timeline_back()
	await process_frame
	ui._replay()
	await _wait_evaluated()
	await _wait_stroke(ui)
	await process_frame
	_check(phys.get_ball(0).is_pocketed and gm.cue_respawn_pending and not gm.can_shoot(), "REPLAY scratch waits with the cue ball down")
	(main.get_node("ViewModeController") as ViewModeController).set_3d(false)
	await process_frame
	var balls_layer: Node2D = main.get_node("Table/Balls")
	var on_table: Vector2 = balls_layer.get_global_transform() * (TableGeometry.PLAYFIELD_SIZE * 0.5)
	_check(ui._handle_cue_ball_click(on_table), "table click handled")
	_check(not phys.get_ball(0).is_pocketed and gm.ball_in_hand and gm.can_shoot(), "click brings the cue ball back in hand")

	# --- APPLY(REPLAY でスクラッチして手球が落ちたままの結果を反映する) ---
	ui._timeline_back()
	await process_frame
	sc.fire(into)
	await _wait_evaluated()
	ui._timeline_back()
	await process_frame
	ui._replay()
	await _wait_evaluated()
	await _wait_stroke(ui)
	await process_frame
	_check(gm.cue_respawn_pending, "REPLAY scratch again before APPLY")
	var applied: Dictionary = _positions(phys)
	var history_before: int = refrain.history.size()
	ui._confirm_apply_refrain()
	_check(ui._refrain_apply_dialog.is_open(), "APPLY asks for confirmation")
	ui._refrain_apply_dialog.close()
	_check(refrain.mode_active, "cancel keeps REFRAIN")
	ui._apply_refrain()
	await process_frame
	_check(not refrain.mode_active and not ui._refrain_toolbar.visible, "APPLY ends REFRAIN")
	_check(not phys.get_ball(0).is_pocketed and gm.ball_in_hand, "APPLY after REPLAY scratch puts the cue ball back in hand")
	var moved: Dictionary = _positions(phys)
	applied[0] = moved[0]
	_check(_same(applied, moved, 0.0001), "APPLY keeps the practice result as the game")
	_check(refrain.history.size() == history_before - 1 and refrain.history[0]["data"] == into
			and refrain.live_shot_count == 1, "APPLY replaces shot -2 and newer in history")

	gm.setup_balls()
	await process_frame
	_check(not refrain.has_shot(1) and refrain.live_shot_count == 0, "rack reset clears history")

	print("problems=", _problems)
	quit()
