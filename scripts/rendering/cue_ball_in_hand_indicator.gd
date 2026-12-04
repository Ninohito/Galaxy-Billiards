class_name CueBallInHandIndicator
extends Node2D
## 手球を動かせる状態(ボールインハンド)の表示。手球の周りに黄緑のリング(的球のリングと同じ雰囲気)と、
## 外へ広がる波紋を描く。持ち上げている間は波紋を止めてリングを明るくする。
## ブレイク(ヘッドストリングより手前に限る)では、置ける範囲を薄く塗り、ヘッドストリングに線を引く。
## 状態は GameManager を読むだけで、物理・ルールは変更しない。3D(TableView3D)も同じ色・動きを使う。

const RING_COLOR: Color = Color(0.7, 1.0, 0.25, 0.9)
const AREA_COLOR: Color = Color(0.7, 1.0, 0.25, 0.14)
## 3D画面の置ける範囲の色(クロスの上なので少し濃く)。
const AREA_COLOR_3D: Color = Color(0.7, 1.0, 0.25, 0.2)
const LINE_COLOR: Color = Color(0.7, 1.0, 0.25, 0.55)
## リングの半径(球の半径の倍率)。持ち上げている間も同じ。
const RING_RADIUS_SCALE: float = 1.3
## 波紋: この周期(秒)で、RING_RADIUS_SCALE から RIPPLE_MAX_SCALE まで広がりながら消える。
const RIPPLE_PERIOD: float = 1.4
const RIPPLE_MAX_SCALE: float = 1.9
## 持ち上げていないときのリングの不透明度の倍率(持ち上げている間は 1)。
const IDLE_RING_ALPHA: float = 0.75

var _time: float = 0.0

@onready var _game: GameManager = $"../../GameManager"
@onready var _physics: BilliardPhysicsWorld = $"../../PhysicsWorld"


## 波紋の大きさ(球の半径の倍率)と不透明度の倍率。t: 経過時間(秒)。
static func pulse(t: float) -> Vector2:
	var u: float = fposmod(t, RIPPLE_PERIOD) / RIPPLE_PERIOD
	var eased: float = 1.0 - pow(1.0 - u, 1.5)
	var fade_in: float = clampf(u / 0.15, 0.0, 1.0)
	return Vector2(lerpf(RING_RADIUS_SCALE, RIPPLE_MAX_SCALE, eased), fade_in * pow(1.0 - u, 1.4))


func _process(delta: float) -> void:
	if _is_shown():
		_time = 0.0 if _game.cue_ball_held else _time + delta
	else:
		_time = 0.0
	queue_redraw()


func _is_shown() -> bool:
	var cue: BallState = _physics.get_ball(0)
	return (_game.ball_in_hand and cue != null and not cue.is_pocketed
			and not _physics.is_any_moving())


func _draw() -> void:
	if not _is_shown():
		return
	var cue: BallState = _physics.get_ball(0)
	# 3Dのマップ表示の中(台が MapViewport にある)では、範囲の塗りは出さない(補色で画面全体が濁るため)
	var in_map: bool = get_viewport() != get_tree().root
	if _game.ball_in_hand_behind_head_string and not in_map:
		var head_x: float = GameManager.head_string_x()
		var size: Vector2 = TableGeometry.PLAYFIELD_SIZE
		draw_rect(Rect2(0.0, 0.0, head_x, size.y), AREA_COLOR)
		draw_rect(Rect2(roundf(head_x), 0.0, 1.0, size.y), LINE_COLOR)
	var center: Vector2 = cue.position.round()
	var held: bool = _game.cue_ball_held
	var ring: Color = RING_COLOR
	ring.a *= 1.0 if held else IDLE_RING_ALPHA
	draw_arc(center, cue.radius * RING_RADIUS_SCALE, 0.0, TAU, 36, ring, 1.0, false)
	if not held:
		var p: Vector2 = pulse(_time)
		var ripple: Color = RING_COLOR
		ripple.a *= p.y
		if ripple.a > 0.01:
			draw_arc(center, cue.radius * p.x, 0.0, TAU, 36, ripple, 1.0, false)
