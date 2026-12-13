class_name RefrainToolbar
extends Control
## REFRAIN モード中に REFRAIN ボタンの下に出る道具(青い配色)。
## タイムラインの左右の矢印(左 = 1つ前の盤面へ / Backspace、右 = 戻したショットを先へ / Shift+Backspace)・
## REPLAY(押すたびに1つ前のショットへ遡る)・APPLY(ショットの結果を本番に反映。確認あり)・軌跡の表示のトグル・
## SLOW(再生の速さ 等速 → 1/2 → 1/4)・PAUSE(一時停止 / 再開。P)・STEP(一時停止中のコマ送り。.)・LAYOUT(配置の記録の画面)。
## 入力を受けてシグナルを出すだけで、物理・ルールは操作しない(UIController が RefrainManager に伝える)。

signal back_pressed
signal forward_pressed
signal replay_pressed
signal apply_pressed
signal trails_toggled(on: bool)
signal slow_pressed
signal pause_pressed
signal step_pressed
signal layout_pressed

@onready var _shot_label: Label = $ShotLabel
@onready var _back_button: Button = $BackButton
@onready var _forward_button: Button = $ForwardButton
@onready var _replay_button: Button = $ReplayButton
@onready var _apply_button: Button = $ApplyButton
@onready var _trail_button: Button = $TrailButton
@onready var _slow_button: Button = $SlowButton
@onready var _pause_button: Button = $PauseButton
@onready var _step_button: Button = $StepButton
@onready var _layout_button: Button = $LayoutButton


func _ready() -> void:
	RefrainStyle.apply_label(_shot_label, true)
	for child in get_children():
		if child is Button:
			RefrainStyle.apply_button(child as Button, true)
	# 矢印は白で作り、ボタンの状態ごとの色(青の配色の文字色)を掛ける
	_back_button.icon = PixelIcons.arrow(Vector2i.LEFT, Color.WHITE)
	_forward_button.icon = PixelIcons.arrow(Vector2i.RIGHT, Color.WHITE)
	for button in [_back_button, _forward_button]:
		for key in ["icon_normal_color", "icon_hover_color", "icon_pressed_color", "icon_hover_pressed_color", "icon_focus_color"]:
			button.add_theme_color_override(key, RefrainStyle.TEXT)
		button.add_theme_color_override("icon_disabled_color", RefrainStyle.TEXT_DIM)
	_back_button.pressed.connect(func() -> void: back_pressed.emit())
	_forward_button.pressed.connect(func() -> void: forward_pressed.emit())
	_replay_button.pressed.connect(func() -> void: replay_pressed.emit())
	_apply_button.pressed.connect(func() -> void: apply_pressed.emit())
	_trail_button.toggled.connect(_on_trail_toggled)
	_slow_button.pressed.connect(func() -> void:
		ToggleFx.play(_slow_button)
		slow_pressed.emit())
	_pause_button.pressed.connect(func() -> void:
		ToggleFx.play(_pause_button)
		pause_pressed.emit())
	_step_button.pressed.connect(func() -> void: step_pressed.emit())
	_layout_button.pressed.connect(func() -> void: layout_pressed.emit())


## 軌跡の表示の状態を表示に反映する。
func sync(trails_on: bool) -> void:
	_trail_button.set_pressed_no_signal(trails_on)
	_trail_button.text = "TRAIL ON" if trails_on else "TRAIL OFF"


## 毎フレームの状態。position / length: タイムライン上の位置と本数、index: 本番の何本前のショットの前か(0 = 練習のショットの上)、
## replay_step: REPLAY で遡った数(0 = 遡っていない)、replay_count: 遡れるショットの数。
func set_status(position: int, length: int, index: int, replay_step: int, replay_count: int,
		can_back: bool, can_forward: bool, can_apply: bool) -> void:
	if replay_step > 0:
		_shot_label.text = tr("REPLAY %d/%d") % [replay_step, replay_count]
	elif index > 0:
		_shot_label.text = tr("SHOT -%d  %d/%d") % [index, position, length]
	else:
		_shot_label.text = tr("STEP %d/%d") % [position, length]
	_back_button.disabled = not can_back
	_forward_button.disabled = not can_forward
	_apply_button.disabled = not can_apply


## 再生の状態。slow_scale: 再生の速さ(1 = 等速)、paused: 一時停止中か、can_pause: 止められるか(ショット中)。
func set_playback(slow_scale: float, paused: bool, can_pause: bool) -> void:
	if is_equal_approx(slow_scale, 1.0):
		_slow_button.text = "SLOW OFF"
	else:
		_slow_button.text = tr("SLOW 1/%d") % roundi(1.0 / slow_scale)
	_pause_button.text = "RESUME (P)" if paused else "PAUSE (P)"
	_pause_button.disabled = not (paused or can_pause)
	_step_button.disabled = not paused


## REPLAY を押せるか(配置から始めて、まだ打っていなければ押せない)。
func set_replay_enabled(enabled: bool) -> void:
	_replay_button.disabled = not enabled


func _on_trail_toggled(on: bool) -> void:
	_trail_button.text = "TRAIL ON" if on else "TRAIL OFF"
	ToggleFx.play(_trail_button)
	trails_toggled.emit(on)
