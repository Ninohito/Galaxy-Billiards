extends SceneTree
## 本番の2D表示ではキューを操作できず、操作しようとすると3Dに切り替わること、REFRAIN 中は2Dのキュー操作が残ること、
## 3Dで Shift を押している間はマップ表示を隠すことを確かめる(ヘッドレス)。
## 実行: <Godot> --headless --path . -s res://tests/view_switch.gd

var _problems: int = 0
var _evaluated: int = 0


func _init() -> void:
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	print("%s %s" % ["ok  " if ok else "FAIL", label])
	if not ok:
		_problems += 1


func _click(pos: Vector2, button: MouseButton = MOUSE_BUTTON_LEFT) -> void:
	var e: InputEventMouseButton = InputEventMouseButton.new()
	e.button_index = button
	e.position = pos
	e.global_position = pos
	e.pressed = true
	root.push_input(e, true)
	var r: InputEventMouseButton = e.duplicate()
	r.pressed = false
	root.push_input(r, true)


func _frames(count: int) -> void:
	for i in range(count):
		await process_frame


func _run() -> void:
	var main: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await _frames(5)
	var ui: UIController = main.get_node("GameUI")
	var gm: GameManager = main.get_node("GameManager")
	var sc: ShotController = main.get_node("ShotController")
	var view: ViewModeController = main.get_node("ViewModeController")
	# 起動時は3Dで、台は MapViewport の中にある。UI が持っている参照を使う
	var balls: Node2D = ui._balls_layer
	gm.shot_evaluated.connect(func(_f: Array[NineBallRules.FoulReason]) -> void: _evaluated += 1)

	# 手球を動かせる状態(ブレイク前)は外して、普通に打てる状態にする
	gm.ball_in_hand = false
	gm.ball_in_hand_behind_head_string = false

	# 本番: TAB で2Dマップに切り替えられる
	view.set_3d(false)
	await _frames(3)
	_check(not view.is_3d, "live: switch to 2D map")
	# 照準はカーソルに追従しない(固定のまま)
	var aim_before: Vector2 = ui.aim_direction
	ui.aim_locked = false
	await _frames(3)
	_check(ui.aim_direction == aim_before, "live 2D: aim does not follow the cursor")

	# 台の上(手球から離れた場所)をクリックすると3Dに切り替わり、キュー操作モードに入る
	var table_point: Vector2 = balls.get_global_transform_with_canvas() * (TableGeometry.PLAYFIELD_SIZE * Vector2(0.5, 0.25))
	_click(table_point)
	await _frames(2)
	_check(view.is_3d, "live 2D: click on the table switches to 3D")
	ui._end_mouse_aim()

	# 台の外のクリックでは切り替わらない
	view.set_3d(false)
	await _frames(3)
	_click(Vector2(4.0, 200.0))
	await _frames(2)
	_check(not view.is_3d, "live 2D: click outside the table stays 2D")

	# ホイール(照準の微調整)も3Dに切り替える(照準は変えない)
	aim_before = ui.aim_direction
	_click(table_point, MOUSE_BUTTON_WHEEL_UP)
	await _frames(2)
	_check(view.is_3d and ui.aim_direction == aim_before, "live 2D: wheel switches to 3D without turning the aim")

	# SHOOT(Enter)は3Dに切り替えてからゲージを動かす
	view.set_3d(false)
	await _frames(3)
	ui._on_shoot_pressed()
	await _frames(2)
	_check(view.is_3d and ui._gauge.running, "live 2D: SHOOT switches to 3D and starts the gauge")
	ui._cancel_charge()

	# 3D: 台の上でボタンを押した瞬間にキュー操作モードに入る(離しても続く)
	await _frames(3)
	var tv3: TableView3D = ui._view3d
	var projected: Variant = tv3.project_ball(main.get_node("PhysicsWorld").balls[1])
	var on_table: Variant = null if projected == null else Vector2((projected as Vector3).x, (projected as Vector3).y)
	_check(on_table != null and tv3.is_on_table(on_table), "3D: found a point on the table")
	if on_table != null:
		var press: InputEventMouseButton = InputEventMouseButton.new()
		press.button_index = MOUSE_BUTTON_LEFT
		press.position = on_table
		press.global_position = on_table
		press.pressed = true
		root.push_input(press, true)
		_check(ui.mouse_aiming, "3D: pressing on the table enters cue mode at once")
		var release: InputEventMouseButton = press.duplicate()
		release.pressed = false
		root.push_input(release, true)
		await _frames(2)
		_check(ui.mouse_aiming, "3D: releasing the button keeps cue mode")
		# ヘッドレスではマウスを固定できない: 待っても終わらず、カーソルを見せたまま続ける
		await create_timer(UIController.CAPTURE_TIMEOUT + 0.3).timeout
		_check(ui.mouse_aiming and ui.cue_mode_uncaptured, "3D: cue mode continues without the pointer lock")
		var aim_now: Vector2 = ui.aim_direction
		var move: InputEventMouseMotion = InputEventMouseMotion.new()
		move.position = on_table
		move.relative = Vector2(40.0, 0.0)
		move.screen_relative = Vector2(40.0, 0.0)
		root.push_input(move, true)
		await _frames(1)
		_check(ui.aim_direction != aim_now, "3D: moving the mouse turns the cue without the lock")
		# 上下の移動では撞点は動かない(ユーザー指示 案1: 照準を合わせている間に撞点がずれないように)
		var tip_now: float = ui.spin_y
		var aim_before_vertical: Vector2 = ui.aim_direction
		var up_move: InputEventMouseMotion = move.duplicate()
		up_move.relative = Vector2(0.0, -60.0)
		up_move.screen_relative = Vector2(0.0, -60.0)
		root.push_input(up_move, true)
		await _frames(1)
		_check(ui.spin_y == tip_now and ui.aim_direction == aim_before_vertical, "3D: moving the mouse up and down does not move the tip")
		_click(on_table)
		await _frames(2)
		_check(not ui.mouse_aiming and not ui.cue_mode_uncaptured, "3D: a click leaves cue mode")

	# 視点モードの右ドラッグは視点を回す(ユーザー指示 案1: キュー操作モードと同じく右ドラッグ = 視点)
	var rig: CameraRig3D = tv3._camera
	var yaw_before: float = rig._yaw_offset
	var right_press: InputEventMouseButton = InputEventMouseButton.new()
	right_press.button_index = MOUSE_BUTTON_RIGHT
	right_press.pressed = true
	right_press.position = Vector2(480.0, 200.0)
	right_press.global_position = right_press.position
	root.push_input(right_press, true)
	var right_move: InputEventMouseMotion = InputEventMouseMotion.new()
	right_move.position = right_press.position
	right_move.button_mask = MOUSE_BUTTON_MASK_RIGHT
	right_move.relative = Vector2(60.0, 0.0)
	right_move.screen_relative = Vector2(60.0, 0.0)
	root.push_input(right_move, true)
	var right_release: InputEventMouseButton = right_press.duplicate()
	right_release.pressed = false
	right_release.button_mask = 0
	root.push_input(right_release, true)
	await _frames(2)
	_check(not ui.mouse_aiming and not is_equal_approx(rig._yaw_offset, yaw_before),
			"3D: right drag turns the view (%.3f -> %.3f)" % [yaw_before, rig._yaw_offset])

	# Shift の俯瞰中はマップ表示を隠す(3D)
	await _frames(2)
	_check(not view.map_suppressed, "3D: map shown normally")
	var shift: InputEventKey = InputEventKey.new()
	shift.keycode = KEY_SHIFT
	shift.physical_keycode = KEY_SHIFT
	shift.pressed = true
	Input.parse_input_event(shift)
	await _frames(3)
	_check(view.map_suppressed, "3D: Shift overview hides the map")
	var shift_up: InputEventKey = shift.duplicate()
	shift_up.pressed = false
	Input.parse_input_event(shift_up)
	await _frames(3)
	_check(not view.map_suppressed, "3D: releasing Shift shows the map again")

	# 3Dでは狙う球(最小番号)の足元に輪が出て、球がうっすら光って明滅する。動いている間は出さない
	var tv: TableView3D = main.get_node("View3D/SubViewport/TableView3D")
	var phys: BilliardPhysicsWorld = main.get_node("PhysicsWorld")
	var lowest: BallState = NineBallRules.get_lowest_target(phys.balls)
	var li: int = tv._bound.find(lowest)
	var glow_min: float = 1.0
	var glow_max: float = 0.0
	var others_dark: bool = true
	for k in range(200):
		await process_frame
		for i in range(tv._ball_nodes.size()):
			var g: float = (tv._ball_nodes[i].material_override as ShaderMaterial).get_shader_parameter("highlight")
			if i == li:
				glow_min = minf(glow_min, g)
				glow_max = maxf(glow_max, g)
			elif g != 0.0:
				others_dark = false
	_check(tv._target_ring.visible and lowest != null and lowest.ball_id == 1, "3D: ring on the lowest target")
	_check(glow_max > 0.15 and glow_min < glow_max * 0.5 and others_dark, "3D: target glow blinks (%.2f-%.2f), others unlit" % [glow_min, glow_max])

	# REFRAIN 中は2Dのキュー操作が残る: 打って履歴を作り、モードに入る
	var data: ShotData = ShotData.new()
	data.aim_direction = Vector2.RIGHT
	data.power = 0.3
	sc.fire(data)
	await _frames(2)
	_check(not tv._target_ring.visible, "3D: target ring hidden while balls move")
	while _evaluated == 0:
		await process_frame
	await _frames(3)
	ui._enter_refrain(1)
	await _frames(3)
	view.set_3d(false)
	await _frames(3)
	var locked_before: bool = ui.aim_locked
	_click(table_point)
	await _frames(2)
	_check(not view.is_3d and ui.aim_locked != locked_before, "REFRAIN 2D: click toggles the aim lock and stays 2D")

	print("problems=%d" % _problems)
	quit()
