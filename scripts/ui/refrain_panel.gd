class_name RefrainPanel
extends ModalPanel
## REFRAIN のメニュー。本番の 1〜3 つ前のショットから、練習するショットを選ぶ(shot_selected)。
## REFRAIN モード中は窓が青くなり、EXIT REFRAIN(本番に戻る)を出す。練習中のショットには「>」を付ける。
## 中身(どのショットがあるか・説明)は開く前に UIController が set_entries / set_mode で渡す。表示と入力だけ。

signal shot_selected(index: int)
signal exit_requested

const SLOT_COUNT: int = 3

var _shot_buttons: Array[Button] = []
var _shot_infos: Array[Label] = []
var _shot_titles: Array[String] = []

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
	RefrainStyle.apply_label($Window/Title as Label, active)
	RefrainStyle.apply_label($Window/Hint as Label, active, true)
	RefrainStyle.apply_label($Window/Footer as Label, active, true)
	for i in range(SLOT_COUNT):
		RefrainStyle.apply_label(_shot_infos[i], active)
		RefrainStyle.apply_button(_shot_buttons[i], active)
		_shot_buttons[i].text = ("> " if active and index == i + 1 else "") + _shot_titles[i]
