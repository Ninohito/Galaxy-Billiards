class_name PowerControl
extends Control
## POWER ゲージの表示と、PLAYキューの強さの上限のドラッグ入力。動きそのものは PowerGauge が担当する。
## 目盛りは非線形: 値が高いほど間隔が狭い(位置 = (値 / 最大)^SCALE_EXPONENT)。100% は中央より少し右に来る。
## 100% を超える部分は強打の領域として色を変える。
## 上限(limit)までの使える領域は暗いオレンジ、上限より上は使えない領域として暗く斜線で示し、ゲージがそこへ入った分は暗く塗る(撃つ強さは上限で頭打ち)。
## adjustable のとき(PLAYキュー)、バーをドラッグすると上限を LIMIT_STEP(5%)刻みで動かせる。

## 上限をドラッグで動かしたとき(値は LIMIT_STEP 刻み)。
signal limit_dragged(value: float)

const TRACK_BORDER: Color = Color(0.3, 0.9, 0.45, 1.0)
const TRACK_BG: Color = Color(0.02, 0.1, 0.05, 1.0)
const FILL_COLOR: Color = Color(1.0, 0.92, 0.3, 1.0)
const FILL_OVER: Color = Color(1.0, 0.5, 0.2, 1.0)
## 上限を超えた分のゲージの色(暗い)。
const FILL_EXCESS: Color = Color(0.32, 0.27, 0.08, 1.0)
const HANDLE_OUTLINE: Color = Color(0.02, 0.1, 0.05, 1.0)
const LOCKED_BG: Color = Color(0.0, 0.03, 0.015, 1.0)
## 上限までの使える領域の背景(暗いオレンジ)。PLAYキューではつまみの位置に合わせて伸び縮みする。
const USABLE_BG: Color = Color(0.36, 0.17, 0.03, 1.0)
const LOCKED_STRIPE: Color = Color(0.12, 0.3, 0.17, 1.0)
## 上限の目印(つまみ)。動かせるときは明るい。
const LIMIT_MARK: Color = Color(1.0, 0.92, 0.3, 1.0)
const LIMIT_MARK_FIXED: Color = Color(0.3, 0.9, 0.45, 1.0)
const MARGIN: int = 6
const TRACK_HEIGHT: int = 12
## 目盛りの曲がり具合(1 で等間隔、小さいほど高い値の間隔が狭い)。0.515 で 100% がバーの7割の位置(0.5^0.515 ≒ 0.70)。
const SCALE_EXPONENT: float = 0.515
## 上限のドラッグの刻みと範囲。
const LIMIT_STEP: float = 0.05
const LIMIT_MIN: float = 0.05

## 表示するゲージの値(0.0〜ShotData.MAX_POWER。上限を超えていてもそのまま)。
var value: float = 0.0:
	set(v):
		var clamped: float = clampf(v, 0.0, ShotData.MAX_POWER)
		if is_equal_approx(clamped, value):
			return
		value = clamped
		queue_redraw()

## 強さの上限(これより上は使えない)。
var limit: float = ShotData.MAX_POWER:
	set(v):
		if is_equal_approx(v, limit):
			return
		limit = v
		queue_redraw()

## 上限をドラッグで動かせるか(PLAYキューで、ゲージ・ストローク中でないとき)。
var adjustable: bool = false:
	set(v):
		if v == adjustable:
			return
		adjustable = v
		if not v:
			_dragging = false
		mouse_default_cursor_shape = Control.CURSOR_HSIZE if v else Control.CURSOR_ARROW
		queue_redraw()

## ゲージが動いている間 true(つまみを強調する)。
var charging: bool = false:
	set(v):
		if v == charging:
			return
		charging = v
		queue_redraw()

var _dragging: bool = false


## 値 → バーの中での位置(0〜1)。
static func value_to_ratio(v: float) -> float:
	return pow(clampf(v / ShotData.MAX_POWER, 0.0, 1.0), SCALE_EXPONENT)


## バーの中での位置(0〜1) → 値。
static func ratio_to_value(r: float) -> float:
	return pow(clampf(r, 0.0, 1.0), 1.0 / SCALE_EXPONENT) * ShotData.MAX_POWER


## 上限の値を刻みにそろえる。
static func snap_limit(v: float) -> float:
	return clampf(roundf(v / LIMIT_STEP) * LIMIT_STEP, LIMIT_MIN, ShotData.MAX_POWER)


func _gui_input(event: InputEvent) -> void:
	if not adjustable:
		return
	var button: InputEventMouseButton = event as InputEventMouseButton
	if button != null and button.button_index == MOUSE_BUTTON_LEFT:
		_dragging = button.pressed
		if button.pressed:
			_drag_to(button.position.x)
		accept_event()
		return
	var motion: InputEventMouseMotion = event as InputEventMouseMotion
	if motion != null and _dragging:
		_drag_to(motion.position.x)
		accept_event()


func _drag_to(local_x: float) -> void:
	var inner: float = float(int(size.x) - MARGIN * 2 - 2)
	var snapped: float = snap_limit(ratio_to_value((local_x - float(MARGIN + 1)) / inner))
	if not is_equal_approx(snapped, limit):
		limit = snapped
		limit_dragged.emit(snapped)


func _x_for(v: float, inner: int) -> int:
	return roundi(value_to_ratio(v) * float(inner))


func _draw() -> void:
	var span: int = int(size.x) - MARGIN * 2
	var top: int = int(size.y * 0.5) - int(float(TRACK_HEIGHT) * 0.5)
	var inner: int = span - 2
	var left: int = MARGIN + 1
	draw_rect(Rect2(MARGIN, top, span, TRACK_HEIGHT), TRACK_BORDER)
	draw_rect(Rect2(left, top + 1, inner, TRACK_HEIGHT - 2), TRACK_BG)

	# 上限まで(使える領域): 暗いオレンジ
	var limit_x: int = _x_for(limit, inner)
	if limit_x > 0:
		draw_rect(Rect2(left, top + 1, limit_x, TRACK_HEIGHT - 2), USABLE_BG)
	# 上限より上(使えない領域): 暗くして斜線
	if limit_x < inner:
		var x0: int = left + limit_x
		draw_rect(Rect2(x0, top + 1, inner - limit_x, TRACK_HEIGHT - 2), LOCKED_BG)
		for sx in range(x0 - TRACK_HEIGHT, left + inner, 4):
			for k in range(TRACK_HEIGHT - 2):
				var px: int = sx + k
				if px >= x0 and px < left + inner:
					draw_rect(Rect2(px, top + 1 + (TRACK_HEIGHT - 3 - k), 1, 1), LOCKED_STRIPE)

	# ゲージ: 上限までは通常の色(100%超はオレンジ)、上限を超えた分は暗い色
	var fill_x: int = _x_for(value, inner)
	var usable_x: int = mini(fill_x, limit_x)
	var normal_x: int = mini(usable_x, _x_for(1.0, inner))
	if normal_x > 0:
		draw_rect(Rect2(left, top + 1, normal_x, TRACK_HEIGHT - 2), FILL_COLOR)
	if usable_x > normal_x:
		draw_rect(Rect2(left + normal_x, top + 1, usable_x - normal_x, TRACK_HEIGHT - 2), FILL_OVER)
	if fill_x > usable_x:
		draw_rect(Rect2(left + usable_x, top + 1, fill_x - usable_x, TRACK_HEIGHT - 2), FILL_EXCESS)

	# 目盛り(0/50/100/150/200%)。100%は長くする。値が高いほど間隔が狭い
	for k in range(5):
		var tx: int = left + mini(_x_for(0.5 * float(k), inner), inner - 1)
		var tick_h: int = 7 if k == 2 else 4
		draw_rect(Rect2(tx, top + TRACK_HEIGHT + 1, 1, tick_h), TRACK_BORDER)

	# 上限の目印: 縦線と、上側の小さなつまみ(動かせるときは黄色で大きめ)
	if limit_x < inner:
		var lx: int = left + limit_x
		var mark: Color = LIMIT_MARK if adjustable else LIMIT_MARK_FIXED
		draw_rect(Rect2(lx, top - 1, 1, TRACK_HEIGHT + 2), mark)
		var grip: int = 3 if adjustable else 2
		draw_rect(Rect2(lx - grip, top - 2 - grip, grip * 2 + 1, grip + 1), mark)

	# つまみ(ゲージの現在位置。動いている間は大きく。上限を超えている間は暗い)
	var hx: int = left + fill_x
	var extra: int = 3 if charging else 0
	var handle: Color = FILL_COLOR if value <= limit + 0.0001 else FILL_EXCESS.lightened(0.25)
	draw_rect(Rect2(hx - 4, top - 4 - extra, 9, TRACK_HEIGHT + 8 + extra * 2), HANDLE_OUTLINE)
	draw_rect(Rect2(hx - 3, top - 3 - extra, 7, TRACK_HEIGHT + 6 + extra * 2), handle)
