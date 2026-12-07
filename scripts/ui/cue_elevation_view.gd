class_name CueElevationView
extends Panel
## キューの角度(立て具合)を横から見た図で示す(ユーザー指示: キューを立てると図が出現する)。表示だけ。
## 台の線・手球・キューと、水平からの角度の弧・数値を描く。角度が 0(水平)のときはフェードで消える。
## キューは種類ごとの色・太さ(CueRenderer.colors_for / CueType.thickness_scale)で描き、先端は撞点(縦)に当てる。
## 撞点は手球の上の印で示し、手球の中心を通るキューの向きの点線と比べて上下がわかる(横から見るので縦だけ。横は SPIN モジュール)。撞点はキューに垂直な面の中で取る(3Dと同じ)。
## 置き場所と見た目(モジュールと同じ枠)は UIController が決める。

const TEXT_COLOR: Color = Color(1, 0.92, 0.3, 1)
const DIM_COLOR: Color = Color(0.75, 0.68, 0.2, 1)
const LINE_COLOR: Color = Color(0.2, 0.55, 0.3, 1)
const BALL_COLOR: Color = Color(0.95, 0.95, 0.9, 1)
const BALL_SHADE: Color = Color(0.72, 0.74, 0.76, 1)
## 手球の中心を通るキューの向きの線(撞点のずれの目安)。
const CENTER_LINE_COLOR: Color = Color(0.45, 0.5, 0.55, 1)
## 撞点の印の色(手球の白とキューの色のどちらからも見分けやすいオレンジ)。
const TIP_MARK_COLOR: Color = Color(1.0, 0.45, 0.1, 1)
## 図の大きさ(px)。手球の半径、キューの全長(PLAY。種類ごとに CueType.LENGTH_SCALE 倍。握りが見えるよう実物より
## 短く描く。手元は枠で切れる)、弧の半径。
const BALL_R: float = 13.0
const CUE_LEN: float = 100.0
const ARC_R: float = 24.0
## キューの太さ(px、PLAY の先端と手元)。種類ごとに CueType.thickness_scale 倍。
const TIP_WIDTH: float = 3.0
const BUTT_WIDTH: float = 7.0
const FADE_RATE: float = 6.0
## これより小さい角度(度)は水平とみなして消す。
const SHOW_MIN_DEG: float = 0.5
## 図の領域(パネルの中の左端からの位置と幅)。左は見出しと数値。
const DIAGRAM_LEFT: float = 64.0

var _elevation: float = 0.0
var _kind: CueType.Kind = CueType.Kind.PLAY
var _colors: Dictionary = CueRenderer.colors_for(CueType.Kind.PLAY)
var _tip_y: float = 0.0
var _shown: float = 0.0
var _title: Label
var _value: Label
var _diagram: Control


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title = _make_label(Rect2(8.0, 3.0, 60.0, 21.0), "ANGLE", TEXT_COLOR)
	_title.theme_type_variation = &"HeadingLabel"
	_value = _make_label(Rect2(8.0, 28.0, 60.0, 21.0), "", TEXT_COLOR)
	_diagram = Control.new()
	_diagram.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# 立てたキューの手元は枠で切る
	_diagram.clip_contents = true
	_diagram.position = Vector2(DIAGRAM_LEFT, 4.0)
	_diagram.size = Vector2(size.x - DIAGRAM_LEFT - 4.0, size.y - 8.0)
	_diagram.draw.connect(_draw_diagram)
	add_child(_diagram)
	modulate.a = 0.0
	visible = false


func _make_label(rect: Rect2, text: String, color: Color) -> Label:
	var label: Label = Label.new()
	label.position = rect.position
	label.size = rect.size
	label.text = text
	label.add_theme_color_override("font_color", color)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(label)
	return label


## キューの角度(度)。0 なら消える。
func set_elevation(degrees: float) -> void:
	if is_equal_approx(degrees, _elevation):
		return
	_elevation = degrees
	_value.text = tr("%d deg") % roundi(degrees)
	_diagram.queue_redraw()


## 描くキューの種類と撞点の縦(-1〜1、+ が上 = 押し)。
func set_cue(kind: CueType.Kind, tip_y: float) -> void:
	if kind == _kind and is_equal_approx(tip_y, _tip_y):
		return
	if kind != _kind:
		_kind = kind
		_colors = CueRenderer.colors_for(kind)
	_tip_y = tip_y
	_diagram.queue_redraw()


func is_shown() -> bool:
	return visible and _elevation >= SHOW_MIN_DEG


## 手球の中心から見た撞点(図の座標、y は下向き)。キューに垂直な面の中で、上へ 撞点Y × 半径 × MAX_TIP_OFFSET_RATIO。
func tip_contact_offset() -> Vector2:
	var theta: float = deg_to_rad(_elevation)
	var toward_ball: Vector2 = Vector2(cos(theta), sin(theta))
	var up: Vector2 = Vector2(sin(theta), -cos(theta))
	var offset: float = clampf(_tip_y, -1.0, 1.0) * ShotData.MAX_TIP_OFFSET_RATIO * BALL_R
	return up * offset - toward_ball * sqrt(BALL_R * BALL_R - offset * offset)


func _process(delta: float) -> void:
	var goal: float = 1.0 if _elevation >= SHOW_MIN_DEG else 0.0
	_shown = move_toward(_shown, goal, FADE_RATE * delta)
	modulate.a = _shown
	visible = _shown > 0.0


## 横から見た図: 右に手球、左上からキューが撞点へ向かう(手元が上がるほど立つ)。
func _draw_diagram() -> void:
	var area: Vector2 = _diagram.size
	var ground: float = area.y - 3.0
	var ball: Vector2 = Vector2(area.x - BALL_R - 8.0, ground - BALL_R).round()
	var theta: float = deg_to_rad(_elevation)
	var toward_ball: Vector2 = Vector2(cos(theta), sin(theta))
	var contact: Vector2 = ball + tip_contact_offset()
	# 台の線と、撞点の高さの水平の目安(点線)
	_diagram.draw_line(Vector2(0.0, ground), Vector2(area.x, ground), LINE_COLOR, 2.0)
	var x: float = contact.x - 4.0
	while x > contact.x - ARC_R - 14.0:
		_diagram.draw_line(Vector2(x, contact.y).round(), Vector2(x - 3.0, contact.y).round(), DIM_COLOR, 1.0)
		x -= 6.0
	# 角度の弧(水平から、撞点を中心に)
	var steps: int = maxi(ceili(_elevation / 6.0), 1)
	var prev: Vector2 = contact + Vector2(-ARC_R, 0.0)
	for i in range(1, steps + 1):
		var a: float = theta * float(i) / float(steps)
		var p: Vector2 = contact + Vector2(-cos(a), -sin(a)) * ARC_R
		_diagram.draw_line(prev.round(), p.round(), DIM_COLOR, 1.0)
		prev = p
	# 手球(下側に影の三日月)
	_diagram.draw_circle(ball, BALL_R, BALL_SHADE)
	_diagram.draw_circle(ball + Vector2(-1.0, -1.0), BALL_R - 1.0, BALL_COLOR)
	# 手球の中心を通るキューの向きの線(点線)。撞点がこの線からどれだけずれているかで上下がわかる
	var axis_len: float = BALL_R + 10.0
	var t: float = 0.0
	while t < axis_len:
		_diagram.draw_line((ball - toward_ball * t).round(), (ball - toward_ball * minf(t + 2.0, axis_len)).round(),
				CENTER_LINE_COLOR, 1.0)
		t += 4.0
	_diagram.draw_rect(Rect2(ball.round() - Vector2.ONE, Vector2(2.0, 2.0)), CENTER_LINE_COLOR)
	# キュー(先端 = 撞点)
	_draw_cue(contact, -toward_ball)
	# 撞点の印
	_diagram.draw_circle(contact, 2.0, TIP_MARK_COLOR)


## 先端 tip から back の向きへ、種類ごとの部位の色・太さでキューを描く(CueRenderer の部位の割合を使う)。
func _draw_cue(tip: Vector2, back: Vector2) -> void:
	var length: float = CUE_LEN * float(CueType.LENGTH_SCALE[_kind])
	var thick: float = CueType.thickness_scale(_kind)
	var side: Vector2 = Vector2(back.y, -back.x)  # キューの上側(図で上を向く側)
	if side.y > 0.0:
		side = -side
	var parts: Array = [
		[0.0, 0.012, "tip"],
		[0.012, CueRenderer.PART_FERRULE_END, "ferrule"],
		[CueRenderer.PART_FERRULE_END, CueRenderer.PART_SHAFT_END, "shaft_base"],
		[CueRenderer.PART_SHAFT_END, CueRenderer.PART_JOINT_END, "joint_ring"],
		[CueRenderer.PART_JOINT_END, CueRenderer.PART_FOREARM_END, "forearm"],
		[CueRenderer.PART_FOREARM_END, CueRenderer.PART_GRIP_END, "grip_base"],
		[CueRenderer.PART_GRIP_END, CueRenderer.PART_SLEEVE_END, "butt_sleeve"],
		[CueRenderer.PART_SLEEVE_END, 1.0, "butt_ring"],
	]
	# 部位ごとの帯。先端は最低3px 見えるよう少し伸ばす
	for part in parts:
		var s0: float = float(part[0])
		var s1: float = float(part[1])
		var l0: float = s0 * length
		var l1: float = maxf(s1 * length, l0 + (3.0 if part[2] == "tip" else 1.0))
		_band(tip, back, side, l0, l1, _width_at(s0) * thick, _width_at(s1) * thick, _colors[part[2]])
	# 握りの模様(斜めの格子の代わりに、間隔をあけた明るい帯)と、継ぎ目・握りの縁
	var grip0: float = CueRenderer.PART_FOREARM_END * length
	var grip1: float = CueRenderer.PART_GRIP_END * length
	var l: float = grip0 + 3.0
	while l < grip1 - 2.0:
		var s: float = l / length
		_band(tip, back, side, l, l + 2.0, _width_at(s) * thick, _width_at(s) * thick, _colors["lattice_main"])
		l += 6.0
	for edge in [grip0, grip1 - 1.0]:
		var s: float = edge / length
		_band(tip, back, side, edge, edge + 1.0, _width_at(s) * thick, _width_at(s) * thick, _colors["grip_trim"])
	# シャフトの光沢(上側の1px)
	var g0: float = CueRenderer.PART_FERRULE_END * length
	var g1: float = CueRenderer.PART_SHAFT_END * length
	var w0: float = _width_at(CueRenderer.PART_FERRULE_END) * thick
	var w1: float = _width_at(CueRenderer.PART_SHAFT_END) * thick
	_diagram.draw_line((tip + back * g0 + side * (w0 * 0.5 - 1.0)).round(),
			(tip + back * g1 + side * (w1 * 0.5 - 1.0)).round(), _colors["shaft_sheen"], 1.0)


func _width_at(s: float) -> float:
	return lerpf(TIP_WIDTH, BUTT_WIDTH, s)


## 先端から l0〜l1 の部分の帯(太さ w0〜w1)を塗る。
func _band(tip: Vector2, back: Vector2, side: Vector2, l0: float, l1: float, w0: float, w1: float, color: Color) -> void:
	var a: Vector2 = tip + back * l0
	var b: Vector2 = tip + back * l1
	var points: PackedVector2Array = PackedVector2Array([
		a + side * w0 * 0.5, b + side * w1 * 0.5, b - side * w1 * 0.5, a - side * w0 * 0.5])
	_diagram.draw_colored_polygon(points, color)
