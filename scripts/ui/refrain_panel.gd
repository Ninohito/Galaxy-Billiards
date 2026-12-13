class_name RefrainPanel
extends ModalPanel
## REFRAIN のメニュー。本番の 1〜3 つ前のショットから、練習するショットを選ぶ(shot_selected)。
## REFRAIN モード中は窓が青くなり、EXIT REFRAIN(本番に戻る)を出す。練習中のショットには「>」を付ける。
## 中身(どのショットがあるか・説明)は開く前に UIController が set_entries / set_mode で渡す。表示と入力だけ。
## 下の ADVICE: 直前の本番のショットのチュートリアルの案内(TutorialAdvisor の理由)を、ジャンル・題・解説で1つずつ出す。
## 複数あれば左右の矢印でページをめくる(set_advice。文は TutorialHints)。行はこのスクリプトで組み立てる。

signal shot_selected(index: int)
signal exit_requested
## LAYOUT(配置の記録)の画面を開きたい。
signal layout_requested

const SLOT_COUNT: int = 3
## ADVICE の並び(窓の中の y、px)。
const ADVICE_TOP: float = 252.0
const ADVICE_WIDTH: float = 372.0
const ADVICE_TEXT: Color = Color(1, 0.92, 0.3, 1)
const ADVICE_DIM: Color = Color(0.75, 0.68, 0.2, 1)
const ADVICE_LINE: Color = Color(0.2, 0.55, 0.3, 1)

var _shot_buttons: Array[Button] = []
var _shot_infos: Array[Label] = []
var _shot_titles: Array[String] = []
# ADVICE
var _advice: Array[TutorialAdvisor.Reason] = []
var _advice_page: int = 0
var _advice_enabled: bool = true
var _advice_line: ColorRect = null
var _advice_heading: Label = null
var _advice_page_label: Label = null
var _advice_prev: Button = null
var _advice_next: Button = null
var _advice_title: Label = null
var _advice_body: Label = null
var _layout_button: Button = null

@onready var _exit_button: Button = $Window/ExitButton
@onready var _window_panel: Panel = $Window


func _ready() -> void:
	super._ready()
	for i in range(SLOT_COUNT):
		var button: Button = get_node("Window/Shot%dButton" % (i + 1)) as Button
		_shot_buttons.append(button)
		_shot_infos.append(get_node("Window/Shot%dInfo" % (i + 1)) as Label)
		_shot_titles.append(button.text)
		button.pressed.connect(func() -> void: shot_selected.emit(i + 1))
	_exit_button.pressed.connect(func() -> void: exit_requested.emit())
	_build_advice()
	# LAYOUT: 保存した配置から練習を始める・今の盤面を保存する
	_layout_button = Button.new()
	_layout_button.text = "LAYOUT"
	_layout_button.focus_mode = Control.FOCUS_NONE
	_layout_button.position = Vector2(203.0, 8.0)
	_layout_button.size = Vector2(98.0, 20.0)
	_layout_button.pressed.connect(func() -> void: layout_requested.emit())
	_window_panel.add_child(_layout_button)
	RefrainStyle.apply_button(_layout_button, false)


func _build_advice() -> void:
	var window: Panel = _window_panel
	_advice_line = ColorRect.new()
	_advice_line.color = ADVICE_LINE
	_advice_line.position = Vector2(12.0, ADVICE_TOP)
	_advice_line.size = Vector2(ADVICE_WIDTH, 1.0)
	_advice_line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	window.add_child(_advice_line)
	_advice_heading = _make_label(Rect2(12.0, ADVICE_TOP + 8.0, 150.0, 21.0), "ADVICE", ADVICE_TEXT)
	_advice_heading.theme_type_variation = &"HeadingLabel"
	_advice_prev = _make_arrow(Vector2i.LEFT, Rect2(276.0, ADVICE_TOP + 8.0, 27.0, 21.0))
	_advice_page_label = _make_label(Rect2(305.0, ADVICE_TOP + 8.0, 50.0, 21.0), "", ADVICE_TEXT)
	_advice_page_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_advice_next = _make_arrow(Vector2i.RIGHT, Rect2(357.0, ADVICE_TOP + 8.0, 27.0, 21.0))
	_advice_prev.pressed.connect(func() -> void: _turn_advice(-1))
	_advice_next.pressed.connect(func() -> void: _turn_advice(1))
	_advice_title = _make_label(Rect2(12.0, ADVICE_TOP + 34.0, ADVICE_WIDTH, 21.0), "", ADVICE_TEXT)
	_advice_body = _make_label(Rect2(12.0, ADVICE_TOP + 58.0, ADVICE_WIDTH, 60.0), "", ADVICE_DIM)
	_advice_body.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	_show_advice()


func _make_label(rect: Rect2, text: String, color: Color) -> Label:
	var label: Label = Label.new()
	label.position = rect.position
	label.size = rect.size
	label.text = text
	label.add_theme_color_override("font_color", color)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_window_panel.add_child(label)
	return label


## ページめくりの矢印(見た目はショットのボタンと同じ)。
func _make_arrow(dir: Vector2i, rect: Rect2) -> Button:
	var template: Button = _shot_buttons[0]
	var button: Button = Button.new()
	button.focus_mode = Control.FOCUS_NONE
	for key in ["normal", "hover", "pressed", "disabled"]:
		if template.has_theme_stylebox_override(key):
			button.add_theme_stylebox_override(key, template.get_theme_stylebox(key))
	button.icon = PixelIcons.arrow(dir, Color.WHITE)
	button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	button.position = rect.position
	button.size = rect.size
	_window_panel.add_child(button)
	return button


## 直前の本番のショットの案内(TutorialAdvisor の理由)。enabled = false(チュートリアル OFF)なら案内は出さない。
## 開く前に UIController が渡す。最初のページから表示する。
func set_advice(reasons: Array, enabled: bool) -> void:
	_advice = TutorialHints.for_refrain(reasons)
	_advice_enabled = enabled
	_advice_page = 0
	if _advice_body != null:
		_show_advice()


## 今表示している案内(無ければ -1)。テスト用。
func shown_advice() -> int:
	if not _advice_enabled or _advice.is_empty():
		return -1
	return _advice[_advice_page]


func advice_count() -> int:
	return _advice.size() if _advice_enabled else 0


func _turn_advice(step: int) -> void:
	if _advice.size() < 2:
		return
	_advice_page = posmod(_advice_page + step, _advice.size())
	_show_advice()


func _show_advice() -> void:
	var count: int = advice_count()
	_advice_prev.visible = count >= 2
	_advice_next.visible = count >= 2
	_advice_page_label.text = "%d/%d" % [_advice_page + 1, count] if count >= 2 else ""
	if not _advice_enabled:
		_advice_title.text = "TUTORIAL IS OFF"
		_advice_body.text = "TURN IT ON IN SETTINGS > GAME\nTO SEE ADVICE AFTER EACH SHOT."
		return
	if count == 0:
		_advice_title.text = "NO ADVICE"
		_advice_body.text = "NOTHING TO POINT OUT IN THE LAST SHOT."
		return
	var reason: TutorialAdvisor.Reason = _advice[_advice_page]
	_advice_title.text = "%s : %s" % [tr(TutorialHints.GENRE_NAMES[TutorialHints.genre_of(reason)]), tr(TutorialHints.title_of(reason))]
	_advice_body.text = TutorialHints.text_of(reason)


## 各ショットの説明(1つ前から順。足りない分は選べない)。enabled: 選べる状態か(本番のボールが動いている間は false)。
func set_entries(infos: Array[String], enabled: bool) -> void:
	for i in range(SLOT_COUNT):
		var has: bool = i < infos.size()
		_shot_buttons[i].disabled = not has or not enabled
		_shot_infos[i].text = infos[i] if has else "--"


## REFRAIN モード中か(窓を青くし、EXIT を出す)と、練習中のショット(1〜3)。
func set_mode(active: bool, index: int) -> void:
	_exit_button.visible = active
	RefrainStyle.apply_panel(_window_panel, active)
	RefrainStyle.apply_button(_exit_button, active)
	RefrainStyle.apply_button($Window/CloseButton as Button, active)
	RefrainStyle.apply_button(_layout_button, active)
	RefrainStyle.apply_label($Window/Title as Label, active)
	RefrainStyle.apply_label($Window/Hint as Label, active, true)
	RefrainStyle.apply_label($Window/Footer as Label, active, true)
	RefrainStyle.apply_label(_advice_heading, active)
	RefrainStyle.apply_label(_advice_page_label, active)
	RefrainStyle.apply_label(_advice_title, active)
	RefrainStyle.apply_label(_advice_body, active, true)
	RefrainStyle.apply_button(_advice_prev, active)
	RefrainStyle.apply_button(_advice_next, active)
	_advice_line.color = RefrainStyle.DIM_BORDER if active else ADVICE_LINE
	for i in range(SLOT_COUNT):
		RefrainStyle.apply_label(_shot_infos[i], active)
		RefrainStyle.apply_button(_shot_buttons[i], active)
		_shot_buttons[i].text = ("> " if active and index == i + 1 else "") + tr(_shot_titles[i])
