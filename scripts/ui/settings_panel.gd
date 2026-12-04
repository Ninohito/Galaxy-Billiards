class_name SettingsPanel
extends ModalPanel
## SETTINGS 画面。値は GameSettings に書き込み、変えるたびに保存する。
## 項目は今後ここに追加していく。

@onready var _auto_overview_button: Button = $Window/AutoOverviewButton
@onready var _hide_map_button: Button = $Window/HideMapButton
@onready var _cue_camera_button: Button = $Window/CueCameraButton


func _ready() -> void:
	super._ready()
	GameSettings.ensure_loaded()
	_auto_overview_button.toggled.connect(_on_auto_overview_toggled)
	_hide_map_button.toggled.connect(_on_hide_map_toggled)
	_cue_camera_button.toggled.connect(_on_cue_camera_toggled)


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


func _refresh() -> void:
	_auto_overview_button.text = "ON" if GameSettings.auto_overview_after_shot else "OFF"
	_hide_map_button.text = "ON" if GameSettings.hide_map_during_shot else "OFF"
	_cue_camera_button.text = "ON" if GameSettings.cue_camera_assist else "OFF"
