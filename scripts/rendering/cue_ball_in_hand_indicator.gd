class_name CueBallInHandIndicator
extends Node2D
## 手球を動かせる状態(ボールインハンド)の表示。手球の周りに黄緑のリング(的球のリングと同じ雰囲気)と、
## 外へ広がる波紋を描く。持ち上げている間は波紋を止めてリングを明るくする。
## 置ける範囲(ブレイクのヘッドストリングより手前)は特に強調しない(台の見た目はそのまま)。
## 状態は GameManager を読むだけで、物理・ルールは変更しない。3D(TableView3D)も同じ色・動きを使う。

const RING_COLOR: Color = Color(0.7, 1.0, 0.25, 0.9)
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
## AI 対戦で CPU の番(CPU が手球を置く)なら出さない(読むだけ。台だけのシーンでは無い)。
@onready var _match: MatchManager = get_node_or_null("../../MatchManager") as MatchManager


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
			and not _physics.is_any_moving() and (_match == null or not _match.is_ai_turn()))


func _draw() -> void:
	if not _is_shown():
		return
	var cue: BallState = _physics.get_ball(0)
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
