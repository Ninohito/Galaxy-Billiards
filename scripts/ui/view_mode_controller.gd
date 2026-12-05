class_name ViewModeController
extends Node
## 主画面の 2D(俯瞰)/ 3D(プレイヤー目線)の切り替えを担当する(表示レイアウトのみ)。
## 3D表示中は、2Dの台全体を画面にうっすら重ねて表示する(マップ表示)。
##   2Dの台(Table)のノードを、透明背景の MapViewport へ移して描き、その画像を MapOverlay が
##   補色・半透明にして3D画面の上に重ねる(shaders/map_overlay.gdshader)。2D表示に戻すと Table を元の場所へ戻す。
##   ノードをそのまま移すだけなので、ボール・照準線・キューなどもそのまま映る。
##   ボールも基本は補色・半透明。カーソルを合わせた球とその NEXT の球だけ、MapBallHighlight が通常の色で上に重ねる。
## マップ表示は AIM モジュールの MAP ボタンでオン/オフできる。3Dでショット中(UIが set_map_suppressed)は隠す。
## マップの表示/非表示はフェードで切り替える。2D⇔3D の切り替えでは、新しく出た画面をフェードインする。
## 物理・ルールには関与しない。

signal mode_changed(is_3d: bool)

## 2D表示のときの台の位置(main.tscn の Table と同じ)。マップ表示も同じ位置・大きさで重ねる。
const TABLE_POSITION_2D: Vector2 = Vector2(96.0, 24.0) * TableGeometry.WORLD_SCALE
## 3D画面の高さ(画面の高さに対する割合。640x360 のとき 266px)。下の操作パネルの分を空ける。
const VIEW_3D_HEIGHT_RATIO: float = 266.0 / 360.0
## マップのフェードの速さ(1/秒)と、2D⇔3D 切り替え時のフェードインの時間(秒)。
const MAP_FADE_RATE: float = 10.0
const VIEW_FADE_DURATION: float = 0.25

## 起動時は3D表示。
var is_3d: bool = true
## 3D表示中に2Dの台を重ねて表示するか。
var map_visible: bool = true
## ショット中などで、マップを一時的に隠しているか。
var map_suppressed: bool = false
var _map_alpha: float = 0.0
var _view_tween: Tween = null
## MAP REFRESH = HALF のときのフレームの数え。
var _map_frame: int = 0

@onready var _table: Node2D = $"../Table"
@onready var _container: SubViewportContainer = $"../View3D"
@onready var _viewport: SubViewport = $"../View3D/SubViewport"
@onready var _view: TableView3D = $"../View3D/SubViewport/TableView3D"
@onready var _map_overlay: SubViewportContainer = $"../MapOverlay"
@onready var _map_viewport: SubViewport = $"../MapOverlay/MapViewport"
@onready var _map_highlight: Node2D = $"../MapBallHighlight"


func _ready() -> void:
	GameSettings.ensure_loaded()
	_fit_to_screen()
	# 起動時は3D表示で、Table を MapViewport へ移す。親(Main)が子を準備している最中は移せないので、準備が終わってから行う
	_apply.call_deferred()


## 3D画面・マップの大きさと台の位置を、画面の大きさ(project.godot の論理解像度)に合わせる。
## main.tscn の値と同じになるが、解像度を変えたとき(縮尺を戻すときなど)にシーンを直さなくて済むようにしている。
func _fit_to_screen() -> void:
	var screen: Vector2 = get_viewport().get_visible_rect().size
	_container.size = Vector2(screen.x, roundf(screen.y * VIEW_3D_HEIGHT_RATIO))
	_map_overlay.size = screen
	_table.position = TABLE_POSITION_2D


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
	_fade_in(_container if is_3d else _table)
	mode_changed.emit(is_3d)


## 切り替えで新しく主画面に出たもの(3D画面 / 2Dの台)をフェードインする。
func _fade_in(item: CanvasItem) -> void:
	if _view_tween != null and _view_tween.is_valid():
		_view_tween.kill()
	_container.modulate.a = 1.0
	_table.modulate.a = 1.0
	item.modulate.a = 0.0
	_view_tween = create_tween()
	_view_tween.tween_property(item, "modulate:a", 1.0, VIEW_FADE_DURATION) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func set_map_visible(value: bool) -> void:
	map_visible = value
	_apply()


## マップを一時的に隠す(3Dのショット中)。戻すときはフェードで出る。
func set_map_suppressed(value: bool) -> void:
	map_suppressed = value


func _process(delta: float) -> void:
	var target: float = 1.0 if is_3d and map_visible and not map_suppressed else 0.0
	if not is_equal_approx(_map_alpha, target):
		_map_alpha = move_toward(_map_alpha, target, MAP_FADE_RATE * delta)
		_apply_map_alpha()
	# 軽量化設定 MAP REFRESH = HALF: マップは1フレームおきに描き直す
	if _map_overlay.visible and GameSettings.map_half_refresh:
		_map_frame += 1
		if _map_frame % 2 == 0:
			_map_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	elif _map_overlay.visible and _map_viewport.render_target_update_mode != SubViewport.UPDATE_ALWAYS:
		_map_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS


func _apply_map_alpha() -> void:
	var shown: bool = _map_alpha > 0.001
	_map_overlay.visible = shown
	# 3Dでマップが完全に消えている間は、2Dの台(ボール・照準線など)を描かない(見えないのに毎フレーム描き直していたため)。
	# 再び見えるようになると、各ノードは今の状態で描き直される
	_table.visible = shown or not is_3d
	if not shown:
		_map_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	elif not GameSettings.map_half_refresh:
		_map_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	(_map_overlay.material as ShaderMaterial).set_shader_parameter("fade", _map_alpha)
	_map_highlight.visible = shown
	_map_highlight.modulate.a = _map_alpha


func _apply() -> void:
	_container.visible = is_3d
	_viewport.render_target_update_mode = (
			SubViewport.UPDATE_ALWAYS if is_3d else SubViewport.UPDATE_DISABLED)
	_view.set_active(is_3d)
	if is_3d:
		_move_table(_map_viewport)
	elif _table.get_parent() != _container.get_parent():
		# 元の位置(3D画面の次 = 背景と3Dより手前、UIより奥)へ戻す
		_move_table(_container.get_parent())
		_table.get_parent().move_child(_table, _container.get_index() + 1)
	_table.position = TABLE_POSITION_2D
	_table.scale = Vector2.ONE
	if not is_3d:
		_map_alpha = 0.0
	_apply_map_alpha()


func _move_table(parent: Node) -> void:
	if _table.get_parent() != parent:
		_table.reparent(parent, false)
