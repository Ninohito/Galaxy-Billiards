class_name SettingsPanel
extends ModalPanel
## SETTINGS 画面。タブで DISPLAY(表示)/ SOUND(音量)/ PERFORMANCE(軽量化)/ CREDITS(クレジット)に分ける。
## 値は GameSettings に書き込み、変えるたびに保存する(反映は GameSettings.revision を見る側が行う)。
## 各タブの行(項目名・ボタンかつまみ・説明)はこのスクリプトで組み立てる。項目を増やすときは _build_pages に足す。
## MOVE CUE BALL は設定値ではなく操作なので、タブの外(下)に置く
## (押すと move_cue_ball_requested を出し、UIController が画面を閉じて手球を動かせる状態にする)。

signal move_cue_ball_requested
## GAME タブの TITLE SCREEN を押した(UIController が画面を閉じてタイトル画面を出す)。
signal title_requested

const TEXT_COLOR: Color = Color(1, 0.92, 0.3, 1)
const HINT_COLOR: Color = Color(0.75, 0.68, 0.2, 1)
const PANEL_BG: Color = Color(0.055, 0.29, 0.15, 1)
const PANEL_BG_DIM: Color = Color(0.03, 0.17, 0.09, 1)
const BORDER: Color = Color(0.3, 0.9, 0.45, 1)
const BORDER_DIM: Color = Color(0.2, 0.55, 0.3, 1)
## 行の並び(ページ内の y、px)。
const ROW_HEIGHT: float = 72.0
const PAGE_WIDTH: float = 516.0
const CONTROL_LEFT: float = 345.0
const BUTTON_WIDTH: float = 99.0
const SLIDER_WIDTH: float = 135.0
## 項目名・ボタンの高さ。
const LINE_HEIGHT: float = 21.0
## 2行以上の文の行間(DotGothic16 は 16px で行の高さが少し大きいので詰める)。
const LINE_SPACING: int = -4

## クレジットの文(英語)。音源の出典は assets/audio/CREDITS.md、フォントは assets/fonts/ のライセンス文と同じ内容。
const CREDITS_TEXT: String = """GALAXY BILLIARDS

MADE WITH GODOT ENGINE (MIT LICENSE)
GODOTENGINE.ORG/LICENSE

SOUND EFFECTS
- POOL AND BILLIARDS SFX PACK
  BY SURAJ KISPOTTA (CC0)
- INTERFACE SOUNDS BY KENNEY (CC0)
- FREESOUND (CC0):
  SNOOKER CUE PUT ON TABLE,
  ADDING CHALK TO A SNOOKER CUE
  BY CAITLIN_100
  HITTING TWO WOODEN CANES TOGETHER
  BY BLACK_TRILLIUM
  POOL_BREAK.WAV BY REG7783
- "POOL BALL HIT" BY KELSEY_W (FREESOUND)
  LICENSED UNDER CC BY 3.0
  CREATIVECOMMONS.ORG/LICENSES/BY/3.0/
  (CUT AND EDITED)

FONTS (SIL OPEN FONT LICENSE 1.1)
- DOTGOTHIC16
  BY THE DOTGOTHIC16 PROJECT AUTHORS
- SILKSCREEN
  BY THE SILKSCREEN PROJECT AUTHORS
  OPENFONTLICENSE.ORG
"""

@onready var _tabs: Array[Button] = [
	$Window/Tabs/GameTab, $Window/Tabs/DisplayTab, $Window/Tabs/SoundTab, $Window/Tabs/PerformanceTab, $Window/Tabs/CreditsTab,
]
@onready var _pages: Array[Control] = [
	$Window/Pages/GamePage, $Window/Pages/DisplayPage, $Window/Pages/SoundPage, $Window/Pages/PerformancePage, $Window/Pages/CreditsPage,
]
@onready var _move_cue_button: Button = $Window/Footer/MoveCueButton

var _tab_group: ButtonGroup = ButtonGroup.new()
## 開いたときに今の値で表示し直す処理(行ごと)。
var _refreshers: Array[Callable] = []
## つまみの見た目(作るのは1回だけ)。
var _grabber: ImageTexture = null


func _ready() -> void:
	super._ready()
	GameSettings.ensure_loaded()
	for i in range(_tabs.size()):
		_tabs[i].button_group = _tab_group
		_tabs[i].pressed.connect(_show_page.bind(i))
	_tabs[0].button_pressed = true
	_build_pages()
	_move_cue_button.pressed.connect(func() -> void: move_cue_ball_requested.emit())
	($Window/Footer/MoveCueLabel as Label).add_theme_constant_override("line_spacing", LINE_SPACING)


func _on_opened() -> void:
	for refresh in _refreshers:
		refresh.call()


## MOVE CUE BALL を押せるか(ボールが止まっているときだけ)。開く前に UIController が設定する。
func set_move_cue_ball_enabled(enabled: bool) -> void:
	_move_cue_button.disabled = not enabled


func _show_page(index: int) -> void:
	for i in range(_pages.size()):
		_pages[i].visible = i == index


func _build_pages() -> void:
	# GAME
	var y: float = 0.0
	y = _add_switch(_pages[0], y, "TUTORIAL",
			"HINTS FOR BEGINNERS. THE REFRAIN BUTTON BLINKS\nAFTER A SHOT WORTH PRACTICING AGAIN.",
			func() -> bool: return GameSettings.tutorial_mode,
			func(v: bool) -> void: GameSettings.tutorial_mode = v)
	y = _add_choice(_pages[0], y, "LANGUAGE", "ENGLISH / JAPANESE.",
			Localization.NAMES,
			func() -> int: return Localization.index_of(GameSettings.language),
			func(v: int) -> void: GameSettings.language = Localization.LANGUAGES[v])
	y = _add_action(_pages[0], y, "TITLE SCREEN", "BACK TO THE TITLE (PRACTICE / VS CPU).\nA MATCH IN PROGRESS IS ABANDONED.",
			"OPEN", func() -> void: title_requested.emit())
	# DISPLAY
	y = 0.0
	y = _add_switch(_pages[1], y, "AUTO OVERVIEW AFTER SHOT (3D)",
			"AFTER THE SHOT, THE 3D CAMERA PULLS UP\nTO SHOW THE WHOLE TABLE UNTIL BALLS STOP.",
			func() -> bool: return GameSettings.auto_overview_after_shot,
			func(v: bool) -> void: GameSettings.auto_overview_after_shot = v)
	y = _add_switch(_pages[1], y, "HIDE MAP DURING SHOT (3D)",
			"HIDE THE 2D MAP OVERLAY FROM THE STROKE\nUNTIL ALL BALLS STOP.",
			func() -> bool: return GameSettings.hide_map_during_shot,
			func(v: bool) -> void: GameSettings.hide_map_during_shot = v)
	y = _add_switch(_pages[1], y, "CUE CAMERA ASSIST (3D)",
			"IN CUE MODE THE CAMERA RETURNS BEHIND THE CUE,\nMOVES A LITTLE (RIGHT-DRAG / ARROWS), EASES BACK.",
			func() -> bool: return GameSettings.cue_camera_assist,
			func(v: bool) -> void: GameSettings.cue_camera_assist = v)
	# SOUND
	y = 0.0
	y = _add_slider(_pages[2], y, "MASTER", "OVERALL VOLUME.",
			func() -> float: return GameSettings.master_volume,
			func(v: float) -> void: GameSettings.master_volume = v)
	y = _add_slider(_pages[2], y, "SOUND EFFECTS", "BALLS, CUSHIONS, POCKETS, CUES AND BUTTONS.",
			func() -> float: return GameSettings.sfx_volume,
			func(v: float) -> void: GameSettings.sfx_volume = v)
	y = _add_slider(_pages[2], y, "MUSIC", "BACKGROUND MUSIC (NOT AVAILABLE YET).",
			func() -> float: return GameSettings.bgm_volume,
			func(v: float) -> void: GameSettings.bgm_volume = v)
	# PERFORMANCE
	y = 0.0
	y = _add_choice(_pages[3], y, "FRAME RATE LIMIT",
			"LOWER = LIGHTER. THE BALLS MOVE THE SAME\n(PHYSICS RUNS AT A FIXED RATE).",
			GameSettings.FRAME_RATE_NAMES,
			func() -> int: return GameSettings.frame_rate_limit,
			func(v: int) -> void: GameSettings.frame_rate_limit = v)
	y = _add_choice(_pages[3], y, "MAP REFRESH (3D)",
			"HALF: THE 2D MAP OVERLAY IN THE 3D VIEW\nIS REDRAWN EVERY OTHER FRAME.",
			["FULL", "HALF"],
			func() -> int: return 1 if GameSettings.map_half_refresh else 0,
			func(v: int) -> void: GameSettings.map_half_refresh = v == 1)
	_add_hint(_pages[3], y, "TIP: TURNING THE MAP OFF (MAP BUTTON IN AIM)\nIS THE LIGHTEST FOR THE 3D VIEW.")
	# CREDITS
	_add_credits(_pages[4])


## ON / OFF を切り替える行。
func _add_switch(page: Control, y: float, title: String, hint: String,
		getter: Callable, setter: Callable) -> float:
	return _add_choice(page, y, title, hint, ["OFF", "ON"],
			func() -> int: return 1 if getter.call() else 0,
			func(v: int) -> void: setter.call(v == 1))


## 押すと何かをする行(設定値は持たない)。
func _add_action(page: Control, y: float, title: String, hint: String, button_text: String, action: Callable) -> float:
	_add_label(page, Rect2(0.0, y, CONTROL_LEFT - 12.0, LINE_HEIGHT), title, TEXT_COLOR)
	var button: Button = Button.new()
	button.focus_mode = Control.FOCUS_NONE
	_style_button(button)
	button.position = Vector2(PAGE_WIDTH - BUTTON_WIDTH, y)
	button.size = Vector2(BUTTON_WIDTH, LINE_HEIGHT)
	button.text = button_text
	page.add_child(button)
	button.pressed.connect(action)
	_add_hint(page, y + LINE_HEIGHT, hint)
	return y + ROW_HEIGHT


## 押すたびに選択肢を順に切り替える行。
func _add_choice(page: Control, y: float, title: String, hint: String, names: Array[String],
		getter: Callable, setter: Callable) -> float:
	_add_label(page, Rect2(0.0, y, CONTROL_LEFT - 12.0, LINE_HEIGHT), title, TEXT_COLOR)
	var button: Button = Button.new()
	button.focus_mode = Control.FOCUS_NONE
	_style_button(button)
	button.position = Vector2(PAGE_WIDTH - BUTTON_WIDTH, y)
	button.size = Vector2(BUTTON_WIDTH, LINE_HEIGHT)
	page.add_child(button)
	var refresh: Callable = func() -> void: button.text = names[int(getter.call()) % names.size()]
	button.pressed.connect(func() -> void:
		setter.call((int(getter.call()) + 1) % names.size())
		GameSettings.save()
		refresh.call()
		ToggleFx.play(button))
	refresh.call()
	_refreshers.append(refresh)
	_add_hint(page, y + LINE_HEIGHT, hint)
	return y + ROW_HEIGHT


## 音量のつまみの行(0〜100、5刻み)。動かしている間も音量に反映する。
func _add_slider(page: Control, y: float, title: String, hint: String,
		getter: Callable, setter: Callable) -> float:
	_add_label(page, Rect2(0.0, y, CONTROL_LEFT - 12.0, LINE_HEIGHT), title, TEXT_COLOR)
	var slider: HSlider = HSlider.new()
	slider.focus_mode = Control.FOCUS_NONE
	slider.min_value = 0.0
	slider.max_value = 100.0
	slider.step = 5.0
	slider.position = Vector2(PAGE_WIDTH - SLIDER_WIDTH - 42.0, y + 1.0)
	slider.size = Vector2(SLIDER_WIDTH, 18.0)
	_style_slider(slider)
	page.add_child(slider)
	var value_label: Label = _add_label(page, Rect2(PAGE_WIDTH - 36.0, y, 36.0, LINE_HEIGHT), "", TEXT_COLOR)
	value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var refresh: Callable = func() -> void:
		slider.set_value_no_signal(roundf(float(getter.call()) * 100.0))
		value_label.text = "%d" % int(slider.value)
	slider.value_changed.connect(func(value: float) -> void:
		setter.call(value / 100.0)
		value_label.text = "%d" % int(value)
		GameSettings.save())
	refresh.call()
	_refreshers.append(refresh)
	_add_hint(page, y + LINE_HEIGHT, hint)
	return y + ROW_HEIGHT


func _add_credits(page: Control) -> void:
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.position = Vector2.ZERO
	scroll.size = Vector2(PAGE_WIDTH, 273.0)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	page.add_child(scroll)
	var label: Label = Label.new()
	label.text = CREDITS_TEXT
	label.custom_minimum_size = Vector2(PAGE_WIDTH - 18.0, 0.0)
	label.add_theme_color_override("font_color", TEXT_COLOR)
	label.add_theme_constant_override("line_spacing", LINE_SPACING)
	scroll.add_child(label)
	var bar: VScrollBar = scroll.get_v_scroll_bar()
	bar.add_theme_stylebox_override("scroll", _box(PANEL_BG_DIM, BORDER_DIM))
	for style_name in ["grabber", "grabber_highlight", "grabber_pressed"]:
		bar.add_theme_stylebox_override(style_name, _box(HINT_COLOR, HINT_COLOR))


func _add_label(page: Control, rect: Rect2, text: String, color: Color) -> Label:
	var label: Label = Label.new()
	label.position = rect.position
	label.size = rect.size
	label.text = text
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_color_override("font_color", color)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page.add_child(label)
	return label


func _add_hint(page: Control, y: float, text: String) -> void:
	var label: Label = _add_label(page, Rect2(0.0, y, PAGE_WIDTH, 36.0), text, HINT_COLOR)
	label.add_theme_constant_override("line_spacing", LINE_SPACING)


func _style_button(button: Button) -> void:
	for color_name in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
		button.add_theme_color_override(color_name, TEXT_COLOR)
	button.add_theme_stylebox_override("normal", _box(PANEL_BG_DIM, BORDER_DIM))
	for style_name in ["hover", "pressed", "hover_pressed"]:
		button.add_theme_stylebox_override(style_name, _box(PANEL_BG, BORDER))


func _style_slider(slider: HSlider) -> void:
	var track: StyleBoxFlat = _box(PANEL_BG_DIM, BORDER_DIM)
	track.content_margin_top = 5.0
	track.content_margin_bottom = 5.0
	slider.add_theme_stylebox_override("slider", track)
	var filled: StyleBoxFlat = _box(Color(0.75, 0.68, 0.2, 1), Color(0.75, 0.68, 0.2, 1))
	slider.add_theme_stylebox_override("grabber_area", filled)
	slider.add_theme_stylebox_override("grabber_area_highlight", filled)
	if _grabber == null:
		_grabber = _make_grabber()
	slider.add_theme_icon_override("grabber", _grabber)
	slider.add_theme_icon_override("grabber_highlight", _grabber)


func _box(bg: Color, border: Color) -> StyleBoxFlat:
	var box: StyleBoxFlat = StyleBoxFlat.new()
	box.bg_color = bg
	box.border_color = border
	box.set_border_width_all(1)
	return box


## つまみ(縦長の黄色いドット)。
func _make_grabber() -> ImageTexture:
	var image: Image = Image.create(8, 15, false, Image.FORMAT_RGBA8)
	image.fill(TEXT_COLOR)
	for yy in range(15):
		image.set_pixel(0, yy, Color(0.45, 0.4, 0.1, 1))
		image.set_pixel(7, yy, Color(0.45, 0.4, 0.1, 1))
	return ImageTexture.create_from_image(image)
