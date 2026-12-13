class_name BallRenderer
extends Node2D
## ボール1個を描画する(ball.tscn のルート)。
## 球面を1ピクセルずつサンプリングして描くので、ボールの向き(orientation)に応じて
## 数字・ストライプ・目印が実際の回転どおりに動く。
## 表示のみを担当し、物理状態は読み取るだけで変更しない。
## ノードの原点がボール中心。0=手球、1〜9=的球。
## 座標系: X=右, Y=上, Z=手前(見ている側)。ボール座標系は向きの逆回転で求める。

const WHITE: Color = Color("f4f4f4")
const SHADOW_COLOR: Color = Color(0.0, 0.0, 0.0, 0.35)
const NUMBER_COLOR: Color = Color("141414")
const MARK_COLOR: Color = Color("c84040")

## 9番のストライプの半幅(ボール座標系のYの範囲)。
const STRIPE_HALF_WIDTH: float = 0.45
## 数字の円板の大きさ(極からの角度のcos。0.81 ≒ 36°)。円板は±Z極の2か所。
const PATCH_COS: float = 0.81
## 数字の1ドットが球面上で占める大きさ。
const DIGIT_CELL: float = 0.15
## 手球の目印(±X/±Y/±Z極の小さな点)の大きさ。
const MARK_COS: float = 0.95
## 光の向き(左上手前)。
const LIGHT_DIR: Vector3 = Vector3(-0.45, 0.55, 0.7)

const BALL_COLORS: Dictionary = {
	1: Color("f2c500"),
	2: Color("1f4fd8"),
	3: Color("d62828"),
	4: Color("6a2c91"),
	5: Color("f77f00"),
	6: Color("1b8a3a"),
	7: Color("7b1e1e"),
	8: Color("1a1a1a"),
	9: Color("f2c500"),
}

## 3x5ドットの数字フォント。
const DIGITS: Dictionary = {
	1: [".#.", "##.", ".#.", ".#.", "###"],
	2: ["###", "..#", "###", "#..", "###"],
	3: ["###", "..#", "###", "..#", "###"],
	4: ["#.#", "#.#", "###", "..#", "..#"],
	5: ["###", "#..", "###", "..#", "###"],
	6: ["###", "#..", "###", "#.#", "###"],
	7: ["###", "..#", "..#", "..#", "..#"],
	8: ["###", "#.#", "###", "#.#", "###"],
	9: ["###", "#.#", "###", "..#", "###"],
}

@export var ball_id: int = 0:
	set(value):
		ball_id = value
		queue_redraw()

## 表示対象の物理状態。読み取り専用で、このクラスから変更しない。
var _state: BallState = null
## 最後に描いたときの向き。変化したときだけ再描画する。
var _drawn_orientation: Basis = Basis.IDENTITY
## 浮いている球(ジャンプ)の見せ方: 高さ1pxあたりの拡大(上から見て近く見える)と、影のずれ(光の向き、px/高さpx)。
const AIRBORNE_SCALE_PER_PX: float = 0.012 / TableGeometry.WORLD_SCALE
const AIRBORNE_SHADOW_SHIFT: Vector2 = Vector2(0.35, 0.55)
## 描いた影の高さ(px、整数。変わったら描き直す)。
var _drawn_height: int = 0
## ポケットに落ちる動き(PocketDrop)。
var _drop: PocketDrop.Tracker = PocketDrop.Tracker.new()


## 物理状態を関連付ける。以降、毎フレーム位置・向き・表示/非表示を追従する。
## 再生の速さを読む物理(読むだけ。無ければ等速)。
var playback: BilliardPhysicsWorld = null


func bind_state(state: BallState) -> void:
	_state = state
	ball_id = state.ball_id
	_sync_from_state()
	queue_redraw()


func _process(delta: float) -> void:
	# REFRAIN の SLOW・一時停止に合わせて、落ちる動きも遅く・止める
	_sync_from_state(delta if playback == null else playback.display_delta(delta))


func _sync_from_state(delta: float = 0.0) -> void:
	if _state == null:
		return
	# 落ちる途中は穴の奥へ寄りながら小さく暗くなる(PocketDrop)
	var drop: Dictionary = _drop.update(_state, delta)
	visible = drop["visible"]
	position = (drop["position"] as Vector2).round()
	var sink: float = drop["sink"]
	scale = Vector2.ONE * lerpf(1.0, PocketDrop.SINK_SCALE_2D, sink) * (1.0 + _state.height * AIRBORNE_SCALE_PER_PX)
	# 浮いている球はほかの球より上に描き、影を光の向きへずらす
	z_index = 1 if _state.height > 0.0 else 0
	var height_px: int = roundi(_state.height)
	if height_px != _drawn_height:
		_drawn_height = height_px
		queue_redraw()
	var brightness: float = lerpf(1.0, PocketDrop.SINK_BRIGHTNESS_2D, sink)
	modulate = Color(brightness, brightness, brightness, 1.0)
	var orientation: Basis = drop["orientation"]
	if not orientation.is_equal_approx(_drawn_orientation):
		_drawn_orientation = orientation
		queue_redraw()


func _draw() -> void:
	var r: int = int(TableGeometry.BALL_RADIUS)
	var shadow_offset: Vector2 = Vector2(TableGeometry.px(1.0), TableGeometry.px(2.0)) + AIRBORNE_SHADOW_SHIFT * float(_drawn_height)
	PixelDraw.fill_disc(self, Vector2i(shadow_offset.round()), r, SHADOW_COLOR)

	var edge: float = float(r) + 0.5
	var inverse: Basis = _drawn_orientation.transposed()
	var light: Vector3 = LIGHT_DIR.normalized()
	for iy in range(-r, r + 1):
		for ix in range(-r, r + 1):
			var nx: float = float(ix) / edge
			var ny: float = -float(iy) / edge
			var d2: float = nx * nx + ny * ny
			if d2 > 1.0:
				continue
			var normal: Vector3 = Vector3(nx, ny, sqrt(1.0 - d2))
			var color: Color = _surface_color(inverse * normal)
			draw_rect(Rect2(ix, iy, 1, 1), _shade(color, normal.dot(light)))


## ボール座標系の方向 local における表面の色。
func _surface_color(local: Vector3) -> Color:
	return surface_color(ball_id, local)


## 番号 id のボールの、ボール座標系の方向 local における表面の色。
## 3D表示(BallTexture3D)も同じ模様を使うため static にしている。
static func surface_color(id: int, local: Vector3) -> Color:
	if id == 0:
		var strongest: float = maxf(maxf(absf(local.x), absf(local.y)), absf(local.z))
		return MARK_COLOR if strongest > MARK_COS else WHITE

	var base: Color = BALL_COLORS.get(id, WHITE)
	if id == 9 and absf(local.y) > STRIPE_HALF_WIDTH:
		base = WHITE
	if absf(local.z) > PATCH_COS:
		var u: float = local.x if local.z > 0.0 else -local.x
		var col: int = floori(u / DIGIT_CELL + 1.5)
		var row: int = floori(2.5 - local.y / DIGIT_CELL)
		return NUMBER_COLOR if _is_digit_pixel(id, col, row) else WHITE
	return base


static func _is_digit_pixel(id: int, col: int, row: int) -> bool:
	if col < 0 or col > 2 or row < 0 or row > 4 or not DIGITS.has(id):
		return false
	var rows: Array = DIGITS[id]
	var line: String = rows[row]
	return line[col] == "#"


## 光の当たり具合 lambert で陰影をつける(3〜4段階に量子化してドット絵らしくする)。
func _shade(color: Color, lambert: float) -> Color:
	if lambert > 0.9:
		return color.lerp(Color.WHITE, 0.5)
	var factor: float = snappedf(0.6 + 0.4 * clampf(lambert, 0.0, 1.0), 0.1)
	return Color(color.r * factor, color.g * factor, color.b * factor, 1.0)
