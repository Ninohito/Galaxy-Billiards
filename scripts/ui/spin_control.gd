class_name SpinControl
extends Control
## SPIN(撞点)コントローラー(Milestone 3a の簡易入力)。手球を正面から見た円で、
## クリック/ドラッグで撞点を指定し、右クリックで中心に戻す。
## 値は -1.0〜1.0(円の外には出ない)。x: 左(-)〜右(+)、y: 下(-、引き球)〜上(+、押し球)。
## Milestone 3b で擬似3Dの撞点指定画面を作る。値の受け渡し(spin_changed)はそのまま使う。

signal spin_changed(spin_x: float, spin_y: float)

const BALL_COLOR: Color = Color("f4f4f4")
const OUTLINE_COLOR: Color = Color("141414")
const CROSS_COLOR: Color = Color("a8a8c0")
const MARK_FILL: Color = Color(1.0, 0.92, 0.3, 1.0)

var spin_x: float = 0.0
var spin_y: float = 0.0
## false の間はクリック・ドラッグ・リセットを受け付けない(ストローク中など)。
var input_enabled: bool = true:
	set(value):
		input_enabled = value
		if not input_enabled:
			_dragging = false

var _dragging: bool = false


## 外部(後の3D画面など)から撞点を設定する。
func set_spin(x: float, y: float) -> void:
	var v: Vector2 = Vector2(x, y)
	if v.length() > 1.0:
		v = v.normalized()
	if is_equal_approx(v.x, spin_x) and is_equal_approx(v.y, spin_y):
		return
	spin_x = v.x
	spin_y = v.y
	queue_redraw()
	spin_changed.emit(spin_x, spin_y)


func _gui_input(event: InputEvent) -> void:
	if not input_enabled:
		return
	var button: InputEventMouseButton = event as InputEventMouseButton
	if button != null:
		if button.button_index == MOUSE_BUTTON_LEFT:
			_dragging = button.pressed
			if button.pressed:
				_set_from_position(button.position)
			accept_event()
		elif button.button_index == MOUSE_BUTTON_RIGHT and button.pressed:
			set_spin(0.0, 0.0)
			accept_event()
		return
	var motion: InputEventMouseMotion = event as InputEventMouseMotion
	if motion != null and _dragging:
		_set_from_position(motion.position)
		accept_event()


func _set_from_position(pos: Vector2) -> void:
	var center: Vector2 = size * 0.5
	var radius: float = _ball_radius()
	var offset: Vector2 = (pos - center) / radius
	set_spin(offset.x, -offset.y)


func _ball_radius() -> float:
	return minf(size.x, size.y) * 0.5 - 3.0


func _draw() -> void:
	var c: Vector2i = Vector2i(size / 2.0)
	var r: int = int(_ball_radius())
	PixelDraw.fill_disc(self, c, r + 1, OUTLINE_COLOR)
	PixelDraw.fill_disc(self, c, r, BALL_COLOR)
	draw_rect(Rect2(c.x - r + 3, c.y, (r - 3) * 2 + 1, 1), CROSS_COLOR)
	draw_rect(Rect2(c.x, c.y - r + 3, 1, (r - 3) * 2 + 1), CROSS_COLOR)
	# 撞点の目印(黒縁の黄色い点)
	var m: Vector2i = c + Vector2i(roundi(spin_x * float(r)), roundi(-spin_y * float(r)))
	draw_rect(Rect2(m.x - 3, m.y - 3, 7, 7), OUTLINE_COLOR)
	draw_rect(Rect2(m.x - 2, m.y - 2, 5, 5), MARK_FILL)
