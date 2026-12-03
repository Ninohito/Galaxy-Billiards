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

const GLYPH_SCALE: int = 2
const PADDING: int = 2
## 球とタグの間隔(px)。
const GAP: int = 5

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
		_draw_next_indicator(next_target)
	if target != null and BallRenderer.DIGITS.has(target.ball_id):
		_draw_hover_indicator(target)


func _draw_hover_indicator(state: BallState) -> void:
	var center: Vector2i = Vector2i(state.position.round())
	var r: int = int(state.radius)
	# 正式ターゲット(白い円)と重なる場合はホバー用リングを出さず、優先順位1の白円を保つ
	if show_hover_ring:
		PixelDraw.dotted_ring(self, center, float(r) + 3.0, TAG_TEXT)

	var w: int = 3 * GLYPH_SCALE + PADDING * 2 + 2
	var h: int = 5 * GLYPH_SCALE + PADDING * 2 + 2
	var left: int = _clamp_tag_left(center.x - int(float(w) * 0.5), w)
	var top: int = center.y - r - GAP - h
	var above: bool = top >= -int(TableGeometry.RAIL_WIDTH)
	if not above:
		top = center.y + r + GAP

	draw_rect(Rect2(left, top, w, h), TAG_BORDER)
	draw_rect(Rect2(left + 1, top + 1, w - 2, h - 2), TAG_BG)
	_draw_glyph(left + 1 + PADDING, top + 1 + PADDING, BallRenderer.DIGITS[state.ball_id], GLYPH_SCALE, TAG_TEXT)
	_draw_pointer(clampi(center.x, left + 2, left + w - 3), top, h, above, TAG_BORDER)


func _draw_next_indicator(state: BallState) -> void:
	var center_f: Vector2 = state.position.round()
	var center: Vector2i = Vector2i(center_f)
	var r: int = int(state.radius)

	PixelDraw.draw_pulse_ring(
		self,
		center_f,
		state.radius * NEXT_MIN_RADIUS_SCALE,
		state.radius * NEXT_MAX_RADIUS_SCALE,
		_next_pulse_time,
		NEXT_PULSE_DURATION,
		NEXT_PAUSE_DURATION,
		NEXT_RING_COLOR,
		NEXT_LINE_WIDTH
	)

	# "NEXT : n" (1pxピクセルフォント)
	var text_w: int = 3 + 1 + 3 + 1 + 3 + 1 + 3 + 2 + 1 + 2 + 3  # 23px
	var w: int = text_w + PADDING * 2 + 2
	var h: int = 5 + PADDING * 2 + 2
	var left: int = _clamp_tag_left(center.x - int(float(w) * 0.5), w)
	var top: int = center.y - r - GAP - h
	var above: bool = top >= -int(TableGeometry.RAIL_WIDTH)
	if not above:
		top = center.y + r + GAP

	draw_rect(Rect2(left, top, w, h), NEXT_BORDER)
	draw_rect(Rect2(left + 1, top + 1, w - 2, h - 2), NEXT_BG)

	var gx: int = left + 1 + PADDING
	var gy: int = top + 1 + PADDING
	for ch in ["N", "E", "X", "T"]:
		_draw_glyph(gx, gy, GLYPHS[ch], 1, NEXT_TEXT)
		gx += 4
	gx += 1
	_draw_glyph(gx, gy, GLYPHS[":"], 1, NEXT_TEXT)
	gx += 3
	_draw_glyph(gx, gy, BallRenderer.DIGITS[state.ball_id], 1, NEXT_TEXT)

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
	var min_x: int = -int(TableGeometry.RAIL_WIDTH)
	var max_x: int = int(TableGeometry.PLAYFIELD_SIZE.x + TableGeometry.RAIL_WIDTH) - w
	return clampi(left, min_x, max_x)
