class_name TitleScreen
extends CanvasLayer
## タイトル画面(仮。ユーザー指示: 後で正式なものに置き換える予定なので、作りは最小限)。
## 起動時に出し、PRACTICE(練習)か VS CPU(AI 対戦、強さを選ぶ)を選ぶと消えてゲームが始まる。
## SETTINGS の GAME タブの TITLE SCREEN からも出せる。出している間はゲームを止める(get_tree().paused)。
## テスト(-s でスクリプトを実行したとき)は出さずに練習のまま始める(既存のテストが今までどおり動くように)。
## 中身はスクリプトで組み立てる(シーンは置かない)。

const TEXT_COLOR: Color = Color(1, 0.92, 0.3, 1)
const HINT_COLOR: Color = Color(0.75, 0.68, 0.2, 1)
const PANEL_BG: Color = Color(0.055, 0.29, 0.15, 1)
const PANEL_BG_DIM: Color = Color(0.03, 0.17, 0.09, 1)
const BORDER: Color = Color(0.3, 0.9, 0.45, 1)
const BORDER_DIM: Color = Color(0.2, 0.55, 0.3, 1)
## 題の文字の倍率(ドット絵のフォントなので整数倍)。
const TITLE_SCALE: int = 3

var _level_button: Button
var _practice_button: Button
var _vs_button: Button

@onready var _match: MatchManager = $"../MatchManager"


func _ready() -> void:
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS
	GameSettings.ensure_loaded()
	_build()
	visible = false
	# 通常の起動ではタイトルを出す。テスト(SceneTree にスクリプトがある)では出さない
	if get_tree().get_script() == null:
		show_title.call_deferred()


func show_title() -> void:
	visible = true
	get_tree().paused = true
	_refresh_level()


func is_shown() -> bool:
	return visible


func _close() -> void:
	visible = false
	get_tree().paused = false


func _start_practice() -> void:
	_close()
	_match.start_practice()


func _start_vs_cpu() -> void:
	_close()
	_match.start_vs_ai(GameSettings.ai_level)


func _build() -> void:
	var root: Control = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(root)
	var dim: ColorRect = ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.01, 0.06, 0.72)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(dim)

	var title: Label = Label.new()
	title.text = "GALAXY BILLIARDS"
	title.theme_type_variation = &"HeadingLabel"
	title.add_theme_color_override("font_color", TEXT_COLOR)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.size = Vector2(960.0 / TITLE_SCALE, 24.0)
	title.position = Vector2(0.0, 110.0)
	title.scale = Vector2(TITLE_SCALE, TITLE_SCALE)
	title.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	root.add_child(title)

	_practice_button = _button(root, Rect2(330.0, 230.0, 300.0, 30.0), "PRACTICE")
	_practice_button.pressed.connect(_start_practice)
	_hint(root, Rect2(250.0, 262.0, 460.0, 22.0), "FREE PLAY. USE REFRAIN TO REPEAT A SHOT.")
	_vs_button = _button(root, Rect2(330.0, 300.0, 190.0, 30.0), "VS CPU")
	_vs_button.pressed.connect(_start_vs_cpu)
	_level_button = _button(root, Rect2(526.0, 300.0, 104.0, 30.0), "")
	_level_button.theme_type_variation = &""
	_level_button.pressed.connect(func() -> void:
		GameSettings.ai_level = (GameSettings.ai_level + 1) % AiPlayer.LEVEL_NAMES.size()
		GameSettings.save()
		_refresh_level()
		ToggleFx.play(_level_button))
	_hint(root, Rect2(200.0, 332.0, 560.0, 40.0),
			"9-BALL AGAINST THE COMPUTER. BREAKS ALTERNATE.\n3 FOULS IN A ROW LOSES THE RACK.")
	_refresh_level()


func _refresh_level() -> void:
	if _level_button != null:
		_level_button.text = tr(AiPlayer.LEVEL_NAMES[clampi(GameSettings.ai_level, 0, AiPlayer.LEVEL_NAMES.size() - 1)])


func _button(parent: Control, rect: Rect2, text: String) -> Button:
	var button: Button = Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.position = rect.position
	button.size = rect.size
	button.theme_type_variation = &"HeadingButton"
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
		button.add_theme_color_override(state, TEXT_COLOR)
	button.add_theme_stylebox_override("normal", _box(PANEL_BG_DIM, BORDER_DIM))
	button.add_theme_stylebox_override("hover", _box(PANEL_BG, BORDER))
	button.add_theme_stylebox_override("pressed", _box(PANEL_BG, BORDER))
	parent.add_child(button)
	return button


func _hint(parent: Control, rect: Rect2, text: String) -> void:
	var label: Label = Label.new()
	label.text = text
	label.position = rect.position
	label.size = rect.size
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_color_override("font_color", HINT_COLOR)
	label.add_theme_constant_override("line_spacing", -4)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(label)


func _box(bg: Color, border: Color) -> StyleBoxFlat:
	var box: StyleBoxFlat = StyleBoxFlat.new()
	box.bg_color = bg
	box.border_color = border
	box.set_border_width_all(1)
	return box
