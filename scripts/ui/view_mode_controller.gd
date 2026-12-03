class_name ViewModeController
extends Node
## 主画面の 2D(俯瞰)/ 3D(プレイヤー目線)の切り替えを担当する(表示レイアウトのみ)。
## 3D表示中は、2Dの台全体を画面にうっすら重ねて表示する(マップ表示)。
##   2Dの台(Table)のノードを、透明背景の MapViewport へ移して描き、その画像を MapOverlay が
##   補色・半透明にして3D画面の上に重ねる(shaders/map_overlay.gdshader)。2D表示に戻すと Table を元の場所へ戻す。
##   ノードをそのまま移すだけなので、ボール・照準線・キューなどもそのまま映る。
##   ボールも基本は補色・半透明。カーソルを合わせた球とその NEXT の球だけ、MapBallHighlight が通常の色で上に重ねる。
## マップ表示は AIM モジュールの MAP ボタンでオン/オフできる。
## 物理・ルールには関与しない。

signal mode_changed(is_3d: bool)

## 2D表示のときの台の位置(main.tscn の Table と同じ)。マップ表示も同じ位置・大きさで重ねる。
const TABLE_POSITION_2D: Vector2 = Vector2(96.0, 24.0)

var is_3d: bool = false
## 3D表示中に2Dの台を重ねて表示するか。
var map_visible: bool = true

@onready var _table: Node2D = $"../Table"
@onready var _container: SubViewportContainer = $"../View3D"
@onready var _viewport: SubViewport = $"../View3D/SubViewport"
@onready var _view: TableView3D = $"../View3D/SubViewport/TableView3D"
@onready var _map_overlay: SubViewportContainer = $"../MapOverlay"
@onready var _map_viewport: SubViewport = $"../MapOverlay/MapViewport"
@onready var _map_highlight: Node2D = $"../MapBallHighlight"


func _ready() -> void:
	_apply()


func _unhandled_input(event: InputEvent) -> void:
	var key: InputEventKey = event as InputEventKey
	if key != null and key.pressed and not key.echo and key.keycode == KEY_TAB:
		toggle()
		get_viewport().set_input_as_handled()


func toggle() -> void:
	set_3d(not is_3d)


func set_3d(value: bool) -> void:
	if value == is_3d:
		return
	is_3d = value
	_apply()
	mode_changed.emit(is_3d)


func set_map_visible(value: bool) -> void:
	map_visible = value
	_apply()


func _apply() -> void:
	_container.visible = is_3d
	_viewport.render_target_update_mode = (
			SubViewport.UPDATE_ALWAYS if is_3d else SubViewport.UPDATE_DISABLED)
	_view.set_active(is_3d)
	var show_map: bool = is_3d and map_visible
	_map_overlay.visible = show_map
	_map_viewport.render_target_update_mode = (
			SubViewport.UPDATE_ALWAYS if show_map else SubViewport.UPDATE_DISABLED)
	if is_3d:
		_move_table(_map_viewport)
	elif _table.get_parent() != _container.get_parent():
		# 元の位置(3D画面の次 = 背景と3Dより手前、UIより奥)へ戻す
		_move_table(_container.get_parent())
		_table.get_parent().move_child(_table, _container.get_index() + 1)
	_table.position = TABLE_POSITION_2D
	_table.scale = Vector2.ONE
	_map_highlight.visible = show_map


func _move_table(parent: Node) -> void:
	if _table.get_parent() != parent:
		_table.reparent(parent, false)
