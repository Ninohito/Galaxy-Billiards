extends SceneTree
## 画面の見た目を確かめるためのキャプチャ(ウィンドウを開いて実行する。--headless では描画されない)。
## 3D表示・2D表示・SETTINGS を開いた画面、ブレイク後に REFRAIN に入った画面(軌跡)、タイトル画面、
## AI 対戦(AI が構えている画面・ラックの決着)を build/screen_*.png に保存する。
## 実行: <Godot> --path . -s res://tests/capture_screens.gd(日本語: 末尾に -- ja。build/screen_ja_*.png に保存。設定は保存しない)


func _init() -> void:
	_run.call_deferred()


var _prefix: String = ""


func _run() -> void:
	GameSettings.ensure_loaded()
	var saved_language: String = GameSettings.language
	if "ja" in OS.get_cmdline_user_args():
		GameSettings.language = "ja"
		_prefix = "ja_"
	else:
		GameSettings.language = "en"
	GameSettings.apply_engine()
	var main: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await _frames(90)
	_save("3d")
	# キューを立てた構え(PLAY 45°・右を撞く)と角度の図
	var ui_masse: UIController = main.get_node("GameUI")
	(main.get_node("GameManager") as GameManager).ball_in_hand = false
	ui_masse.set_cue_kind(CueType.Kind.PLAY)
	await _frames(40)
	ui_masse._elevations[CueType.Kind.PLAY] = 45.0
	ui_masse._spin_control.set_spin(0.8, 0.0)
	await _frames(60)
	_save("masse")
	# JUMP キュー 60°・撞点を下に(角度の図にキューの見た目と撞点)
	ui_masse.set_cue_kind(CueType.Kind.JUMP)
	await _frames(40)
	ui_masse._elevations[CueType.Kind.JUMP] = 60.0
	ui_masse._spin_control.set_spin(0.0, -0.6)
	await _frames(60)
	_save("jump")
	# PLAY を水平に: 角度の図は消え、矢印と ANGLE だけの小さな枠になる
	ui_masse.set_cue_kind(CueType.Kind.PLAY)
	ui_masse._elevations[CueType.Kind.PLAY] = 0.0
	await _frames(60)
	_save("cue_level")
	ui_masse._elevations[CueType.Kind.JUMP] = CueType.default_elevation(CueType.Kind.JUMP)
	ui_masse._elevations[CueType.Kind.PLAY] = 0.0
	ui_masse._spin_control.set_spin(0.0, 0.0)
	ui_masse.set_cue_kind(CueType.Kind.BREAK)
	await _frames(40)
	var view_mode: ViewModeController = main.get_node("ViewModeController")
	view_mode.set_3d(false)
	await _frames(40)
	_save("2d")
	var settings: Node = main.get_node("GameUI/SettingsPanel")
	settings.call("open")
	await _frames(10)
	_save("settings")
	settings.call("close")
	# ブレイクを打って REFRAIN に入り、そのショットの軌跡を表示する(2D と 3D)
	var game: GameManager = main.get_node("GameManager")
	var evaluated: Array[int] = [0]
	game.shot_evaluated.connect(func(_f: Array[NineBallRules.FoulReason]) -> void: evaluated[0] += 1)
	var brk: ShotData = ShotData.new()
	brk.aim_direction = Vector2(1.0, 0.004).normalized()
	brk.power = 2.0
	brk.cue_kind = CueType.Kind.BREAK
	(main.get_node("ShotController") as ShotController).fire(brk)
	while evaluated[0] == 0:
		await process_frame
	await _frames(5)
	var ui: UIController = main.get_node("GameUI")
	ui._enter_refrain(1)
	(main.get_node("RefrainManager") as RefrainManager).cycle_slow()  # ツールバーに SLOW 1/2 を出す
	await _frames(20)
	_save("trails_2d")
	view_mode.set_3d(true)
	await _frames(60)
	_save("trails_3d")
	# REFRAIN メニュー・APPLY の確認・ファウル表示(2D)
	view_mode.set_3d(false)
	ui._sync_refrain_panel()
	(main.get_node("GameUI/RefrainPanel") as Node).call("open")
	await _frames(20)
	_save("refrain_menu")
	(main.get_node("GameUI/RefrainPanel") as Node).call("close")
	# LAYOUT(配置の記録)の画面: 2つの枠に保存した状態(テスト用のファイル)
	LayoutStore.path = "user://capture_layouts.cfg"
	LayoutStore.save_slot(0, game.capture_snapshot())
	LayoutStore.save_slot(2, game.capture_snapshot())
	ui._open_layout_panel()
	await _frames(10)
	_save("refrain_layout")
	ui._layout_panel.close()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(LayoutStore.path))
	LayoutStore.path = "user://layouts.cfg"
	var dialog: Node = main.get_node("GameUI/RefrainApplyDialog")
	dialog.call("set_message", tr("THE RESULT ON THE TABLE BECOMES THE GAME.\nREFRAIN ENDS.") + "\n"
			+ tr("%d LATER SHOTS IN THE GAME ARE DISCARDED.") % 2)
	dialog.call("open")
	await _frames(10)
	_save("apply_dialog")
	dialog.call("close")
	ui._foul_label.text = ui._foul_message([NineBallRules.FoulReason.NO_BALL_CONTACT, NineBallRules.FoulReason.SCRATCH])
	ui._foul_panel.visible = true
	await _frames(5)
	_save("foul")
	# REFRAIN メニュー(ADVICE)
	ui._exit_refrain()
	await _frames(5)
	ui._sync_refrain_panel()
	(main.get_node("GameUI/RefrainPanel") as Node).call("open")
	await _frames(10)
	_save("refrain_advice")
	(main.get_node("GameUI/RefrainPanel") as Node).call("close")
	# タイトル画面(仮)・AI 対戦(AI が考えている間)・ラックの決着
	var title: TitleScreen = main.get_node("TitleScreen")
	title.show_title()
	await _frames(10)
	_save("title")
	title.call("_close")
	var match_manager: MatchManager = main.get_node("MatchManager")
	view_mode.set_3d(true)
	match_manager.start_vs_ai(AiPlayer.Level.NORMAL)
	match_manager.current = MatchManager.AI
	match_manager.foul_streaks[1] = 2
	game.set("_break_pending", false)
	game.ball_in_hand = false
	var ai: AiPlayer = main.get_node("AiPlayer")
	ai.think_seconds_range = Vector2(0.7, 0.7)
	var waited: int = 0
	while ai.phase != AiPlayer.Phase.AIMING and waited < 600:
		await process_frame
		waited += 1
	await _frames(30)
	_save("vs_cpu")
	match_manager.ai_plays_both = false
	match_manager.set("rack_over", true)
	match_manager.last_winner = MatchManager.HUMAN
	match_manager.scores = [3, 2]
	await _frames(10)
	_save("rack_won")
	# ラックの振り返り(プレイヤーのファウルを選んだ画面)
	match_manager.start_vs_ai(AiPlayer.Level.NORMAL)
	game.set("_break_pending", false)
	game.ball_in_hand = false
	evaluated[0] = 0
	var miss: ShotData = ShotData.new()
	miss.aim_direction = Vector2.UP
	miss.power = 0.4
	(main.get_node("ShotController") as ShotController).fire(miss)
	while evaluated[0] == 0:
		await process_frame
	match_manager.set("rack_over", true)
	match_manager.last_winner = MatchManager.AI
	ui.open_review()
	var review: MatchReview = main.get_node("MatchReview")
	while not review.is_done():
		await process_frame
	await _frames(10)
	_save("review")
	var review_panel: ReviewPanel = ui.get("_review_panel")
	review_panel.call("_select", 1)
	await _frames(5)
	_save("review_option2")
	review_panel.call("_select", -1)
	await _frames(5)
	_save("review_yours")
	# TRY: 選んだ別の打ち方で REFRAIN の練習に入った画面
	review_panel.call("_select", 0)
	(review_panel.get("_try_button") as Button).pressed.emit()
	await _frames(60)
	_save("review_try")
	ui._exit_refrain()
	await _frames(5)
	review_panel.close()
	match_manager.start_practice()
	GameSettings.language = saved_language
	GameSettings.apply_engine()
	quit()


func _frames(count: int) -> void:
	for i in range(count):
		await process_frame


func _save(name: String) -> void:
	var image: Image = root.get_texture().get_image()
	var path: String = ProjectSettings.globalize_path("res://build/screen_%s%s.png" % [_prefix, name])
	image.save_png(path)
	print("saved %s (%dx%d)" % [path, image.get_width(), image.get_height()])
