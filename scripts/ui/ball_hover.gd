class_name BallHover
extends Node
## カーソルが的球(1〜9番)に重なっている間だけ、その球の強調・番号タグと、
## 次に狙う番号球の NEXT 表示を行う。全ボールが停止している間のみ表示し、
## 移動中は表示を停止する。物理状態・ルール判定には影響を与えない。
## 3D表示では、まず3D画面の球(TableView3D.pick_ball)を調べ、無ければマップ表示(表示中のときだけ)の球を調べる。
## 3D画面のタグは BallTagOverlay3D が、ここで設定した SelectionTag を読んで描く。

## 球の半径に加えて、カーソルを球と見なす余白(px)。
const PICK_MARGIN: float = 4.0 * TableGeometry.WORLD_SCALE

@onready var _physics: BilliardPhysicsWorld = $"../PhysicsWorld"
@onready var _balls_layer: Node2D = $"../Table/Balls"
@onready var _tag: BallSelectionTag = $"../Table/SelectionTag"
@onready var _view_mode: ViewModeController = $"../ViewModeController"
@onready var _view3d: TableView3D = $"../View3D/SubViewport/TableView3D"
@onready var _ui: UIController = get_node_or_null("../GameUI") as UIController


func _process(_delta: float) -> void:
	# 動いている間と、3Dのキュー操作モード(カーソルを画面に固定)の間は出さない
	var cue_mode: bool = _ui != null and _ui.mouse_aiming
	if _physics.is_any_moving() or cue_mode or Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_tag.clear()
		return

	# 3Dのマップ表示中は台が MapViewport の中にあるが、画面上の位置・大きさは2Dと同じなので、
	# 主画面のカーソル位置を台の座標へ直して使う(2Dでも同じ結果になる)。
	var mouse: Vector2 = get_viewport().get_mouse_position()
	var hovered: BallState = null
	if _view_mode.is_3d:
		hovered = _view3d.pick_ball(mouse)
	if hovered == null and (not _view_mode.is_3d or _view_mode.map_visible):
		hovered = pick_ball_at(_balls_layer.get_global_transform().affine_inverse() * mouse)
	if hovered == null:
		_tag.clear()
		return
	var formal_target_id: int = NineBallRules.get_lowest_target_id(_physics.balls)
	var show_hover_ring: bool = hovered.ball_id != formal_target_id
	var next_ball: BallState = _find_next_ball_after(hovered.ball_id)
	if hovered != _tag.target or next_ball != _tag.next_target or show_hover_ring != _tag.show_hover_ring:
		_tag.show_for(hovered, next_ball, show_hover_ring)


## プレイフィールド座標 pos にある的球(1〜9番)を返す。無ければ null。
func pick_ball_at(pos: Vector2) -> BallState:
	var best: BallState = null
	var best_dist: float = INF
	for state in _physics.balls:
		if state.ball_id < 1 or state.is_pocketed:
			continue
		var dist: float = state.position.distance_to(pos)
		if dist <= state.radius + PICK_MARGIN and dist < best_dist:
			best = state
			best_dist = dist
	return best


func _find_next_ball_after(ball_id: int) -> BallState:
	var best: BallState = null
	for state in _physics.balls:
		if state.ball_id <= ball_id or state.is_pocketed:
			continue
		if best == null or state.ball_id < best.ball_id:
			best = state
	return best
