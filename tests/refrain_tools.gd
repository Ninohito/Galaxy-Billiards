extends SceneTree
## REFRAIN の道具(SLOW・PAUSE / STEP・LAYOUT)を確認する(main.tscn を使う、ヘッドレス)。
##  - SLOW: 等速 → 1/2 → 1/4 → 等速。遅くしても結果は同じで、物理の刻みの進み方だけが遅くなる
##  - PAUSE: ショット中に止めると球が止まったまま。STEP で少しずつ進み、再開すると同じ結果になる。ストロークの演出中も止まる。
##    止まりきったら一時停止は解ける。モードを抜けると等速に戻る
##  - LAYOUT: 今の盤面を保存し(ファイルに残る)、本番からその配置で REFRAIN に入れる。タイムラインは空から始まり、
##    打つと左矢印で配置に戻れる。モード中に読み込むとタイムラインを置き換える。EXIT で本番に戻る。DELETE で消える
## 実行: <Godot> --headless --path . -s res://tests/refrain_tools.gd

const TEST_LAYOUT_PATH: String = "user://test_layouts.cfg"

var _problems: int = 0
var _evaluated: int = 0
var _steps: int = 0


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


func _frames(n: int) -> void:
	for i in range(n):
		await process_frame


func _wait_evaluated() -> void:
	var before: int = _evaluated
	var frames: int = 0
	while _evaluated == before and frames < 20000:
		await process_frame
		frames += 1


func _run() -> void:
	GameSettings.ensure_loaded()
	LayoutStore.path = TEST_LAYOUT_PATH
	if FileAccess.file_exists(TEST_LAYOUT_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_LAYOUT_PATH))
	var main: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await _frames(5)
	var ui: UIController = main.get_node("GameUI")
	var gm: GameManager = main.get_node("GameManager")
	var sc: ShotController = main.get_node("ShotController")
	var phys: BilliardPhysicsWorld = main.get_node("PhysicsWorld")
	var refrain: RefrainManager = main.get_node("RefrainManager")
	var toolbar: RefrainToolbar = ui._refrain_toolbar
	gm.shot_evaluated.connect(func(_f: Array[NineBallRules.FoulReason]) -> void: _evaluated += 1)
	phys.stepped.connect(func() -> void: _steps += 1)
	_check(not toolbar.has_node("MarksButton"), "the MARKS button is gone (user: not needed)")

	var brk: ShotData = ShotData.new()
	brk.aim_direction = Vector2(1.0, 0.004).normalized()
	brk.power = 2.0
	brk.cue_kind = CueType.Kind.BREAK
	sc.fire(brk)
	await _wait_evaluated()
	var after_break: Dictionary = _positions(phys)
	await _frames(2)

	# --- SLOW ---
	ui._enter_refrain(1)
	await _frames(2)
	_check(refrain.mode_active and is_equal_approx(refrain.slow_scale(), 1.0), "REFRAIN starts at normal speed")
	refrain.cycle_slow()
	await _frames(1)
	_check(is_equal_approx(phys.playback_scale, 0.5) and toolbar._slow_button.text == String(TranslationServer.translate("SLOW 1/%d")) % 2, "SLOW: 1/2")
	var t0: int = Time.get_ticks_usec()
	_steps = 0
	sc.fire(brk)
	await _wait_evaluated()
	var rate: float = float(_steps) / (float(Time.get_ticks_usec() - t0) / 1000000.0)
	_check(_same(after_break, _positions(phys), 0.001), "SLOW 1/2 gives the same result")
	_check(rate > 45.0 and rate < 66.0, "SLOW 1/2 runs about 60 physics steps per second (%.1f)" % rate)
	refrain.cycle_slow()
	await _frames(1)
	_check(is_equal_approx(phys.playback_scale, 0.25) and toolbar._slow_button.text == String(TranslationServer.translate("SLOW 1/%d")) % 4, "SLOW: 1/4")
	refrain.cycle_slow()
	await _frames(1)
	_check(is_equal_approx(phys.playback_scale, 1.0) and toolbar._slow_button.text == "SLOW OFF", "SLOW: back to normal")

	# --- PAUSE / STEP ---
	ui._timeline_back()
	await _frames(1)
	_check(toolbar._pause_button.disabled and toolbar._step_button.disabled, "PAUSE / STEP cannot be pressed before a shot")
	sc.fire(brk)
	await _frames(8)
	ui._toggle_refrain_pause()
	await _frames(1)
	var frozen: Dictionary = _positions(phys)
	_steps = 0
	await _frames(30)
	_check(refrain.is_paused() and _steps == 0 and _same(frozen, _positions(phys), 0.0), "PAUSE freezes the balls")
	_check(toolbar._pause_button.text == "RESUME (P)" and not toolbar._step_button.disabled, "toolbar: RESUME and STEP")
	ui._step_refrain_frame()
	await _frames(10)
	_check(_steps >= 3 and _steps <= 5 and not _same(frozen, _positions(phys), 0.0001),
			"STEP advances one frame (%d physics steps)" % _steps)
	_steps = 0
	await _frames(10)
	_check(_steps == 0, "still paused after the step")
	ui._toggle_refrain_pause()
	await _wait_evaluated()
	_check(not refrain.is_paused() and _same(after_break, _positions(phys), 0.001), "resume: the same result")

	# ストロークの演出中も止まる。コマ送りで打って、止まりきると一時停止が解ける
	ui._timeline_back()
	await _frames(1)
	ui._replay()
	ui._toggle_refrain_pause()
	await _frames(60)
	_check(refrain.is_paused() and ui._stroke.is_active() and not phys.is_any_moving(), "PAUSE also holds the cue stroke")
	var guard: int = 0
	var before_eval: int = _evaluated
	while _evaluated == before_eval and guard < 4000:
		ui._step_refrain_frame()
		await _frames(3)
		guard += 1
	await _frames(2)
	_check(_evaluated > before_eval and not refrain.is_paused(), "stepping to the end of the shot lifts the pause")
	_check(_same(after_break, _positions(phys), 0.001), "stepped shot gives the same result")
	refrain.cycle_slow()
	ui._exit_refrain()
	await _frames(2)
	_check(not refrain.mode_active and is_equal_approx(phys.playback_scale, 1.0) and not phys.playback_paused,
			"leaving REFRAIN resets the speed")

	# --- LAYOUT ---
	await _frames(2)
	var saved_board: Dictionary = _positions(phys)
	ui._open_layout_panel()
	await _frames(1)
	_check(ui._layout_panel.is_open() and not ui._layout_panel._save_buttons[0].disabled, "LAYOUT panel opens from the game")
	ui._save_layout(0)
	ui._layout_panel.close()
	var stored: Dictionary = LayoutStore.load_slot(0)
	var restored_ok: bool = not stored.is_empty()
	if restored_ok:
		for entry in stored["snapshot"]["balls"]:
			var s: BallState = phys.get_ball(int(entry["id"]))
			restored_ok = restored_ok and (entry["position"] as Vector2) == s.position and bool(entry["pocketed"]) == s.is_pocketed
	_check(restored_ok and FileAccess.file_exists(TEST_LAYOUT_PATH), "the layout is saved to the file and reads back the same")
	# 本番でもう1本打って盤面を変える
	var move: ShotData = ShotData.new()
	move.aim_direction = Vector2(0, 1) if phys.get_ball(0).position.y < TableGeometry.PLAYFIELD_SIZE.y * 0.5 else Vector2(0, -1)
	move.power = 0.4
	sc.fire(move)
	await _wait_evaluated()
	await _frames(2)
	var live_board: Dictionary = _positions(phys)
	ui._load_layout(0)
	await _frames(2)
	_check(refrain.mode_active and _same(saved_board, _positions(phys), 0.0), "LOAD enters REFRAIN with the saved layout")
	_check(refrain.timeline.is_empty() and not refrain.can_back() and toolbar._replay_button.disabled,
			"the timeline starts empty (no back, no REPLAY)")
	sc.fire(move)
	await _wait_evaluated()
	await _frames(2)
	_check(refrain.timeline.size() == 1 and refrain.can_back() and not toolbar._replay_button.disabled, "a shot from the layout joins the timeline")
	ui._timeline_back()
	await _frames(2)
	_check(_same(saved_board, _positions(phys), 0.0), "left arrow returns to the layout")
	ui._replay()
	await _wait_evaluated()
	await _frames(2)
	_check(refrain.position == 1, "REPLAY works from the layout")
	ui._open_layout_panel()
	await _frames(1)
	_check(ui._layout_panel.is_open() and not ui._layout_panel._load_buttons[0].disabled, "LAYOUT panel opens from the toolbar")
	ui._load_layout(0)
	await _frames(2)
	_check(refrain.timeline.is_empty() and _same(saved_board, _positions(phys), 0.0), "loading in REFRAIN replaces the timeline")
	ui._exit_refrain()
	await _frames(2)
	_check(not refrain.mode_active and _same(live_board, _positions(phys), 0.0), "EXIT returns to the game board")
	ui._layout_panel._delete(0)
	_check(LayoutStore.load_slot(0).is_empty(), "DELETE clears the slot")

	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_LAYOUT_PATH))
	main.queue_free()
	await _frames(2)
	print("problems=", _problems)
	quit()
