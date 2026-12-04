class_name BallTagOverlay3D
extends BallSelectionTag
## 3D画面の上に、ホバー中の的球の番号タグと NEXT の表示を重ねる(2Dの SelectionTag と同じ見た目)。
## どの球かは2Dの SelectionTag(BallHover が設定する)の target / next_target を読むだけで、
## 位置と大きさは TableView3D で画面へ投影する。3D表示のときだけ表示する(ViewModeController は関与しない)。
## 不透明度は OVERLAY_ALPHA(Main の modulate ではなく、ここで設定する)。表示のみ。

const OVERLAY_ALPHA: float = 0.8

## 3D画面の範囲(主画面の座標)。タグはこの中に収める。
var _view_rect: Rect2 = Rect2()

@onready var _source: BallSelectionTag = $"../Table/SelectionTag"
@onready var _view_mode: ViewModeController = $"../ViewModeController"
@onready var _container: SubViewportContainer = $"../View3D"
@onready var _view: TableView3D = $"../View3D/SubViewport/TableView3D"


## 前のフレームでタグを描いていたか。
var _drew_content: bool = false


func _ready() -> void:
	modulate.a = OVERLAY_ALPHA


func _process(_delta: float) -> void:
	visible = _view_mode.is_3d
	target = _source.target
	next_target = _source.next_target
	show_hover_ring = _source.show_hover_ring
	_next_pulse_time = _source._next_pulse_time
	_view_rect = _container.get_global_rect()
	# 何も出していない間は描き直さない(出していたものを消すときは1回だけ描き直す)
	var has_content: bool = visible and (target != null or next_target != null)
	if has_content or _drew_content:
		queue_redraw()
	_drew_content = has_content


func _ball_on_canvas(state: BallState) -> Variant:
	return _view.project_ball(state)


func _tag_bounds() -> Rect2:
	return _view_rect
