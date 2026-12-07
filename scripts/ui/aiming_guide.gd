class_name AimingGuide
extends Node2D
## 照準線の表示。手球から打つ方向へ点線(手球が描くライン)を引く。
## アシストがオンのときは、さらに最初に当たる位置(ゴーストボール)と、
## 的球が進む向き・手球がそれる向き(分離角)を補助表示する。
## 台の線だけのとき(table_line_only。JUMP キュー、ユーザー指示)は、ゴーストボールと分離角を出さず、
## 手球が台の面に沿って進む線を、ほかの球を無視してクッションまで引く(跳び越える先を狙えるように)。
## 表示のみで、物理状態は読み取るだけ。table.tscn の子で、プレイフィールド原点に置く。

const LINE_COLOR: Color = Color(1.0, 0.92, 0.3, 0.6)
const LINE_COLOR_LOCKED: Color = Color(1.0, 0.92, 0.3, 1.0)
const TARGET_COLOR: Color = Color(0.3, 0.9, 0.45, 1.0)
const DEFLECT_COLOR: Color = Color(0.85, 0.85, 1.0, 0.8)
## 的球の進路・手球のそれ方の表示の長さ(px)。
const PATH_LENGTH: float = 26.0 * TableGeometry.WORLD_SCALE
var DASH: int = TableGeometry.px(2.0)
var GAP: int = TableGeometry.px(3.0)

var aim_direction: Vector2 = Vector2.RIGHT
var active: bool = false
var locked: bool = false
## ゴーストボールと分離角の表示。実戦ではオフ、初心者向けモードや説明用にオン。
var assist: bool = true
## 台の線だけを出す(JUMP キュー)。ほかの球で線を止めない。
var table_line_only: bool = false

var _drawn: bool = false

@onready var _physics: BilliardPhysicsWorld = $"../../PhysicsWorld"


func set_aim(direction: Vector2, is_active: bool, is_locked: bool, show_assist: bool,
		p_table_line_only: bool = false) -> void:
	aim_direction = direction
	active = is_active
	locked = is_locked
	assist = show_assist
	table_line_only = p_table_line_only


func _process(_delta: float) -> void:
	if active or _drawn:
		queue_redraw()


func _draw() -> void:
	_drawn = false
	if not active:
		return
	var cue: BallState = _physics.get_ball(0)
	if cue == null or cue.is_pocketed:
		return
	_drawn = true

	var no_balls: Array[BallState] = []
	var prediction: ShotPrediction = ShotPrediction.compute(cue.position, aim_direction,
			no_balls if table_line_only else _physics.balls, TableGeometry.PLAYFIELD_SIZE)
	var color: Color = LINE_COLOR_LOCKED if locked else LINE_COLOR
	var dir: Vector2 = aim_direction.normalized()
	var start: Vector2 = cue.position + dir * (cue.radius + 1.0)
	# 的球に密着しているときは接触位置が start より手前になる。逆向きの線を手球の上に描かない。
	if (prediction.end_position - start).dot(dir) > 0.0:
		_draw_dotted_line(start, prediction.end_position, color)
	if not assist or table_line_only:
		return
	PixelDraw.dotted_ring(self, Vector2i(prediction.end_position.round()), cue.radius, color)

	if prediction.hit_ball != null:
		var from: Vector2 = prediction.hit_ball.position
		_draw_dotted_line(from, from + prediction.target_direction * PATH_LENGTH, TARGET_COLOR)
		var end: Vector2 = prediction.end_position
		_draw_dotted_line(end, end + prediction.deflection * PATH_LENGTH, DEFLECT_COLOR)


func _draw_dotted_line(from: Vector2, to: Vector2, color: Color) -> void:
	var length: float = from.distance_to(to)
	if length < 1.0:
		return
	var dir: Vector2 = (to - from) / length
	var step: int = 0
	while float(step) < length:
		if step % (DASH + GAP) < DASH:
			var p: Vector2 = (from + dir * float(step)).round()
			draw_rect(Rect2(p.x, p.y, 1, 1), color)
		step += 1
