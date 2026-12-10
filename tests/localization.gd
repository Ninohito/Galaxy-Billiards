extends SceneTree
## 日本語表示の確認(ヘッドレス)。言語を日本語にして、画面の各部分(通常・ゲージ中・SETTINGS の各タブ・REFRAIN メニュー・
## REFRAIN モードのツールバー・APPLY の確認)を開き、表示している Label / Button の文字を調べる。
##  - 訳されていない英語(大文字3文字以上の並び。ON/OFF・TAB・ESC などの決まった語は除く)が残っていないか。
##  - 文字が枠からはみ出していないか(フォントで測った幅・高さと、ノードの大きさ)。
## 最後に英語へ戻し、見出しのフォントが Silkscreen に戻ることも確かめる。保存はしない。
## 実行: <Godot> --headless --path . -s res://tests/localization.gd

## 英語のまま残してよい語(キーの名前・単位・略語)。
const ALLOWED: Array[String] = ["TAB", "ESC", "BKSP", "SHIFT", "BGM", "FPS", "LANGUAGE", "ENGLISH", "OFF", "CPU"]

var _problems: int = 0
var _seen: Dictionary = {}


func _init() -> void:
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	print("%s %s" % ["ok  " if ok else "FAIL", label])
	if not ok:
		_problems += 1


func _run() -> void:
	GameSettings.ensure_loaded()
	var saved: String = GameSettings.language
	GameSettings.language = "ja"
	GameSettings.apply_engine()
	var main: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await _frames(5)
	var ui: UIController = main.get_node("GameUI")
	var gm: GameManager = main.get_node("GameManager")
	var sc: ShotController = main.get_node("ShotController")
	var view: ViewModeController = main.get_node("ViewModeController")
	var heading: Font = ThemeDB.get_project_theme().get_font(&"font", &"HeadingLabel")
	_check(TranslationServer.get_locale() == "ja" and heading == Localization.BODY_FONT, "ja: locale and heading font")

	_scan(ui, "game 3D")
	view.set_3d(false)
	await _frames(3)
	_scan(ui, "game 2D")
	ui._on_shoot_pressed()
	await _frames(2)
	_scan(ui, "gauge")
	ui._cancel_charge()
	gm.ball_in_hand = false
	await _frames(2)
	_scan(ui, "no ball in hand")

	var settings: SettingsPanel = main.get_node("GameUI/SettingsPanel")
	settings.open()
	for i in range(settings._tabs.size()):
		settings._show_page(i)
		await _frames(2)
		_scan(settings, "settings tab %d" % i, i == 4)
	settings.close()

	# ショットを打ってファウル(空振り)を出し、REFRAIN メニューと ADVICE の全ページを見る
	var evaluated: Array[int] = [0]
	gm.shot_evaluated.connect(func(_f: Array[NineBallRules.FoulReason]) -> void: evaluated[0] += 1)
	var data: ShotData = ShotData.new()
	data.aim_direction = Vector2.LEFT
	data.power = 0.1
	sc.fire(data)
	while evaluated[0] < 1:
		await process_frame
	await _frames(3)
	_scan(ui, "after a foul")
	var panel: RefrainPanel = main.get_node("GameUI/RefrainPanel")
	ui._open_panel(panel)
	await _frames(2)
	for k in range(maxi(panel.advice_count(), 1)):
		_scan(panel, "refrain menu advice %d" % k)
		panel._turn_advice(1)
		await process_frame
	# すべての案内の文(ページに出ないものも)
	for reason in TutorialHints.HINTS:
		panel._advice = [reason]
		panel._advice_page = 0
		panel._show_advice()
		await process_frame
		_scan(panel, "advice %s" % TutorialAdvisor.REASON_NAMES[reason])
	panel.close()

	# REFRAIN モード(ツールバー)と APPLY の確認
	ui._enter_refrain(1)
	await _frames(3)
	_scan(ui, "refrain mode")
	var dialog: RefrainApplyDialog = main.get_node("GameUI/RefrainApplyDialog")
	dialog.set_message(tr("THE RESULT ON THE TABLE BECOMES THE GAME.\nREFRAIN ENDS.") + "\n"
			+ tr("%d LATER SHOTS IN THE GAME ARE DISCARDED.") % 2)
	dialog.open()
	await _frames(2)
	_scan(dialog, "apply dialog")
	dialog.close()

	ui._exit_refrain()
	await _frames(2)
	# タイトル画面(仮)と AI 対戦の表示(手番・決着)
	var title: TitleScreen = main.get_node("TitleScreen")
	title.show_title()
	await _frames(2)
	_scan(title, "title")
	title.call("_close")
	var match_manager: MatchManager = main.get_node("MatchManager")
	match_manager.start_vs_ai(AiPlayer.Level.NORMAL)
	match_manager.foul_streaks[0] = 2
	await _frames(3)
	_scan(ui, "vs cpu: your turn")
	match_manager.current = MatchManager.AI
	match_manager.foul_streaks[1] = 1
	await _frames(3)
	_scan(ui, "vs cpu: cpu turn")
	match_manager.set("rack_over", true)
	match_manager.last_winner = MatchManager.AI
	match_manager.last_rack_end = MatchManager.RackEnd.THREE_FOULS
	await _frames(3)
	_scan(ui, "vs cpu: rack over")
	match_manager.start_practice()
	await _frames(2)
	# ラックの振り返り: 改善の種類・考え方の文をすべて出す(作ったショットで)
	var review_panel: ReviewPanel = ui.get("_review_panel")
	review_panel.open()
	for kind in MatchReview.Kind.values():
		var picks: Array[Dictionary] = []
		var options: Array[Dictionary] = []
		for pattern in MatchReview.Pattern.values():
			var od: ShotData = ShotData.new()
			od.aim_direction = Vector2.RIGHT.rotated(0.04)
			od.power = 1.25
			od.spin_x = -0.55
			od.spin_y = -0.85
			od.cue_elevation = 35.0
			od.cue_kind = CueType.Kind.JUMP
			options.append({"pattern": pattern, "data": od, "trails": {}, "contact": null, "contact_ball": -1,
					"result": {"legal": true, "score": 140.0 if pattern != MatchReview.Pattern.TROUBLE else 20.0,
					"quality": 0.2, "pocketed": [3]}})
		var sd: ShotData = ShotData.new()
		sd.aim_direction = Vector2.RIGHT
		sd.power = 1.25
		picks.append({"number": 12, "human": true, "snapshot": gm.capture_snapshot(), "data": sd,
				"fouls": [NineBallRules.FoulReason.WRONG_FIRST_CONTACT, NineBallRules.FoulReason.SCRATCH],
				"pocketed": [], "trails": {}, "analysis": {"kind": kind, "gap": 100.0, "options": options}})
		review_panel.show_picks(picks)
		for i in range(-1, options.size()):
			review_panel.call("_select", i)
			await process_frame
			_scan(review_panel, "review kind %d option %d" % [kind, i])
	review_panel.close()

	# 英語へ戻す
	GameSettings.language = "en"
	GameSettings.apply_engine()
	await _frames(2)
	heading = ThemeDB.get_project_theme().get_font(&"font", &"HeadingLabel")
	_check(TranslationServer.get_locale() == "en" and heading == Localization.HEADING_FONT
			and ui._shoot_button.text == "SHOOT", "back to English")
	GameSettings.language = saved
	GameSettings.apply_engine()
	print("problems=%d" % _problems)
	quit()


func _frames(count: int) -> void:
	for i in range(count):
		await process_frame


## node の下の、見えている Label / Button の文字を調べる。skip_english: 英語の残りを見ない(クレジット)。
func _scan(node: Node, where: String, skip_english: bool = false) -> void:
	for child in node.find_children("*", "Control", true, false):
		var control: Control = child as Control
		if not control.is_visible_in_tree():
			continue
		var text: String = ""
		if control is Label:
			text = (control as Label).text
		elif control is Button:
			text = (control as Button).text
		if text.is_empty():
			continue
		var shown: String = control.atr(text)
		var key: String = "%s|%s" % [control.get_path(), shown]
		if _seen.has(key):
			continue
		_seen[key] = true
		if not skip_english:
			var english: String = _english_word(shown)
			if not english.is_empty():
				_check(false, "%s: untranslated '%s' in %s" % [where, shown.replace("\n", " / "), control.name])
		_check_fit(control, shown, where)


func _english_word(text: String) -> String:
	var regex: RegEx = RegEx.create_from_string("[A-Z][A-Z'\\-]{2,}")
	for m in regex.search_all(text):
		if not m.get_string() in ALLOWED:
			return m.get_string()
	return ""


func _check_fit(control: Control, text: String, where: String) -> void:
	var font: Font = control.get_theme_font(&"font")
	var size: int = control.get_theme_font_size(&"font_size")
	var measured: Vector2 = font.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size)
	var room: Vector2 = control.size
	if control is Button:
		var button: Button = control as Button
		var style: StyleBox = button.get_theme_stylebox(&"normal")
		room -= style.get_minimum_size()
		if button.icon != null:
			room.x -= button.icon.get_width() + button.get_theme_constant(&"h_separation")
	if control is Label:
		var lines: int = text.count("\n") + 1
		measured.y = lines * (font.get_height(size) + control.get_theme_constant(&"line_spacing"))
	if measured.x > room.x + 0.5 or measured.y > room.y + 4.0:
		_check(false, "%s: '%s' (%dx%d) does not fit %s (%dx%d)" % [where, text.replace("\n", " / "),
				measured.x, measured.y, control.name, room.x, room.y])
