class_name BallSelectionTag
extends Node2D
## ホバー中の的球の強調・番号タグ表示と、次の番号球(NEXT)のパルスリング＋「NEXT : n」表示を行う。
## 表示のみを担当し、物理状態・ルール判定には影響を与えない。table.tscn の子でプレイフィールド原点に置く。

const TAG_BG: Color = Color(0.055, 0.29, 0.15, 1.0)
const TAG_BORDER: Color = Color(0.3, 0.9, 0.45, 1.0)
const TAG_TEXT: Color = Color(1.0, 0.92, 0.3, 1.0)

const NEXT_RING_COLOR: Color = Color(0.3, 0.92, 1.0, 0.8)
const NEXT_BG: Color = Color(0.04, 0.17, 0.25, 1.0)
const NEXT_BORDER: Color = Color(0.3, 0.92, 1.0, 1.0)
const NEXT_TEXT: Color = Color(0.85, 0.98, 1.0, 1.0)

const NEXT_PULSE_DURATION: float = 1.6
const NEXT_PAUSE_DURATION: float = 1.1
const NEXT_MIN_RADIUS_SCALE: float = 1.18
const NEXT_MAX_RADIUS_SCALE: float = 1.45
const NEXT_LINE_WIDTH: float = 1.0

## 大きさは縮尺 1.0 のときの値に TableGeometry.WORLD_SCALE を掛けて整数にしたもの(1.5 で番号3倍・余白3px・間隔8px)。
var GLYPH_SCALE: int = TableGeometry.px(2.0)
var PADDING: int = TableGeometry.px(2.0)
## 球とタグの間隔(px)。
var GAP: int = TableGeometry.px(5.0)
## "NEXT : n" の文字の1ドットの大きさ。
var NEXT_GLYPH: int = TableGeometry.px(1.0)
## ホバー用の点線リングの、球からの離れ具合(px)。
var HOVER_RING_GAP: float = float(TableGeometry.px(3.0))

const GLYPHS: Dictionary = {
	"N": ["#.#", "##.", "###", ".##", "#.#"],
	"E": ["###", "#..", "###", "#..", "###"],
	"X": ["#.#", "#.#", ".#.", "#.#", "#.#"],
	"T": ["###", ".#.", ".#.", ".#.", ".#."],
	":": [".", "#", ".", "#", "."],
}

## 現在ホバー中のボール。なければ null。
var target: BallState = null
## ホバー球が正式ターゲット(白円)と重複するとき false にし、ホバー輪郭を重ねない。
var show_hover_ring: bool = true
## ホバー球の次に狙う残存球。なければ null。
var next_target: BallState = null

var _next_pulse_time: float = 0.0
var _last_next_id: int = -1


func show_for(state: BallState, p_next_target: BallState = null, p_show_hover_ring: bool = true) -> void:
	var next_id: int = p_next_target.ball_id if p_next_target != null else -1
	if next_id != _last_next_id:
		_next_pulse_time = 0.0
		_last_next_id = next_id
	target = state
	next_target = p_next_target
	show_hover_ring = p_show_hover_ring
	queue_redraw()


func clear() -> void:
	if target == null and next_target == null:
		return
	target = null
	next_target = null
	show_hover_ring = true
	_next_pulse_time = 0.0
	_last_next_id = -1
	queue_redraw()


func _process(delta: float) -> void:
	if target == null and next_target == null:
		return
	if target != null and target.is_pocketed:
		clear()
		return
	if next_target != null:
		if next_target.is_pocketed:
			next_target = null
			_next_pulse_time = 0.0
			_last_next_id = -1
		else:
			_next_pulse_time = fposmod(_next_pulse_time + delta, NEXT_PULSE_DURATION + NEXT_PAUSE_DURATION)
	queue_redraw()


func _draw() -> void:
	if next_target != null and not next_target.is_pocketed and BallRenderer.DIGITS.has(next_target.ball_id):
		var next_at: Variant = _ball_on_canvas(next_target)
		if next_at != null:
			_draw_next_indicator(next_target, next_at)
	if target != null and BallRenderer.DIGITS.has(target.ball_id):
		var at: Variant = _ball_on_canvas(target)
		if at != null:
			_draw_hover_indicator(target, at)


## 球を描く位置と半径(このノードの座標)。Vector3(x, y, 半径)。描かないときは null。
## 2Dの台ではプレイフィールド座標そのまま。3D画面用(BallTagOverlay3D)は画面へ投影した値にする。
func _ball_on_canvas(state: BallState) -> Variant:
	return Vector3(state.position.x, state.position.y, state.radius)


## タグを収める範囲(このノードの座標)。上端より上にはみ出すときは球の下に出す。
func _tag_bounds() -> Rect2:
	var rail: float = TableGeometry.RAIL_WIDTH
	return Rect2(Vector2(-rail, -rail), TableGeometry.get_outer_size())


## 枠つきの四角(枠と中を重ねずに描くので、半透明で描いても枠の色が透けない)。
func _framed_rect(rect: Rect2, border: Color, bg: Color) -> void:
	draw_rect(Rect2(rect.position.x, rect.position.y, rect.size.x, 1), border)
	draw_rect(Rect2(rect.position.x, rect.end.y - 1, rect.size.x, 1), border)
	draw_rect(Rect2(rect.position.x, rect.position.y + 1, 1, rect.size.y - 2), border)
	draw_rect(Rect2(rect.end.x - 1, rect.position.y + 1, 1, rect.size.y - 2), border)
	draw_rect(rect.grow(-1), bg)


func _draw_hover_indicator(state: BallState, at: Vector3) -> void:
	var center: Vector2i = Vector2i(Vector2(at.x, at.y).round())
	var r: int = int(at.z)
	# 正式ターゲット(白い円)と重なる場合はホバー用リングを出さず、優先順位1の白円を保つ
	if show_hover_ring:
		PixelDraw.dotted_ring(self, center, float(r) + HOVER_RING_GAP, TAG_TEXT)

	var w: int = 3 * GLYPH_SCALE + PADDING * 2 + 2
	var h: int = 5 * GLYPH_SCALE + PADDING * 2 + 2
	var left: int = _clamp_tag_left(center.x - int(float(w) * 0.5), w)
	var top: int = center.y - r - GAP - h
	var above: bool = top >= int(_tag_bounds().position.y)
	if not above:
		top = center.y + r + GAP

	_framed_rect(Rect2(left, top, w, h), TAG_BORDER, TAG_BG)
	_draw_glyph(left + 1 + PADDING, top + 1 + PADDING, BallRenderer.DIGITS[state.ball_id], GLYPH_SCALE, TAG_TEXT)
	_draw_pointer(clampi(center.x, left + 2, left + w - 3), top, h, above, TAG_BORDER)


func _draw_next_indicator(state: BallState, at: Vector3) -> void:
	var center_f: Vector2 = Vector2(at.x, at.y).round()
	var center: Vector2i = Vector2i(center_f)
	var r: int = int(at.z)

	PixelDraw.draw_pulse_ring(
		self,
		center_f,
		at.z * NEXT_MIN_RADIUS_SCALE,
		at.z * NEXT_MAX_RADIUS_SCALE,
		_next_pulse_time,
		NEXT_PULSE_DURATION,
		NEXT_PAUSE_DURATION,
		NEXT_RING_COLOR,
		NEXT_LINE_WIDTH
	)

	# "NEXT : n" (1pxピクセルフォント)
	var g: int = NEXT_GLYPH
	var text_w: int = (3 + 1 + 3 + 1 + 3 + 1 + 3 + 2 + 1 + 2 + 3) * g  # 23ドット
	var w: int = text_w + PADDING * 2 + 2
	var h: int = 5 * g + PADDING * 2 + 2
	var left: int = _clamp_tag_left(center.x - int(float(w) * 0.5), w)
	var top: int = center.y - r - GAP - h
	var above: bool = top >= int(_tag_bounds().position.y)
	if not above:
		top = center.y + r + GAP

	_framed_rect(Rect2(left, top, w, h), NEXT_BORDER, NEXT_BG)

	var gx: int = left + 1 + PADDING
	var gy: int = top + 1 + PADDING
	for ch in ["N", "E", "X", "T"]:
		_draw_glyph(gx, gy, GLYPHS[ch], g, NEXT_TEXT)
		gx += 4 * g
	gx += g
	_draw_glyph(gx, gy, GLYPHS[":"], g, NEXT_TEXT)
	gx += 3 * g
	_draw_glyph(gx, gy, BallRenderer.DIGITS[state.ball_id], g, NEXT_TEXT)

	_draw_pointer(clampi(center.x, left + 2, left + w - 3), top, h, above, NEXT_BORDER)


func _draw_glyph(x: int, y: int, rows: Array, scale: int, color: Color) -> void:
	for row in range(rows.size()):
		var line: String = rows[row]
		for col in range(line.length()):
			if line[col] == "#":
				draw_rect(Rect2(x + col * scale, y + row * scale, scale, scale), color)


func _draw_pointer(center_x: int, top: int, h: int, above: bool, color: Color) -> void:
	if above:
		draw_rect(Rect2(center_x - 1, top + h, 3, 1), color)
		draw_rect(Rect2(center_x, top + h + 1, 1, 1), color)
	else:
		draw_rect(Rect2(center_x - 1, top - 1, 3, 1), color)
		draw_rect(Rect2(center_x, top - 2, 1, 1), color)


func _clamp_tag_left(left: int, w: int) -> int:
	var bounds: Rect2 = _tag_bounds()
	return clampi(left, int(bounds.position.x), int(bounds.end.x) - w)
