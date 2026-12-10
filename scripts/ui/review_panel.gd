class_name ReviewPanel
extends ModalPanel
## ラックの振り返り(AI 対戦のラックの決着後。ユーザー指示)。MatchReview が選んだ改善の余地のあるショット(3本まで)を
## 1本ずつページで見せる(左右の矢印・←→キー):
##   左: 小さな台(打つ前の盤面、実際の軌跡、選んでいる別の打ち方の軌跡、手球が当たった位置)。
##   右: あなたのショット(強さ・撞点、何が起きたか、改善の種類の題と解説)。
##   下: 別の打ち方のタブ(考え方の名前。YOUR SHOT であなたのショットだけ)と、選んだ打ち方の強さ・撞点・照準の違い・
##       結果・考え方の解説。
## 分析が終わっていなければ「分析中」を出し、終わりしだい表示する。表示と入力だけ(分析は MatchReview)。
## TRY(③): 今のページのショットを打つ前の盤面から REFRAIN で練習する(try_requested。選んでいる打ち方の照準・撞点・キューで
##   始める。YOUR SHOT ならあなたのショットのまま)。練習を抜けると、同じページ・同じタブで振り返りに戻る(UIController)。

## TRY が押された。shot: MatchReview.shots の項目、option_index: 選んでいる別の打ち方(-1 = あなたのショット)。
signal try_requested(shot: Dictionary, option_index: int)

const TEXT: Color = Color(1, 0.92, 0.3, 1)
const DIM: Color = Color(0.75, 0.68, 0.2, 1)
const LINE: Color = Color(0.2, 0.55, 0.3, 1)
const WIDTH: float = 876.0
const TABLE_RECT: Rect2 = Rect2(12.0, 62.0, 420.0, 0.0)
const RIGHT_X: float = 444.0
const RIGHT_W: float = 444.0
const DETAIL_TOP: float = 288.0
const TAB_Y: float = 296.0
const YOUR_TAB_W: float = 150.0
const OPTION_TAB_W: float = 232.0
const OPTION_TAB_GAP: float = 8.0
## 照準の違いをこれ未満なら「同じ」とする(度)。
const SAME_AIM_DEG: float = 0.05

var _review: MatchReview = null
var _picks: Array[Dictionary] = []
var _page: int = 0
## 選んでいる別の打ち方(-1 = あなたのショットだけ)。
var _selected: int = 0
var _analyzing: bool = false
## 次に開いたときに戻すページとタブ(練習から戻るとき。x < 0 なら最初から)。
var _restore: Vector2i = Vector2i(-1, 0)

var _shot_label: Label
var _page_label: Label
var _prev: Button
var _next: Button
var _table: ReviewTableView
var _status: Label
var _your_heading: Label
var _your_numbers: Label
var _result_label: Label
var _headline: Label
var _body: Label
var _line: ColorRect
var _your_tab: Button
var _option_tabs: Array[Button] = []
var _option_title: Label
var _option_numbers: Label
var _option_outcome: Label
var _option_body: Label
var _content: Array[CanvasItem] = []
var _try_button: Button

@onready var _window_panel: Panel = $Window


func _ready() -> void:
	super._ready()
	closed.connect(func() -> void:
		if _review != null:
			_review.rush = false)
	_shot_label = _make_label(Rect2(12.0, 36.0, 600.0, 21.0), TEXT)
	_prev = _make_button(Rect2(786.0, 36.0, 27.0, 21.0))
	_prev.icon = PixelIcons.arrow(Vector2i.LEFT, Color.WHITE)
	_page_label = _make_label(Rect2(815.0, 36.0, 44.0, 21.0), TEXT)
	_page_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_next = _make_button(Rect2(861.0, 36.0, 27.0, 21.0))
	_next.icon = PixelIcons.arrow(Vector2i.RIGHT, Color.WHITE)
	_prev.pressed.connect(func() -> void: _turn(-1))
	_next.pressed.connect(func() -> void: _turn(1))
	_table = ReviewTableView.new()
	var table_w: float = TABLE_RECT.size.x
	var field: Vector2 = TableGeometry.PLAYFIELD_SIZE
	var table_h: float = (table_w - ReviewTableView.RAIL_PX * 2.0) * field.y / field.x + ReviewTableView.RAIL_PX * 2.0
	_table.position = TABLE_RECT.position
	_table.size = Vector2(table_w, table_h)
	_window_panel.add_child(_table)
	# 右: あなたのショット
	_your_heading = _make_label(Rect2(RIGHT_X, 62.0, RIGHT_W, 21.0), TEXT)
	_your_numbers = _make_label(Rect2(RIGHT_X, 86.0, RIGHT_W, 21.0), DIM)
	_result_label = _make_label(Rect2(RIGHT_X, 110.0, RIGHT_W, 21.0), DIM)
	_headline = _make_label(Rect2(RIGHT_X, 140.0, RIGHT_W, 21.0), TEXT)
	_body = _make_label(Rect2(RIGHT_X, 164.0, RIGHT_W, 110.0), DIM)
	_body.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	# 下: 別の打ち方
	_line = ColorRect.new()
	_line.color = LINE
	_line.position = Vector2(12.0, DETAIL_TOP)
	_line.size = Vector2(WIDTH, 1.0)
	_line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_window_panel.add_child(_line)
	_your_tab = _make_button(Rect2(12.0, TAB_Y, YOUR_TAB_W, 24.0))
	_your_tab.text = "YOUR SHOT"
	_your_tab.toggle_mode = true
	_your_tab.pressed.connect(func() -> void: _select(-1))
	for i in range(MatchReview.MAX_OPTIONS):
		var x: float = 12.0 + YOUR_TAB_W + OPTION_TAB_GAP + float(i) * (OPTION_TAB_W + OPTION_TAB_GAP)
		var tab: Button = _make_button(Rect2(x, TAB_Y, OPTION_TAB_W, 24.0))
		tab.toggle_mode = true
		tab.pressed.connect(func() -> void: _select(i))
		_option_tabs.append(tab)
	_option_title = _make_label(Rect2(12.0, 330.0, WIDTH, 21.0), TEXT)
	_option_numbers = _make_label(Rect2(12.0, 354.0, WIDTH, 21.0), DIM)
	_option_outcome = _make_label(Rect2(12.0, 378.0, WIDTH, 21.0), DIM)
	_option_body = _make_label(Rect2(12.0, 406.0, WIDTH, 80.0), DIM)
	_option_body.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	_try_button = _make_button(Rect2(768.0, 462.0, 120.0, 24.0))
	_try_button.text = "TRY"
	_try_button.pressed.connect(func() -> void:
		if not _picks.is_empty():
			try_requested.emit(_picks[_page], _selected))
	_status = _make_label(Rect2(12.0, 140.0, WIDTH, 120.0), TEXT)
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_content = [_shot_label, _page_label, _prev, _next, _table, _your_heading, _your_numbers, _result_label, _headline,
			_body, _line, _your_tab, _option_title, _option_numbers, _option_outcome, _option_body, _try_button]
	for tab in _option_tabs:
		_content.append(tab)


## 開く前に渡す。
func set_review(review: MatchReview) -> void:
	_review = review


## 今のページとタブ(練習から戻ったときに restore_on_open で戻すため)。
func current_state() -> Vector2i:
	return Vector2i(_page, _selected)


## 次に開いたとき、このページとタブから表示する。
func restore_on_open(state: Vector2i) -> void:
	_restore = state


func _on_opened() -> void:
	_page = 0
	_selected = 0
	if _restore.x >= 0:
		_page = _restore.x
		_selected = _restore.y
		_restore = Vector2i(-1, 0)
	if _review != null:
		_review.rush = true
	_refresh()


func _process(_delta: float) -> void:
	if visible and _analyzing:
		_refresh()


func _refresh() -> void:
	_analyzing = _review != null and not _review.is_done()
	var showing: bool = false
	if _review == null:
		_status.text = ""
	elif _analyzing:
		var p: Vector2i = _review.progress()
		_status.text = tr("ANALYZING... %d/%d") % [p.x, p.y]
	else:
		_picks = _review.picks()
		showing = not _picks.is_empty()
		_status.text = "" if showing else tr("NO BIG MISTAKES IN THIS RACK.\nNICE GAME!")
	_page = clampi(_page, 0, maxi(0, _picks.size() - 1))
	for node in _content:
		node.visible = showing
	_status.visible = not showing
	if showing:
		_show_page()


## 表示するショットを直接渡す(テスト用。MatchReview の picks の代わり)。
func show_picks(picks: Array[Dictionary]) -> void:
	_picks = picks
	_page = 0
	_selected = 0
	_analyzing = false
	for node in _content:
		node.visible = true
	_status.visible = false
	_show_page()


func _turn(step: int) -> void:
	if _picks.is_empty():
		return
	_page = posmod(_page + step, _picks.size())
	_selected = 0
	_show_page()


func _select(index: int) -> void:
	_selected = index
	_show_page()


func _show_page() -> void:
	var shot: Dictionary = _picks[_page]
	var analysis: Dictionary = shot["analysis"]
	var options: Array = analysis.get("options", [])
	if _selected >= options.size():
		_selected = -1 if options.is_empty() else 0
	var human_number: int = _review.human_shot_number(shot) if _review != null else int(shot["number"])
	_shot_label.text = tr("SHOT %d  (YOUR SHOT %d)") % [int(shot["number"]), human_number]
	_page_label.text = "%d/%d" % [_page + 1, _picks.size()]
	_prev.disabled = _picks.size() < 2
	_next.disabled = _picks.size() < 2
	var actual_data: ShotData = shot["data"]
	var target: int = NineBallRules.get_lowest_target_id(MatchReview.balls_from_snapshot(shot["snapshot"]))
	# あなたのショット
	_your_heading.text = tr("YOUR SHOT")
	_your_numbers.text = shot_numbers(actual_data)
	_result_label.text = result_text(shot)
	var texts: Array[String] = kind_texts(int(analysis["kind"]))
	_headline.text = tr(texts[0]) % target if texts[0].contains("%d") else tr(texts[0])
	_body.text = tr(texts[1])
	# タブ
	_your_tab.button_pressed = _selected < 0
	for i in range(_option_tabs.size()):
		var tab: Button = _option_tabs[i]
		tab.visible = i < options.size()
		if i < options.size():
			tab.text = pattern_texts(int(options[i]["pattern"]))[0]
			tab.button_pressed = i == _selected
	# 選んだ別の打ち方
	if _selected < 0:
		_table.set_shot(shot["snapshot"], shot["trails"], {}, false, analysis.get("actual_contact"),
				int(analysis.get("actual_contact_ball", -1)))
		_option_title.text = tr("NO OTHER WAY FOUND") if options.is_empty() else tr("YOUR SHOT")
		_option_numbers.text = "" if options.is_empty() else tr("THE RING IS WHERE YOUR CUE BALL HIT FIRST.")
		_option_outcome.text = "" if options.is_empty() else tr("PICK ANOTHER WAY ABOVE TO COMPARE ITS PATH.")
		_option_body.text = ""
		return
	var option: Dictionary = options[_selected]
	var data: ShotData = option["data"]
	_table.set_shot(shot["snapshot"], shot["trails"], option.get("trails", {}), true, option.get("contact"),
			int(option.get("contact_ball", -1)))
	var pattern: Array[String] = pattern_texts(int(option["pattern"]))
	_option_title.text = tr(pattern[0])
	_option_numbers.text = shot_numbers(data) + "    " + aim_text(actual_data, data)
	_option_outcome.text = outcome_text(option["result"], target)
	_option_body.text = tr(pattern[1])


## 強さと撞点(例: "PLAY 70%  TIP X+0.00 Y-0.30"、立てていれば角度も)。
static func shot_numbers(data: ShotData) -> String:
	var text: String = TranslationServer.translate("%s %d%%  TIP X%s Y%s") % [
			TranslationServer.translate(CueType.display_name(data.cue_kind)), roundi(data.power * 100.0),
			ShotPreview.signed(data.spin_x), ShotPreview.signed(data.spin_y)]
	if data.cue_elevation > 0.5:
		text += "  " + TranslationServer.translate("ANGLE %d deg") % roundi(data.cue_elevation)
	return text


## 照準の違い(あなたのショットから見て右・左へ何度)。
static func aim_text(actual: ShotData, option: ShotData) -> String:
	var deg: float = rad_to_deg(actual.aim_direction.angle_to(option.aim_direction))
	if absf(deg) < SAME_AIM_DEG:
		return TranslationServer.translate("SAME AIM AS YOURS")
	# 画面は y が下向きなので、+ の回転は打つ人から見て右
	var key: String = "AIM %.1f deg RIGHT OF YOURS" if deg > 0.0 else "AIM %.1f deg LEFT OF YOURS"
	return TranslationServer.translate(key) % absf(deg)


## 別の打ち方の結果(入る・次の狙いやすさ / 当てる・相手の狙いやすさ)。
static func outcome_text(result: Dictionary, target: int) -> String:
	var pocketed: Array = result.get("pocketed", [])
	if pocketed.has(NineBallRules.NINE_BALL_ID) and bool(result["legal"]):
		return TranslationServer.translate("POTS THE 9: YOU WIN THE RACK")
	var quality: float = float(result.get("quality", 0.0))
	var ease: String = TranslationServer.translate(ease_name(quality))
	if MatchReview.is_pot(result):
		return TranslationServer.translate("POTS THE %d.  NEXT SHOT: %s") % [target, ease]
	return TranslationServer.translate("HITS THE %d FIRST.  CPU'S NEXT SHOT: %s") % [target, ease]


## 次の狙いやすさ(0〜1)の言い方。
static func ease_name(quality: float) -> String:
	if quality >= 0.6:
		return "SIMPLE"
	if quality >= 0.3:
		return "MODERATE"
	return "TOUGH"


## 何が起きたか(例: "FOUL : SCRATCH"、"POCKETED 3, 5"、"NO BALL POCKETED")。
static func result_text(shot: Dictionary) -> String:
	var fouls: Array = shot["fouls"]
	if not fouls.is_empty():
		var parts: PackedStringArray = []
		for reason in fouls:
			match int(reason):
				NineBallRules.FoulReason.NO_BALL_CONTACT:
					parts.append(TranslationServer.translate("NO BALL CONTACT"))
				NineBallRules.FoulReason.WRONG_FIRST_CONTACT:
					parts.append(TranslationServer.translate("WRONG FIRST CONTACT"))
				NineBallRules.FoulReason.SCRATCH:
					parts.append(TranslationServer.translate("SCRATCH"))
		return TranslationServer.translate("FOUL : ") + " / ".join(parts)
	var ids: PackedStringArray = []
	for id in shot["pocketed"]:
		if int(id) != 0:
			ids.append(str(id))
	if ids.is_empty():
		return TranslationServer.translate("NO BALL POCKETED")
	return TranslationServer.translate("POCKETED %s") % ", ".join(ids)


## 改善の種類ごとの題(%d = 狙う球)と解説(英語。訳は ja.po)。
static func kind_texts(kind: int) -> Array[String]:
	match kind:
		MatchReview.Kind.FOUL:
			return ["A LEGAL HIT ON THE %d WAS POSSIBLE",
					"THERE WAS A SHOT THAT HITS THE TARGET BALL FIRST.\nMAKE SURE OF THE HIT BEFORE TRYING TO POT."]
		MatchReview.Kind.MISSED_POT:
			return ["THE %d COULD HAVE BEEN POTTED",
					"A SHOT WITH A SURER LINE OR SPEED WAS AVAILABLE.\nCHECK THE CONTACT POINT AND THE POCKET LINE."]
		MatchReview.Kind.POSITION:
			return ["BETTER POSITION WAS POSSIBLE",
					"THE BALL WENT IN, BUT THE NEXT SHOT WAS HARD.\nPLAN WHERE THE CUE BALL STOPS BEFORE YOU SHOOT."]
	return ["A BETTER SAFETY WAS POSSIBLE",
			"THERE WAS NO EASY POT HERE.\nLEAVE THE CPU A HARDER SHOT INSTEAD."]


## 考え方ごとの名前と解説(英語。訳は ja.po)。
static func pattern_texts(pattern: int) -> Array[String]:
	match pattern:
		MatchReview.Pattern.CHANCE:
			return ["WORK BACK FROM THE CHANCE",
					"DECIDE FIRST WHERE THE NEXT SHOT IS EASY,\nTHEN CHOOSE THE SPEED AND SPIN THAT STOP THE CUE BALL THERE."]
		MatchReview.Pattern.TROUBLE:
			return ["TROUBLE SCAN",
					"WHEN NO POT IS SAFE, LOOK FOR THE TROUBLE FIRST\nAND LEAVE THE CPU BLOCKED OR FAR FROM ITS BALL."]
		MatchReview.Pattern.ROOM:
			return ["ROOM FOR ERROR",
					"THIS SHOT STILL GOES IN WITH A SLIGHTLY OFF AIM.\nPLAY TO A WIDE AREA WHERE THE NEXT SHOT STAYS GOOD."]
		MatchReview.Pattern.CONTACT:
			return ["IMAGINE THE CONTACT POINT",
					"CENTER TIP. PICTURE WHERE THE BALLS TOUCH (THE DOT)\nAND SEND THE CUE BALL TO THE RING."]
		MatchReview.Pattern.NINETY:
			return ["90-DEGREE LINE",
					"WITH LITTLE SPIN, THE CUE BALL LEAVES AT ABOUT 90 DEGREES\nTO THE OBJECT BALL'S PATH. USE THAT LINE AS THE BASE."]
	return ["A SHOT YOU CAN MAKE",
			"MODERATE SPEED AND LITTLE SPIN.\nA SURE, SIMPLE SHOT BEATS A FANCY ONE."]


func _make_label(rect: Rect2, color: Color) -> Label:
	var label: Label = Label.new()
	label.position = rect.position
	label.size = rect.size
	label.add_theme_color_override("font_color", color)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_window_panel.add_child(label)
	return label


func _make_button(rect: Rect2) -> Button:
	var template: Button = _close_button
	var button: Button = Button.new()
	button.focus_mode = Control.FOCUS_NONE
	for key in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		if template.has_theme_stylebox_override(key):
			button.add_theme_stylebox_override(key, template.get_theme_stylebox(key))
	for key in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_disabled_color"]:
		if template.has_theme_color_override(key):
			button.add_theme_color_override(key, template.get_theme_color(key))
	button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	button.position = rect.position
	button.size = rect.size
	_window_panel.add_child(button)
	return button


func _unhandled_key_input(event: InputEvent) -> void:
	var key: InputEventKey = event as InputEventKey
	if visible and key != null and key.pressed and not key.echo:
		if key.keycode == KEY_LEFT:
			_turn(-1)
		elif key.keycode == KEY_RIGHT:
			_turn(1)
	super._unhandled_key_input(event)
