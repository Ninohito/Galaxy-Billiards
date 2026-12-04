class_name RefrainToolbar
extends Control
## REFRAIN モード中に REFRAIN ボタンの下に出る道具(青い配色)。
## RETRY・REPLAY・軌跡の表示のトグル。SLOW・STEP(コマ送り)・MARKS(印)・LAYOUT(配置の記録)は置き場所だけ(今後)。
## 入力を受けてシグナルを出すだけで、物理・ルールは操作しない(UIController が RefrainManager に伝える)。

signal retry_pressed
signal replay_pressed
signal trails_toggled(on: bool)

@onready var _shot_label: Label = $ShotLabel
@onready var _retry_button: Button = $RetryButton
@onready var _replay_button: Button = $ReplayButton
@onready var _trail_button: Button = $TrailButton


func _ready() -> void:
	RefrainStyle.apply_label(_shot_label, true)
	for child in get_children():
		if child is Button:
			RefrainStyle.apply_button(child as Button, true)
	_retry_button.pressed.connect(func() -> void: retry_pressed.emit())
	_replay_button.pressed.connect(func() -> void: replay_pressed.emit())
	_trail_button.toggled.connect(_on_trail_toggled)


## 練習中のショット(1 = 1つ前)と、軌跡の表示の状態を表示に反映する。
func sync(index: int, trails_on: bool) -> void:
	_shot_label.text = "SHOT -%d" % index
	_trail_button.set_pressed_no_signal(trails_on)
	_trail_button.text = "TRAIL ON" if trails_on else "TRAIL OFF"


func _on_trail_toggled(on: bool) -> void:
	_trail_button.text = "TRAIL ON" if on else "TRAIL OFF"
	ToggleFx.play(_trail_button)
	trails_toggled.emit(on)
