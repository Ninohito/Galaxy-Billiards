class_name SettingsPanel
extends ModalPanel
## SETTINGS 画面。値は GameSettings に書き込み、変えるたびに保存する。
## 項目は今後ここに追加していく。

@onready var _auto_overview_button: Button = $Window/AutoOverviewButton


func _ready() -> void:
	super._ready()
	GameSettings.ensure_loaded()
	_auto_overview_button.toggled.connect(_on_auto_overview_toggled)


func _on_opened() -> void:
	_auto_overview_button.set_pressed_no_signal(GameSettings.auto_overview_after_shot)
	_refresh()


func _on_auto_overview_toggled(pressed: bool) -> void:
	GameSettings.auto_overview_after_shot = pressed
	GameSettings.save()
	_refresh()
	ToggleFx.play(_auto_overview_button)


func _refresh() -> void:
	_auto_overview_button.text = "ON" if GameSettings.auto_overview_after_shot else "OFF"
