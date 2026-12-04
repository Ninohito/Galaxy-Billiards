class_name SettingsPanel
extends ModalPanel
## SETTINGS 画面。値は GameSettings に書き込み、変えるたびに保存する。
## 項目は今後ここに追加していく。
## MOVE CUE BALL は設定値ではなく操作(押すと move_cue_ball_requested を出し、UIController が画面を閉じて手球を動かせる状態にする)。

signal move_cue_ball_requested

@onready var _auto_overview_button: Button = $Window/AutoOverviewButton
@onready var _hide_map_button: Button = $Window/HideMapButton
@onready var _cue_camera_button: Button = $Window/CueCameraButton
@onready var _move_cue_button: Button = $Window/MoveCueButton
@onready var _sound_button: Button = $Window/SoundButton


func _ready() -> void:
	super._ready()
	GameSettings.ensure_loaded()
	_auto_overview_button.toggled.connect(_on_auto_overview_toggled)
	_hide_map_button.toggled.connect(_on_hide_map_toggled)
	_cue_camera_button.toggled.connect(_on_cue_camera_toggled)
	_move_cue_button.pressed.connect(func() -> void: move_cue_ball_requested.emit())
	_sound_button.pressed.connect(_on_sound_pressed)


func _on_opened() -> void:
	_auto_overview_button.set_pressed_no_signal(GameSettings.auto_overview_after_shot)
	_hide_map_button.set_pressed_no_signal(GameSettings.hide_map_during_shot)
	_cue_camera_button.set_pressed_no_signal(GameSettings.cue_camera_assist)
	_refresh()


func _on_auto_overview_toggled(pressed: bool) -> void:
	GameSettings.auto_overview_after_shot = pressed
	GameSettings.save()
	_refresh()
	ToggleFx.play(_auto_overview_button)


func _on_hide_map_toggled(pressed: bool) -> void:
	GameSettings.hide_map_during_shot = pressed
	GameSettings.save()
	_refresh()
	ToggleFx.play(_hide_map_button)


func _on_cue_camera_toggled(pressed: bool) -> void:
	GameSettings.cue_camera_assist = pressed
	GameSettings.save()
	_refresh()
	ToggleFx.play(_cue_camera_button)


## SOUND: 押すたびに OFF → LOW → MID → HIGH → OFF。SoundManager が変化を見て音量に反映する。
func _on_sound_pressed() -> void:
	GameSettings.sound_level = (GameSettings.sound_level + 1) % GameSettings.SOUND_LEVELS.size()
	GameSettings.save()
	_refresh()
	ToggleFx.play(_sound_button)


## MOVE CUE BALL を押せるか(ボールが止まっているときだけ)。開く前に UIController が設定する。
func set_move_cue_ball_enabled(enabled: bool) -> void:
	_move_cue_button.disabled = not enabled


func _refresh() -> void:
	_auto_overview_button.text = "ON" if GameSettings.auto_overview_after_shot else "OFF"
	_hide_map_button.text = "ON" if GameSettings.hide_map_during_shot else "OFF"
	_cue_camera_button.text = "ON" if GameSettings.cue_camera_assist else "OFF"
	_sound_button.text = GameSettings.SOUND_LEVEL_NAMES[GameSettings.sound_level]
