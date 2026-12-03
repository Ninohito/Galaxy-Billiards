class_name PowerControl
extends Control
## POWER ゲージの表示(入力は受け付けない)。0〜200% を横棒で表し、100% の位置に目印をつける。
## 100% を超える部分は強打の領域として色を変える。動きそのものは PowerGauge が担当する。

const TRACK_BORDER: Color = Color(0.3, 0.9, 0.45, 1.0)
const TRACK_BG: Color = Color(0.02, 0.1, 0.05, 1.0)
const FILL_COLOR: Color = Color(1.0, 0.92, 0.3, 1.0)
const FILL_OVER: Color = Color(1.0, 0.5, 0.2, 1.0)
const HANDLE_OUTLINE: Color = Color(0.02, 0.1, 0.05, 1.0)
const MARGIN: int = 4
const TRACK_HEIGHT: int = 8

## 表示する値(0.0〜ShotData.MAX_POWER)。
var value: float = 0.0:
	set(v):
		var clamped: float = clampf(v, 0.0, ShotData.MAX_POWER)
		if is_equal_approx(clamped, value):
			return
		value = clamped
		queue_redraw()

## ゲージが動いている間 true(つまみを強調する)。
var charging: bool = false:
	set(v):
		if v == charging:
			return
		charging = v
		queue_redraw()


func _draw() -> void:
	var span: int = int(size.x) - MARGIN * 2
	var top: int = int(size.y * 0.5) - int(float(TRACK_HEIGHT) * 0.5)
	draw_rect(Rect2(MARGIN, top, span, TRACK_HEIGHT), TRACK_BORDER)
	draw_rect(Rect2(MARGIN + 1, top + 1, span - 2, TRACK_HEIGHT - 2), TRACK_BG)

	var inner: int = span - 2
	var ratio: float = value / ShotData.MAX_POWER
	var fill_w: int = roundi(ratio * float(inner))
	var normal_w: int = mini(fill_w, roundi(float(inner) / ShotData.MAX_POWER))  # 100%までの幅
	if normal_w > 0:
		draw_rect(Rect2(MARGIN + 1, top + 1, normal_w, TRACK_HEIGHT - 2), FILL_COLOR)
	if fill_w > normal_w:
		draw_rect(Rect2(MARGIN + 1 + normal_w, top + 1, fill_w - normal_w, TRACK_HEIGHT - 2), FILL_OVER)

	# 目盛り(0/50/100/150/200%)。100%は長くする。
	for k in range(5):
		var tx: int = MARGIN + roundi(float(span - 1) * float(k) / 4.0)
		var tick_h: int = 5 if k == 2 else 3
		draw_rect(Rect2(tx, top + TRACK_HEIGHT + 1, 1, tick_h), TRACK_BORDER)

	# つまみ(動いている間は大きく)
	var hx: int = MARGIN + 1 + fill_w
	var extra: int = 2 if charging else 0
	draw_rect(Rect2(hx - 3, top - 3 - extra, 7, TRACK_HEIGHT + 6 + extra * 2), HANDLE_OUTLINE)
	draw_rect(Rect2(hx - 2, top - 2 - extra, 5, TRACK_HEIGHT + 4 + extra * 2), FILL_COLOR)
