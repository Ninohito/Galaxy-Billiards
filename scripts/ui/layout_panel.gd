class_name LayoutPanel
extends ModalPanel
## REFRAIN の LAYOUT(配置の記録)の画面。LayoutStore の枠ごとに、小さな台(保存した盤面)・残りの的球の数・保存した日時と、
## SAVE(今の盤面を保存)・LOAD(その盤面から練習)・DELETE を並べる。
## SAVE / LOAD はシグナルで UIController に頼む(盤面を読む・戻すのは UI と RefrainManager)。DELETE はここで消す。
## ボールを自由に置く機能は製品版で入れる予定(ユーザー指示)。ボタンだけ置いて押せない。

signal save_requested(slot: int)
signal load_requested(slot: int)

const ROW_TOP: float = 40.0
const ROW_HEIGHT: float = 66.0
const THUMB_WIDTH: float = 112.0
const TEXT_COLOR: Color = Color(1, 0.92, 0.3, 1)
const DIM_COLOR: Color = Color(0.75, 0.68, 0.2, 1)

var _thumbs: Array[ReviewTableView] = []
var _names: Array[Label] = []
var _infos: Array[Label] = []
var _save_buttons: Array[Button] = []
var _load_buttons: Array[Button] = []
var _delete_buttons: Array[Button] = []
var _note: Label = null
var _free_button: Button = null
var _can_save: bool = true
var _can_load: bool = true
var _blue: bool = false

@onready var _window_panel: Panel = $Window


func _ready() -> void:
	super._ready()
	for i in range(LayoutStore.SLOT_COUNT):
		var top: float = ROW_TOP + ROW_HEIGHT * float(i)
		var thumb: ReviewTableView = ReviewTableView.new()
		thumb.position = Vector2(12.0, top)
		thumb.size = Vector2(THUMB_WIDTH, ROW_HEIGHT - 6.0)
		_window_panel.add_child(thumb)
		_thumbs.append(thumb)
		_names.append(_label(Rect2(136.0, top + 4.0, 200.0, 21.0), TEXT_COLOR))
		_infos.append(_label(Rect2(136.0, top + 30.0, 200.0, 21.0), DIM_COLOR))
		_save_buttons.append(_button(Rect2(340.0, top + 16.0, 76.0, 26.0), "SAVE", func() -> void: save_requested.emit(i)))
		_load_buttons.append(_button(Rect2(422.0, top + 16.0, 76.0, 26.0), "LOAD", func() -> void: load_requested.emit(i)))
		_delete_buttons.append(_button(Rect2(504.0, top + 16.0, 84.0, 26.0), "DELETE", func() -> void: _delete(i)))
	var bottom: float = ROW_TOP + ROW_HEIGHT * float(LayoutStore.SLOT_COUNT)
	_note = _label(Rect2(12.0, bottom + 2.0, 300.0, 40.0), DIM_COLOR)
	_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	# ボールを自由に置く(製品版で実装予定。ユーザー指示)
	_free_button = _button(Rect2(316.0, bottom + 8.0, 272.0, 26.0), "FREE PLACEMENT (PLANNED)", func() -> void: pass)
	_free_button.disabled = true


func _label(rect: Rect2, color: Color) -> Label:
	var label: Label = Label.new()
	label.position = rect.position
	label.size = rect.size
	label.add_theme_color_override("font_color", color)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_window_panel.add_child(label)
	return label


func _button(rect: Rect2, text: String, on_pressed: Callable) -> Button:
	var button: Button = Button.new()
	button.position = rect.position
	button.size = rect.size
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.pressed.connect(on_pressed)
	_window_panel.add_child(button)
	return button


## 開く前に、保存・呼び出しができるかと、REFRAIN モード中か(窓を青くする)を渡す。note: 下に出す説明。
func set_state(can_save: bool, can_load: bool, blue: bool, note: String) -> void:
	_can_save = can_save
	_can_load = can_load
	_blue = blue
	_note.text = note
	refresh()


## 枠の表示を保存先から読み直す。
func refresh() -> void:
	var slots: Array[Dictionary] = LayoutStore.load_all()
	for i in range(LayoutStore.SLOT_COUNT):
		var entry: Dictionary = slots[i]
		var has: bool = not entry.is_empty()
		_names[i].text = tr("LAYOUT %d") % (i + 1)
		if has:
			var snapshot: Dictionary = entry["snapshot"]
			var left: int = LayoutStore.balls_left(snapshot)
			var when: String = Time.get_datetime_string_from_unix_time(
					int(entry.get("saved_at", 0)) + _utc_offset_seconds(), true).substr(5, 11).replace("-", "/")
			_infos[i].text = "%s  %s" % [tr("%d BALLS") % left, when]
			_thumbs[i].set_shot(snapshot, {})
		else:
			_infos[i].text = tr("EMPTY")
			_thumbs[i].set_shot({}, {})
		_thumbs[i].visible = has
		_save_buttons[i].disabled = not _can_save
		_load_buttons[i].disabled = not (_can_load and has)
		_delete_buttons[i].disabled = not has
	_apply_style()


func _delete(slot: int) -> void:
	LayoutStore.clear_slot(slot)
	refresh()


func _apply_style() -> void:
	RefrainStyle.apply_panel(_window_panel, _blue)
	RefrainStyle.apply_label($Window/Title as Label, _blue)
	RefrainStyle.apply_button(_close_button, _blue)
	RefrainStyle.apply_label(_note, _blue, true)
	for i in range(LayoutStore.SLOT_COUNT):
		RefrainStyle.apply_label(_names[i], _blue)
		RefrainStyle.apply_label(_infos[i], _blue, true)
		for button in [_save_buttons[i], _load_buttons[i], _delete_buttons[i]]:
			RefrainStyle.apply_button(button, _blue)
	RefrainStyle.apply_button(_free_button, _blue)


func _utc_offset_seconds() -> int:
	return int(Time.get_time_zone_from_system().get("bias", 0)) * 60
