class_name ModalPanel
extends Control
## 画面中央に出す小さな画面(SETTINGS・REFRAIN など)の共通部分。
## 開いている間はゲームを一時停止する(get_tree().paused)。このパネルだけは停止中も動く。
## 閉じる: CLOSE ボタン / Esc / パネルの外をクリック。

signal opened
signal closed

@onready var _close_button: Button = $Window/CloseButton
@onready var _window: Control = $Window


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	_close_button.pressed.connect(close)


func is_open() -> bool:
	return visible


func open() -> void:
	if visible:
		return
	visible = true
	get_tree().paused = true
	_on_opened()
	opened.emit()


func close() -> void:
	if not visible:
		return
	visible = false
	get_tree().paused = false
	closed.emit()


## 開いたときに表示を更新する(派生側で上書き)。
func _on_opened() -> void:
	pass


func _gui_input(event: InputEvent) -> void:
	# パネルの外(暗くした部分)をクリックしたら閉じる
	var mouse: InputEventMouseButton = event as InputEventMouseButton
	if mouse != null and mouse.pressed and mouse.button_index == MOUSE_BUTTON_LEFT:
		if not _window.get_global_rect().has_point(_window.get_global_mouse_position()):
			close()
		accept_event()


func _unhandled_key_input(event: InputEvent) -> void:
	if not visible:
		return
	var key: InputEventKey = event as InputEventKey
	if key != null and key.pressed and not key.echo and key.keycode == KEY_ESCAPE:
		close()
	# 開いている間はゲーム側にキーを渡さない
	get_viewport().set_input_as_handled()
