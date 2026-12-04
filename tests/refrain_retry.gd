extends SceneTree
## REFRAIN モードを確認する(main.tscn を使う、ヘッドレス)。
##  - 本番のショットが履歴(最大3本)に入り、本番の試合の数が増える
##  - 2つ前(ブレイク)を選んでモードに入ると、そのショットを打つ前の配置・照準・撞点・キューに戻り、元の軌跡が出る
##  - モード中に同じショットを打つと元と同じ結果になる(物理が決定的)。モード中のショットは履歴に入らない
##  - RETRY で打つ前に戻り、打ち直した軌跡が前回の軌跡になる。REPLAY で元のショットと同じ結果になる
##  - ショット中の RETRY、軌跡の表示のオン/オフ、モード中は R が効かないこと
##  - EXIT で本番の盤面と UI の状態に戻る。R で履歴が消える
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
	second.aim_direction = Vector2(0, 1) if cue.position.y < 104 else Vector2(0, -1)
	second.power = 0.3
	sc.fire(second)
	await _wait_evaluated()
	await process_frame
	var live: Dictionary = _positions(phys)
	var live_cue: CueType.Kind = ui.cue_kind
	_check(refrain.history.size() == 2 and refrain.live_shot_count == 2, "second shot recorded (count 2)")
	await process_frame
	_check(ui._refrain_button.self_modulate != Color.WHITE, "REFRAIN button blinks after the 2nd shot")

	# 2つ前(ブレイク)の練習
	ui._enter_refrain(2)
	await process_frame
	_check(refrain.mode_active and refrain.mode_index == 2, "entered REFRAIN on shot -2")
	_check(_same(start, _positions(phys), 0.0001), "layout is the one before the break")
	_check(ui.cue_kind == CueType.Kind.BREAK and ui.aim_direction.is_equal_approx(brk.aim_direction), "cue and aim restored")
	_check(is_equal_approx(ui.spin_x, 0.3) and is_equal_approx(ui.spin_y, -0.4), "spin restored")
	_check(not refrain.shown_trails().is_empty(), "original trails shown")
	_check(ui._refrain_toolbar.visible, "toolbar visible in REFRAIN")
	_check(ui._refrain_button.self_modulate == Color.WHITE, "blink stops in REFRAIN")

	sc.fire(brk)
	await _wait_evaluated()
	_check(_same(after_break, _positions(phys), 0.001), "same shot in REFRAIN gives the original result")
	_check(refrain.history.size() == 2 and refrain.live_shot_count == 2, "REFRAIN shots do not touch history")

	ui._retry()
	await process_frame
	_check(_same(start, _positions(phys), 0.0001) and gm.can_shoot(), "RETRY restores the layout")
	_check(gm.ball_in_hand and gm.ball_in_hand_behind_head_string, "break ball-in-hand restored")

	ui._replay()
	_check(ui._stroke.is_active(), "REPLAY starts the stroke")
	await _wait_evaluated()
	_check(_same(after_break, _positions(phys), 0.001), "REPLAY gives the original result")

	ui._retry()
	await process_frame
	sc.fire(brk)
	for i in range(20):
		await process_frame
	_check(phys.is_any_moving(), "balls moving before mid-shot RETRY")
	ui._retry()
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

	gm.setup_balls()
	await process_frame
	_check(not refrain.has_shot(1) and refrain.live_shot_count == 0, "rack reset clears history")

	print("problems=", _problems)
	quit()
