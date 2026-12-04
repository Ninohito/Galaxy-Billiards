class_name RefrainApplyDialog
extends ModalPanel
## REFRAIN の APPLY の確認(青い配色)。APPLY で confirmed を出す。CANCEL / Esc / 外側クリックで閉じるだけ。
## 本文(何が捨てられるか)は開く前に UIController が set_message で渡す。表示と入力だけ。

signal confirmed

@onready var _apply_button: Button = $Window/ApplyButton
@onready var _message: Label = $Window/Message


func _ready() -> void:
	super._ready()
	RefrainStyle.apply_panel($Window as Panel, true)
	RefrainStyle.apply_label($Window/Title as Label, true)
	RefrainStyle.apply_label(_message, true)
	RefrainStyle.apply_button(_apply_button, true)
	RefrainStyle.apply_button($Window/CloseButton as Button, true)
	_apply_button.pressed.connect(func() -> void:
		close()
		confirmed.emit())


func set_message(text: String) -> void:
	_message.text = text
