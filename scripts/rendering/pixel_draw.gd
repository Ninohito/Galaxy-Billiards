class_name PixelDraw
extends RefCounted
## ドット絵用の描画ヘルパー。描画のみを行い、状態は持たない。
## canvas に渡すノードの _draw() 内から呼ぶこと。


## 半径 radius の円で、中心から dy 行ずれた位置の半幅(ピクセル数)。範囲外は -1。
static func half_width(radius: int, dy: int) -> int:
	var r: float = float(radius) + 0.5
	var v: float = r * r - float(dy * dy)
	if v < 0.0:
		return -1
	return int(floor(sqrt(v)))


## ピクセル単位の塗りつぶし円を描く。
static func fill_disc(canvas: CanvasItem, center: Vector2i, radius: int, color: Color) -> void:
	for dy in range(-radius, radius + 1):
		var dx: int = half_width(radius, dy)
		if dx < 0:
			continue
		canvas.draw_rect(Rect2(center.x - dx, center.y + dy, dx * 2 + 1, 1), color)


## 点線の輪を描く(選択表示用)。
static func dotted_ring(canvas: CanvasItem, center: Vector2i, radius: float, color: Color) -> void:
	var ext: int = ceili(radius) + 1
	for y in range(-ext, ext + 1):
		for x in range(-ext, ext + 1):
			if (x + y) % 2 != 0:
				continue
			var d: float = sqrt(float(x * x + y * y))
			if absf(d - radius) <= 0.6:
				canvas.draw_rect(Rect2(center.x + x, center.y + y, 1, 1), color)


## 1px幅の明瞭なドット円輪郭を描く(正式ターゲットの白い円など)。
static func circle_outline(canvas: CanvasItem, center: Vector2i, radius: int, color: Color) -> void:
	if radius <= 0:
		return
	var x: int = radius
	var y: int = 0
	var err: int = 1 - radius
	while x >= y:
		_plot_octants(canvas, center, x, y, color)
		y += 1
		if err < 0:
			err += 2 * y + 1
		else:
			x -= 1
			err += 2 * (y - x) + 1


static func _plot_octants(canvas: CanvasItem, c: Vector2i, x: int, y: int, color: Color) -> void:
	canvas.draw_rect(Rect2(c.x + x, c.y + y, 1, 1), color)
	canvas.draw_rect(Rect2(c.x - x, c.y + y, 1, 1), color)
	canvas.draw_rect(Rect2(c.x + x, c.y - y, 1, 1), color)
	canvas.draw_rect(Rect2(c.x - x, c.y - y, 1, 1), color)
	if x != y:
		canvas.draw_rect(Rect2(c.x + y, c.y + x, 1, 1), color)
		canvas.draw_rect(Rect2(c.x - y, c.y + x, 1, 1), color)
		canvas.draw_rect(Rect2(c.x + y, c.y - x, 1, 1), color)
		canvas.draw_rect(Rect2(c.x - y, c.y - x, 1, 1), color)


## 周期的に拡大しながら透明になって消えるパルスリングを描く。
## 休止区間では何も描かず、完全に消えてから次の小さな円が現れる。
static func draw_pulse_ring(
		canvas: CanvasItem,
		center: Vector2,
		min_radius: float,
		max_radius: float,
		cycle_time: float,
		pulse_duration: float,
		pause_duration: float,
		base_color: Color,
		line_width: float = 1.0) -> void:
	var period: float = pulse_duration + pause_duration
	if period <= 0.0 or pulse_duration <= 0.0:
		return
	var t_in_cycle: float = fposmod(cycle_time, period)
	if t_in_cycle >= pulse_duration:
		return
	var u: float = clampf(t_in_cycle / pulse_duration, 0.0, 1.0)
	var eased_r: float = 1.0 - pow(1.0 - u, 1.5)
	var radius: float = lerpf(min_radius, max_radius, eased_r)
	# 急な点滅を避けるため短く立ち上げてから緩やかに消失させる
	var fade_in: float = clampf(u / 0.18, 0.0, 1.0)
	var fade_out: float = pow(1.0 - u, 1.4)
	var alpha: float = base_color.a * fade_in * fade_out
	if alpha <= 0.01:
		return
	var col: Color = Color(base_color.r, base_color.g, base_color.b, alpha)
	canvas.draw_arc(center, radius, 0.0, TAU, 36, col, line_width, false)


## カプセル(線分 a-b を半径 radius だけ太らせた形)を塗りつぶす。
static func fill_capsule(canvas: CanvasItem, a: Vector2, b: Vector2, radius: float, color: Color) -> void:
	var min_x: int = floori(minf(a.x, b.x) - radius)
	var max_x: int = ceili(maxf(a.x, b.x) + radius)
	var min_y: int = floori(minf(a.y, b.y) - radius)
	var max_y: int = ceili(maxf(a.y, b.y) + radius)
	var ab: Vector2 = b - a
	var len_sq: float = ab.length_squared()
	var r_sq: float = radius * radius
	for y in range(min_y, max_y + 1):
		var run_start: int = 0
		var in_run: bool = false
		for x in range(min_x, max_x + 2):
			var inside: bool = false
			if x <= max_x:
				var pos: Vector2 = Vector2(float(x) + 0.5, float(y) + 0.5)
				var t: float = 0.0
				if len_sq > 0.0:
					t = clampf((pos - a).dot(ab) / len_sq, 0.0, 1.0)
				inside = pos.distance_squared_to(a + ab * t) <= r_sq
			if inside and not in_run:
				run_start = x
				in_run = true
			elif not inside and in_run:
				canvas.draw_rect(Rect2(run_start, y, x - run_start, 1), color)
				in_run = false


## 多角形(画面座標)をピクセル単位で塗りつぶす。
static func fill_polygon(canvas: CanvasItem, polygon: PackedVector2Array, color: Color) -> void:
	if polygon.size() < 3:
		return
	var min_x: int = floori(polygon[0].x)
	var max_x: int = ceili(polygon[0].x)
	var min_y: int = floori(polygon[0].y)
	var max_y: int = ceili(polygon[0].y)
	for point in polygon:
		min_x = mini(min_x, floori(point.x))
		max_x = maxi(max_x, ceili(point.x))
		min_y = mini(min_y, floori(point.y))
		max_y = maxi(max_y, ceili(point.y))
	for y in range(min_y, max_y + 1):
		var run_start: int = 0
		var in_run: bool = false
		for x in range(min_x, max_x + 2):
			var inside: bool = false
			if x <= max_x:
				inside = Geometry2D.is_point_in_polygon(Vector2(float(x) + 0.5, float(y) + 0.5), polygon)
			if inside and not in_run:
				run_start = x
				in_run = true
			elif not inside and in_run:
				canvas.draw_rect(Rect2(run_start, y, x - run_start, 1), color)
				in_run = false
