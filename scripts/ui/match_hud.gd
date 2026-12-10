class_name MatchHud
extends Control
## AI 対戦の表示(読み取るだけ): 画面上の題の枠に得点、その下に手番(と続けてのファウルの回数)、
## ラックが決着したら画面中央に勝ち負けを出す。決着の表示をクリック / Enter で次のラック(next_rack を呼ぶ)。
## 決着の表示の REVIEW ボタン(または V キー)でラックの振り返り(review を呼ぶ。ReviewPanel)。
## 振り返りの TRY で REFRAIN に入っている間は、決着の表示を隠し、練習する打ち方(set_try_hint)を画面上に出す。
## その枠の BACK TO REVIEW ボタンで練習を抜けて振り返りに戻る(try_back_requested。UI が EXIT REFRAIN と同じ処理をする)。

signal try_back_requested
## 練習(PRACTICE)のときは何も出さず、題の枠は元の文字に戻す。

const TEXT_COLOR: Color = Color(1, 0.92, 0.3, 1)
const MODULE_BG: Color = Color(0.055, 0.29, 0.15, 1)
const MODULE_BORDER: Color = Color(0.3, 0.9, 0.45, 1)
## AI の番の枠の色(プレイヤーの番と見分ける)。
const AI_BG: Color = Color(0.3, 0.07, 0.2, 1)
const AI_BORDER: Color = Color(1.0, 0.45, 0.7, 1)
## 続けてのファウルが2回(次で負け)のときの文字の色。
const WARN_COLOR: Color = Color(1.0, 0.55, 0.35, 1)
const TURN_RECT: Rect2 = Rect2(330.0, 34.0, 300.0, 24.0)
const RESULT_RECT: Rect2 = Rect2(300.0, 160.0, 360.0, 128.0)
## TRY の練習中に出す、練習する打ち方の枠。
const TRY_RECT: Rect2 = Rect2(240.0, 34.0, 480.0, 44.0)
## TRY の枠の中の、文字の幅と BACK TO REVIEW ボタン(枠の中の位置)。
const TRY_TEXT_W: float = 334.0
const TRY_BACK_RECT: Rect2 = Rect2(338.0, 10.0, 134.0, 24.0)
const TRY_BG: Color = Color(0.04, 0.12, 0.3, 1)
const TRY_BORDER: Color = Color(0.45, 0.7, 1.0, 1)
## 決着の表示の中の REVIEW ボタン(枠の中の位置)。
const REVIEW_RECT: Rect2 = Rect2(120.0, 96.0, 120.0, 22.0)

var _match: MatchManager
var _ai: AiPlayer
var _title_panel: Panel
var _title_label: Label
var _title_text: String = ""
var _next_rack: Callable
var _review: Callable
var _review_button: Button
var _turn_panel: Panel
var _turn_label: Label
var _turn_style_human: StyleBoxFlat
var _turn_style_ai: StyleBoxFlat
var _result_panel: Panel
var _result_label: Label
var _blink: float = 0.0
var _try_panel: Panel
var _try_label: Label
var _try_text: String = ""
var _try_back: Button


func setup(match_manager: MatchManager, ai: AiPlayer, title_panel: Panel, next_rack: Callable, review: Callable) -> void:
	_match = match_manager
	_ai = ai
	_title_panel = title_panel
	_title_label = title_panel.get_node("Title") as Label
	_title_text = _title_label.text
	_next_rack = next_rack
	_review = review
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_turn_style_human = _box(MODULE_BG, MODULE_BORDER)
	_turn_style_ai = _box(AI_BG, AI_BORDER)
	_turn_panel = Panel.new()
	_turn_panel.position = TURN_RECT.position
	_turn_panel.size = TURN_RECT.size
	_turn_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_turn_panel)
	_turn_label = _label(Rect2(Vector2.ZERO, TURN_RECT.size))
	_turn_panel.add_child(_turn_label)
	_result_panel = Panel.new()
	_result_panel.position = RESULT_RECT.position
	_result_panel.size = RESULT_RECT.size
	_result_panel.add_theme_stylebox_override("panel", _box(MODULE_BG, MODULE_BORDER))
	_result_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_result_panel)
	_result_label = _label(Rect2(Vector2(0.0, 6.0), Vector2(RESULT_RECT.size.x, 84.0)))
	_result_label.add_theme_constant_override("line_spacing", 4)
	_result_panel.add_child(_result_label)
	_review_button = Button.new()
	_review_button.text = "REVIEW"
	_review_button.focus_mode = Control.FOCUS_NONE
	_review_button.position = REVIEW_RECT.position
	_review_button.size = REVIEW_RECT.size
	_review_button.add_theme_color_override("font_color", TEXT_COLOR)
	_review_button.add_theme_color_override("font_hover_color", TEXT_COLOR)
	_review_button.add_theme_color_override("font_pressed_color", TEXT_COLOR)
	_review_button.add_theme_stylebox_override("normal", _box(Color(0.03, 0.17, 0.09, 1), Color(0.2, 0.55, 0.3, 1)))
	_review_button.add_theme_stylebox_override("hover", _box(MODULE_BG, MODULE_BORDER))
	_review_button.add_theme_stylebox_override("pressed", _box(MODULE_BG, MODULE_BORDER))
	_review_button.pressed.connect(func() -> void: _review.call())
	_result_panel.add_child(_review_button)
	_try_panel = Panel.new()
	_try_panel.position = TRY_RECT.position
	_try_panel.size = TRY_RECT.size
	_try_panel.add_theme_stylebox_override("panel", _box(TRY_BG, TRY_BORDER))
	_try_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_try_panel)
	_try_label = _label(Rect2(Vector2.ZERO, Vector2(TRY_TEXT_W, TRY_RECT.size.y)))
	_try_panel.add_child(_try_label)
	_try_back = Button.new()
	_try_back.text = "BACK TO REVIEW"
	_try_back.focus_mode = Control.FOCUS_NONE
	_try_back.position = TRY_BACK_RECT.position
	_try_back.size = TRY_BACK_RECT.size
	_try_back.add_theme_color_override("font_color", TEXT_COLOR)
	_try_back.add_theme_color_override("font_hover_color", TEXT_COLOR)
	_try_back.add_theme_color_override("font_pressed_color", TEXT_COLOR)
	_try_back.add_theme_stylebox_override("normal", _box(Color(0.02, 0.07, 0.2, 1), TRY_BORDER))
	_try_back.add_theme_stylebox_override("hover", _box(Color(0.08, 0.2, 0.45, 1), TRY_BORDER))
	_try_back.add_theme_stylebox_override("pressed", _box(Color(0.08, 0.2, 0.45, 1), TRY_BORDER))
	_try_back.pressed.connect(func() -> void: try_back_requested.emit())
	_try_panel.add_child(_try_back)
	_refresh()


func _process(delta: float) -> void:
	_blink += delta
	_refresh()


func _refresh() -> void:
	if _match == null:
		return
	var in_match: bool = _match.is_match()
	var trying: bool = in_match and _match.refrain_active() and not _try_text.is_empty()
	_turn_panel.visible = in_match and not _match.rack_over
	_result_panel.visible = in_match and _match.rack_over and not _match.refrain_active()
	_try_panel.visible = trying
	_try_label.text = _try_text
	# 決着の表示が出ている間は、どこをクリックしても次のラックへ
	mouse_filter = Control.MOUSE_FILTER_STOP if _result_panel.visible else Control.MOUSE_FILTER_IGNORE
	if not in_match:
		_title_label.text = _title_text
		return
	_title_label.text = tr("YOU %d - %d CPU") % [_match.scores[MatchManager.HUMAN], _match.scores[MatchManager.AI]]
	if _match.rack_over:
		var human_won: bool = _match.last_winner == MatchManager.HUMAN
		var headline: String = tr("YOU WIN THE RACK!") if human_won else tr("CPU WINS THE RACK")
		var reason: String = tr("9 BALL")
		if _match.last_rack_end == MatchManager.RackEnd.THREE_FOULS:
			reason = tr("CPU: 3 FOULS IN A ROW") if human_won else tr("YOU: 3 FOULS IN A ROW")
		_result_label.text = "%s\n%s\n%s" % [headline, reason, tr("CLICK / ENTER: NEXT RACK  V: REVIEW")]
		return
	var ai_turn: bool = _match.current == MatchManager.AI
	_turn_panel.add_theme_stylebox_override("panel", _turn_style_ai if ai_turn else _turn_style_human)
	var text: String
	if ai_turn:
		var level: String = tr(AiPlayer.LEVEL_NAMES[clampi(_match.ai_level, 0, 2)])
		var thinking: bool = _ai.phase == AiPlayer.Phase.THINKING
		text = tr("CPU (%s)  THINKING...") % level if thinking else tr("CPU (%s)") % level
	else:
		text = tr("YOUR TURN")
	var streak: int = _match.foul_streaks[_match.current]
	if streak > 0:
		text += "  " + tr("FOULS %d") % streak
	_turn_label.text = text
	# 続けて2回ファウルしている(次で負け)ときは、文字をゆっくり明滅させる
	var warn: bool = streak >= NineBallRules.FOULS_TO_LOSE - 1
	var pulse: float = 0.5 + 0.5 * sin(_blink * TAU / 1.2)
	_turn_label.add_theme_color_override("font_color", TEXT_COLOR.lerp(WARN_COLOR, pulse) if warn else TEXT_COLOR)


## 振り返りの TRY で練習する打ち方の説明(2行)。空なら出さない。
func set_try_hint(text: String) -> void:
	_try_text = text
	_refresh()  # 振り返りに戻ると画面が止まる(_process が動かない)ので、すぐ描き直す


func _gui_input(event: InputEvent) -> void:
	var mouse: InputEventMouseButton = event as InputEventMouseButton
	if mouse != null and mouse.pressed and mouse.button_index == MOUSE_BUTTON_LEFT and _result_panel.visible:
		accept_event()
		_next_rack.call()


func _unhandled_key_input(event: InputEvent) -> void:
	var key: InputEventKey = event as InputEventKey
	if key == null or not key.pressed or key.echo or not _result_panel.visible:
		return
	if key.keycode == KEY_ENTER or key.keycode == KEY_KP_ENTER:
		get_viewport().set_input_as_handled()
		_next_rack.call()
	elif key.keycode == KEY_V:
		get_viewport().set_input_as_handled()
		_review.call()


func _label(rect: Rect2) -> Label:
	var label: Label = Label.new()
	label.position = rect.position
	label.size = rect.size
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_color_override("font_color", TEXT_COLOR)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	return label


func _box(bg: Color, border: Color) -> StyleBoxFlat:
	var box: StyleBoxFlat = StyleBoxFlat.new()
	box.bg_color = bg
	box.border_color = border
	box.set_border_width_all(1)
	return box
