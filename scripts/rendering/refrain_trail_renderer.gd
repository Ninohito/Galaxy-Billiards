class_name RefrainTrailRenderer
extends Node2D
## REFRAIN の「前回の軌跡」を台の上にうっすら描く(手球は白、的球はその球の色)。
## 止まった位置には球の大きさの輪、ポケットに落ちた球は軌跡の終わりに小さな×印。
## RefrainManager.shown_trails()(モード中・表示オンのときの前回の軌跡)を読むだけで、物理・ルールは変更しない。3D(TableView3D)も同じ色を使う。
## 3Dのマップ表示の中(台が MapViewport にあるとき)は描かない(補色の線が画面全体に重なって見づらいため。3Dは TableView3D が描く)。

## 手球(白)の軌跡と止まった位置の不透明度。
const TRAIL_ALPHA: float = 0.45
const REST_ALPHA: float = 0.55
## 色付きの球の軌跡と止まった位置の不透明度(台の緑の上で見やすいよう、手球より濃く)。
const COLOR_TRAIL_ALPHA: float = 0.8
const COLOR_REST_ALPHA: float = 0.9
## 色付きの球の軌跡を白へ寄せる割合(明るいパステル調にして、暗い色も台の上で見えるように)。
const LIGHTEN: float = 0.45
const CUE_COLOR: Color = Color(1.0, 1.0, 1.0, 1.0)

@onready var _refrain: RefrainManager = $"../../RefrainManager"


## 球ごとの軌跡の色(不透明度は呼び出し側で掛ける)。
static func trail_color(ball_id: int) -> Color:
	if ball_id == 0:
		return CUE_COLOR
	var c: Color = BallRenderer.BALL_COLORS.get(ball_id, CUE_COLOR)
	# 明るいパステル調に(色味は残す)。真っ黒の8番は白と区別できるよう、薄い藤色にする
	if c.get_luminance() < 0.1:
		return Color(0.72, 0.68, 0.86)
	return c.lerp(Color.WHITE, LIGHTEN)


## 球ごとの軌跡の線(rest = false)・止まった位置の印(rest = true)の不透明度。
static func trail_alpha(ball_id: int, rest: bool) -> float:
	if ball_id == 0:
		return REST_ALPHA if rest else TRAIL_ALPHA
	return COLOR_REST_ALPHA if rest else COLOR_TRAIL_ALPHA


func _ready() -> void:
	_refrain.previous_trails_changed.connect(queue_redraw)


## 台が 2D⇔マップ表示の間で移されたとき、描くかどうかが変わるので描き直す。
func _enter_tree() -> void:
	queue_redraw()


func _draw() -> void:
	if get_viewport() != get_tree().root:
		return
	var r: float = TableGeometry.BALL_RADIUS
	var trails: Dictionary = _refrain.shown_trails()
	for id in trails.keys():
		var trail: Dictionary = trails[id]
		var points: PackedVector2Array = trail["points"]
		if points.size() < 2:
			continue
		var color: Color = trail_color(id)
		draw_polyline(points, Color(color, trail_alpha(id, false)), 1.0, false)
		var end: Vector2 = points[points.size() - 1].round()
		var rest: Color = Color(color, trail_alpha(id, true))
		if trail["pocketed"]:
			var x: float = float(TableGeometry.px(2.0))
			draw_line(end + Vector2(-x, -x), end + Vector2(x, x), rest, 1.0)
			draw_line(end + Vector2(-x, x), end + Vector2(x, -x), rest, 1.0)
		else:
			PixelDraw.dotted_ring(self, Vector2i(end), r, rest)
