extends SceneTree
## キューを立てたショット(マッセ)の確認(ヘッドレス)。
##  物理(ShotController.shot_state と摩擦):
##  - 角度 0 なら、従来の spin_for / side_spin_for と同じ。
##  - 台に沿う速さは cos(角度) 倍。縦のずれによる回転は角度によらない。
##  - 立てて右を撞くと右へ、左を撞くと左へ曲がり(左右対称)、角度が大きいほどよく曲がる。横を撞かなければ曲がらない。
##  - 曲がるのは滑っている間だけで、転がりになると真っすぐ進む。
##  操作(main.tscn):
##  - キュー操作モードの中ボタンの上下で、PLAY は角度が変わり(上限で止まる)、撞点Yは変わらない。BREAK は従来どおり撞点Yが変わる。
##  - ShotData に角度が入り、角度の図は立てたときだけ出る。REFRAIN から本番に戻ると角度も戻る。
## 実行: <Godot> --headless --path . -s res://tests/masse_shots.gd

var _problems: int = 0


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
	_physics_checks()
	await _ui_checks()
	print("problems=%d" % _problems)
	quit()


func _physics_checks() -> void:
	var aim: Vector2 = Vector2.RIGHT
	var flat: Dictionary = ShotController.shot_state(aim, 1.0, 0.4, -0.6, 0.0)
	var v0: Vector2 = ShotController.squirt_direction(aim, 0.4) * ShotController.shot_speed(1.0, CueType.Kind.PLAY)
	_check((flat["velocity"] as Vector2).is_equal_approx(v0)
			and (flat["spin"] as Vector2).is_equal_approx(ShotController.spin_for(v0, -0.6))
			and is_equal_approx(float(flat["side_spin"]), ShotController.side_spin_for(v0.length(), 0.4)),
			"elevation 0 matches the level-cue formulas")
	var steep: Dictionary = ShotController.shot_state(aim, 1.0, 0.0, -0.6, 60.0)
	print("  steep v=%s spin=%s expected v=%.2f spin=%s" % [steep["velocity"], steep["spin"],
			v0.length() * cos(deg_to_rad(60.0)), ShotController.spin_for(Vector2.RIGHT * v0.length(), -0.6)])
	_check(is_equal_approx((steep["velocity"] as Vector2).length(), v0.length() * cos(deg_to_rad(60.0)))
			and (steep["spin"] as Vector2).is_equal_approx(ShotController.spin_for(Vector2.RIGHT * v0.length(), -0.6)),
			"elevated: speed along the table is cos(angle), draw/follow spin unchanged")
	var capped: Dictionary = ShotController.shot_state(aim, 1.0, 0.0, 0.0, 30.0, CueType.Kind.BREAK)
	_check(is_equal_approx((capped["velocity"] as Vector2).length(), ShotController.shot_speed(1.0, CueType.Kind.BREAK)),
			"BREAK cue cannot be raised")

	var world: BilliardPhysicsWorld = BilliardPhysicsWorld.new()
	root.add_child(world)
	world.set_process(false)
	var line: String = "lateral drift (scale 1.0 px, + = right of the launch line) PLAY 50%, tip x ±0.85:"
	var drift: Dictionary = {}
	for elevation in [0.0, 30.0, 60.0]:
		for side in [-1.0, 0.0, 1.0]:
			var r: Dictionary = _run_shot(world, side, elevation)
			drift[Vector2(elevation, side)] = r["drift"]
			line += "  e%d x%+d:%+.1f" % [elevation, side, float(r["drift"]) / TableGeometry.WORLD_SCALE]
			if bool(r["near_rail"]):
				_check(false, "e%d x%+d reached a cushion (drift not comparable)" % [elevation, side])
			if elevation == 60.0 and side == 1.0:
				_check(bool(r["straight_after"]), "after the slip ends the ball runs straight")
	print(line)
	var d: Callable = func(e: float, s: float) -> float: return float(drift[Vector2(e, s)])
	_check(absf(d.call(60.0, 0.0)) < 0.01 and absf(d.call(0.0, 0.0)) < 0.01, "no side tip: no curve")
	_check(d.call(60.0, 1.0) > 10.0 * TableGeometry.WORLD_SCALE and d.call(60.0, -1.0) < -10.0 * TableGeometry.WORLD_SCALE,
			"raised cue: right english curves right, left curves left")
	_check(is_equal_approx(d.call(60.0, 1.0), -d.call(60.0, -1.0)), "left and right curves are mirror images")
	_check(d.call(60.0, 1.0) > d.call(30.0, 1.0) and d.call(30.0, 1.0) > d.call(0.0, 1.0),
			"the steeper the cue, the more it curves (level cue: none)")
	world.queue_free()


## 台の中央の左寄りから右へ強さ 50%(転がりの摩擦を減らしてから、60% では 60° の球が奥のクッションに届くため)・撞点の横 ±0.85 で撞き(横回転を強くしてから、横いっぱいでは台の中央から
## 長いクッションまで曲がって届くため)、止まるかクッションの近くに来たときの、打ち出した向きの線からの横のずれ
## (画面の下 = 右が +)を返す(クッションでの曲がりを入れないため)。
func _run_shot(world: BilliardPhysicsWorld, side: float, elevation: float) -> Dictionary:
	var size: Vector2 = TableGeometry.PLAYFIELD_SIZE
	var r: float = TableGeometry.BALL_RADIUS
	var start: Vector2 = Vector2(size.x * 0.1, size.y * 0.5)
	var cue: BallState = BallState.new(0, start)
	var states: Array[BallState] = [cue]
	world.setup(states)
	var shot: Dictionary = ShotController.shot_state(Vector2.RIGHT, 0.5, side * 0.85, 0.0, elevation)
	world.set_ball_velocity(0, shot["velocity"], shot["spin"], shot["side_spin"])
	var launch: Vector2 = (shot["velocity"] as Vector2).normalized()
	var right: Vector2 = launch.rotated(PI * 0.5)
	var straight_after: bool = true
	var rolling_dir: Vector2 = Vector2.ZERO
	var steps: int = 0
	var near_rail: bool = false
	while cue.velocity != Vector2.ZERO and steps < 120 * 30:
		world.step(BilliardPhysicsWorld.FIXED_DT)
		steps += 1
		var p: Vector2 = cue.position
		if p.x < r * 2.0 or p.y < r * 2.0 or p.x > size.x - r * 2.0 or p.y > size.y - r * 2.0:
			near_rail = true
			break
		if cue.velocity != Vector2.ZERO and cue.velocity.is_equal_approx(cue.spin):
			if rolling_dir == Vector2.ZERO:
				rolling_dir = cue.velocity.normalized()
			elif cue.velocity.normalized().distance_to(rolling_dir) > 0.0001:
				straight_after = false
	return {"drift": (cue.position - start).dot(right), "near_rail": near_rail,
			"straight_after": straight_after and rolling_dir != Vector2.ZERO}


func _ui_checks() -> void:
	var main: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await _frames(5)
	var ui: UIController = main.get_node("GameUI")
	var gm: GameManager = main.get_node("GameManager")
	gm.ball_in_hand = false
	ui.set_cue_kind(CueType.Kind.PLAY)
	await _swap_done(ui)
	# 矢印ボタンと E/Q(ブラウザ向けの操作): 水平でも縮んだ枠に矢印が出て、押すと立つ。キュー操作モードでなくてよい
	await _frames(30)
	var view0: CueElevationView = ui._elevation_view
	_check(view0.is_controls_shown() and not view0.is_shown() and ui._elevation_buttons[1].visible,
			"level PLAY cue: the small ANGLE tab with arrows is shown, the diagram is not")
	ui._elevation_buttons[1].pressed.emit()
	_check(is_equal_approx(ui.cue_elevation(), UIController.ELEVATION_BUTTON_STEP_DEG), "the up arrow raises the cue")
	ui._unhandled_input(_key(KEY_E))
	ui._unhandled_input(_key(KEY_E, true))
	_check(is_equal_approx(ui.cue_elevation(), UIController.ELEVATION_BUTTON_STEP_DEG + 2.0 * UIController.ELEVATION_KEY_STEP_DEG),
			"E raises the cue (and repeats while held)")
	ui._unhandled_input(_key(KEY_Q))
	ui._elevation_buttons[0].pressed.emit()
	ui._elevation_buttons[0].pressed.emit()
	_check(ui.cue_elevation() == 0.0, "Q and the down arrow lower the cue (not below level)")
	# 角度の枠の右クリック: PLAY は 0° に戻す、JUMP は 30° ⇔ 60°
	var right_click: InputEventMouseButton = InputEventMouseButton.new()
	right_click.button_index = MOUSE_BUTTON_RIGHT
	right_click.pressed = true
	ui._elevations[CueType.Kind.PLAY] = 42.0
	ui._elevation_view._on_frame_input(right_click)
	_check(ui.cue_elevation() == 0.0, "right-click on the angle frame resets the PLAY cue to level")
	# 実際の入力としても枠に届く(ほかの UI に取られない)
	ui._elevations[CueType.Kind.PLAY] = 42.0
	await _frames(12)
	var frame_center: Vector2 = ui._elevation_view._frame.get_global_rect().get_center()
	var routed: InputEventMouseButton = right_click.duplicate()
	routed.position = frame_center
	routed.global_position = frame_center
	root.push_input(routed, true)
	var routed_up: InputEventMouseButton = routed.duplicate()
	routed_up.pressed = false
	root.push_input(routed_up, true)
	await _frames(2)
	_check(ui.cue_elevation() == 0.0, "a real right-click on the angle frame reaches it")
	ui.set_cue_kind(CueType.Kind.JUMP)
	await _frames(12)
	var jump_seen: Array[float] = []
	ui._elevations[CueType.Kind.JUMP] = 30.0
	for i in range(3):
		ui._elevation_view._on_frame_input(right_click)
		jump_seen.append(ui.cue_elevation())
	ui._elevations[CueType.Kind.JUMP] = 45.0
	ui._elevation_view._on_frame_input(right_click)
	jump_seen.append(ui.cue_elevation())
	_check(jump_seen == [60.0, 30.0, 60.0, 30.0], "right-click switches JUMP between 30 and 60 (other angles go to 30): %s" % [jump_seen])
	ui._elevations[CueType.Kind.JUMP] = CueType.default_elevation(CueType.Kind.JUMP)
	ui.set_cue_kind(CueType.Kind.PLAY)
	await _frames(12)
	var x0: float = ui.spin_x
	ui._unhandled_input(_key(KEY_D))
	ui._unhandled_input(_key(KEY_D, true))
	_check(is_equal_approx(ui.spin_x, x0 + 2.0 * UIController.SPIN_KEY_STEP), "D moves the tip right (and repeats while held)")
	ui._unhandled_input(_key(KEY_A))
	ui._unhandled_input(_key(KEY_A))
	_check(is_equal_approx(ui.spin_x, x0), "A moves the tip left")
	var y0: float = ui.spin_y
	var elev0: float = ui.cue_elevation()
	ui._unhandled_input(_key(KEY_W))
	ui._unhandled_input(_key(KEY_W, true))
	_check(is_equal_approx(ui.spin_y, y0 + 2.0 * UIController.SPIN_KEY_STEP) and ui.cue_elevation() == elev0,
			"W moves the tip up (not the cue angle)")
	ui._unhandled_input(_key(KEY_S))
	ui._unhandled_input(_key(KEY_S))
	_check(is_equal_approx(ui.spin_y, y0), "S moves the tip down")
	# ヘッドレスではマウスを固定できず、次のフレームでキュー操作モードが解ける。同じフレームの中で操作する
	ui._toggle_mouse_aim()
	_check(ui.mouse_aiming, "entered cue mode")
	var spin_before: float = ui.spin_y
	ui._input_3d(_middle_drag(Vector2(0.0, -100.0)))
	_check(is_equal_approx(ui.cue_elevation(), 100.0 * UIController.CUE_ELEVATION_SENSITIVITY)
			and is_equal_approx(ui.spin_y, spin_before), "PLAY: middle drag up raises the cue (tip height unchanged)")
	ui._input_3d(_middle_drag(Vector2(0.0, -2000.0)))
	_check(is_equal_approx(ui.cue_elevation(), CueType.max_elevation(CueType.Kind.PLAY)), "elevation stops at the PLAY limit")
	ui._input_3d(_middle_drag(Vector2(0.0, 300.0)))
	var raised: float = ui.cue_elevation()
	_check(is_equal_approx(ui.build_shot_data().cue_elevation, raised), "ShotData carries the elevation")
	await _frames(30)
	_check(ui._elevation_view.is_shown() and ui._elevation_view._value.text == String(TranslationServer.translate("%d deg")) % roundi(raised),
			"the angle diagram appears with the value")
	var view: CueElevationView = ui._elevation_view
	ui._spin_control.set_spin(0.0, 0.5)
	await _frames(2)
	var high: Vector2 = view.tip_contact_offset()
	ui._spin_control.set_spin(0.0, -0.5)
	await _frames(2)
	var low: Vector2 = view.tip_contact_offset()
	ui._spin_control.set_spin(0.0, 0.0)
	await _frames(2)
	_check(high.y < low.y and view._kind == CueType.Kind.PLAY, "the diagram shows the tip height (higher tip, higher mark) and the cue kind")

	# BREAK は立てられない: 中ボタンの上下は撞点Y
	ui._end_mouse_aim()
	ui.set_cue_kind(CueType.Kind.BREAK)
	await _swap_done(ui)
	ui._toggle_mouse_aim()
	spin_before = ui.spin_y
	ui._input_3d(_middle_drag(Vector2(0.0, 50.0)))
	_check(ui.cue_elevation() == 0.0 and not is_equal_approx(ui.spin_y, spin_before), "BREAK: middle drag still moves the tip height")
	await _frames(60)
	_check(not ui._elevation_view.is_shown() and not ui._elevation_view.is_controls_shown(),
			"BREAK: no angle diagram and no arrows (cannot be raised)")
	ui._end_mouse_aim()
	ui.set_cue_kind(CueType.Kind.PLAY)
	await _swap_done(ui)
	await _frames(2)
	_check(is_equal_approx(ui.cue_elevation(), raised), "each cue keeps its own angle")

	# 立てたまま打って、REFRAIN の UI の記録に角度が入る
	var evaluated: Array[int] = [0]
	gm.shot_evaluated.connect(func(_f: Array[NineBallRules.FoulReason]) -> void: evaluated[0] += 1)
	var data: ShotData = ui.build_shot_data()
	data.power = 0.3
	(main.get_node("ShotController") as ShotController).fire(data)
	await _frames(20)
	var shot_alpha: float = view.current_alpha()
	while evaluated[0] < 1:
		await process_frame
	await _frames(30)
	_check(view.is_shown() and shot_alpha <= CueElevationView.SHOT_ALPHA + 0.01 and is_equal_approx(view.current_alpha(), 1.0),
			"the angle diagram is translucent during the shot (%.2f) and opaque again after (%.2f)" % [shot_alpha, view.current_alpha()])
	ui._end_mouse_aim()
	ui._enter_refrain(1)
	await _frames(3)
	ui._elevations[CueType.Kind.PLAY] = 0.0
	ui._exit_refrain()
	await _frames(2)
	_check(is_equal_approx(ui.cue_elevation(), raised), "leaving REFRAIN restores the live elevation")
	main.queue_free()
	await _frames(2)


## キューの持ち替えの演出が終わるまで待つ(演出中は打てない)。
func _swap_done(ui: UIController) -> void:
	var guard: int = 0
	while ui._cue_swap_time >= 0.0 and guard < 600:
		await process_frame
		guard += 1
	await _frames(2)


func _middle_drag(rel: Vector2) -> InputEventMouseMotion:
	var e: InputEventMouseMotion = InputEventMouseMotion.new()
	e.button_mask = MOUSE_BUTTON_MASK_MIDDLE
	e.relative = rel
	e.screen_relative = rel
	return e


func _key(code: Key, echo: bool = false) -> InputEventKey:
	var e: InputEventKey = InputEventKey.new()
	e.keycode = code
	e.pressed = true
	e.echo = echo
	return e
