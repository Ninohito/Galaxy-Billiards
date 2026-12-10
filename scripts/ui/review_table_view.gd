class_name ReviewTableView
extends Control
## 振り返りの画面の小さな台(表示のみ)。記録した打つ前の盤面の球と、実際の軌跡を描く。
## 別の打ち方を選んでいるときは、その軌跡を明るく、実際の軌跡を薄く描く。手球が最初に当たった位置(ゴーストボール)に
## 白い輪、球どうしの接点に点を描く(接点のイメージング)。
## 台の長さはこの Control の幅に合わせて縮める(縦横の比は台と同じ)。

const CLOTH: Color = Color(0.09, 0.34, 0.28, 1)
const RAIL: Color = Color(0.04, 0.16, 0.12, 1)
const RAIL_EDGE: Color = Color(0.3, 0.9, 0.45, 1)
const POCKET: Color = Color(0.01, 0.03, 0.02, 1)
const CUE_COLOR: Color = Color(0.96, 0.96, 0.92, 1)
## 台の周りのレールの太さ(画面px)。
const RAIL_PX: float = 6.0
## 別の打ち方を見ているときの、実際の軌跡の不透明度の倍率。
const FADED_TRAIL: float = 0.3
const CONTACT_COLOR: Color = Color(1.0, 1.0, 1.0, 0.95)
const TOUCH_COLOR: Color = Color(1.0, 0.6, 0.2, 1.0)

var _balls: Array[Dictionary] = []
var _trails: Dictionary = {}
var _option_trails: Dictionary = {}
var _has_option: bool = false
var _contact: Variant = null
var _contact_ball: int = -1
var _target_id: int = -1
var _pockets: Array[PocketShape] = []


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pockets = RailGeometry.build_pockets()


## snapshot: GameManager.capture_snapshot の盤面、trails: 実際の球ごとの軌跡({id: {"points", "pocketed"}})。
## option_trails: 別の打ち方の軌跡(空なら実際のショットだけ)。contact / contact_ball: 見ているショットの、
## 手球が最初に当たった位置(null なら描かない)と当たった球。
func set_shot(snapshot: Dictionary, trails: Dictionary, option_trails: Dictionary = {}, has_option: bool = false,
		contact: Variant = null, contact_ball: int = -1) -> void:
	_option_trails = option_trails
	_has_option = has_option
	_contact = contact
	_contact_ball = contact_ball
	_balls = []
	for entry in snapshot.get("balls", []):
		_balls.append(entry)
	_trails = trails
	_target_id = NineBallRules.get_lowest_target_id(MatchReview.balls_from_snapshot(snapshot)) if not snapshot.is_empty() else -1
	queue_redraw()


func _scale() -> float:
	return (size.x - RAIL_PX * 2.0) / TableGeometry.PLAYFIELD_SIZE.x


func _to_view(p: Vector2) -> Vector2:
	return Vector2(RAIL_PX, RAIL_PX) + p * _scale()


func _draw() -> void:
	var k: float = _scale()
	var field: Vector2 = TableGeometry.PLAYFIELD_SIZE * k
	draw_rect(Rect2(Vector2.ZERO, field + Vector2.ONE * RAIL_PX * 2.0), RAIL)
	draw_rect(Rect2(Vector2.ONE * RAIL_PX, field), CLOTH)
	draw_rect(Rect2(Vector2.ZERO, field + Vector2.ONE * RAIL_PX * 2.0), RAIL_EDGE, false, 1.0)
	var r: float = maxf(2.0, TableGeometry.BALL_RADIUS * k)
	for pocket in _pockets:
		draw_circle(_to_view(pocket.mouth_center + pocket.outward * TableGeometry.BALL_RADIUS * 0.6), r * 1.6, POCKET)
	# 軌跡(手球は白、的球はその色。RefrainTrailRenderer と同じ色)。別の打ち方を見ているときは実際の軌跡を薄く
	_draw_trails(_trails, FADED_TRAIL if _has_option else 1.0, r)
	if _has_option:
		_draw_trails(_option_trails, 1.0, r)
	# 打つ前の球
	for entry in _balls:
		if bool(entry["pocketed"]):
			continue
		var id: int = int(entry["id"])
		var center: Vector2 = _to_view(entry["position"])
		var color: Color = CUE_COLOR if id == 0 else BallRenderer.BALL_COLORS.get(id, CUE_COLOR)
		draw_circle(center, r, color)
		if id == NineBallRules.NINE_BALL_ID:
			draw_circle(center, r * 0.45, CUE_COLOR)  # 9番(ストライプ)は1番と見分けるため中を白く
		if id == _target_id:
			draw_arc(center, r + 2.0, 0.0, TAU, 20, RAIL_EDGE, 1.0)
	# 手球が最初に当たった位置(ゴーストボール)と、球どうしの接点
	if _contact != null:
		var ghost: Vector2 = _to_view(_contact)
		draw_arc(ghost, r, 0.0, TAU, 20, CONTACT_COLOR, 1.0)
		for entry in _balls:
			if int(entry["id"]) == _contact_ball:
				var obj: Vector2 = _to_view(entry["position"])
				draw_circle(ghost + (obj - ghost).normalized() * r, 1.5, TOUCH_COLOR)


func _draw_trails(trails: Dictionary, alpha_scale: float, r: float) -> void:
	for id in trails:
		var trail: Dictionary = trails[id]
		var points: PackedVector2Array = trail["points"]
		if points.size() < 2:
			continue
		var color: Color = RefrainTrailRenderer.trail_color(int(id))
		color.a = RefrainTrailRenderer.trail_alpha(int(id), false) * alpha_scale
		var view: PackedVector2Array = PackedVector2Array()
		for p in points:
			view.append(_to_view(p))
		draw_polyline(view, color, 1.0)
		var last: Vector2 = view[view.size() - 1]
		if bool(trail["pocketed"]):
			draw_line(last + Vector2(-3, -3), last + Vector2(3, 3), color, 1.0)
			draw_line(last + Vector2(-3, 3), last + Vector2(3, -3), color, 1.0)
		else:
			draw_arc(last, r, 0.0, TAU, 16, color, 1.0)
