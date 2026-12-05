extends Node2D
## ビリヤード台(レール・クロス・ポケット・目印)を描画する。
## 形状は TableGeometry を参照するだけで、物理状態は持たない。
## 子ノード Balls はプレイフィールド原点に配置し、ボールはその下に置く。

const RAIL_COLOR: Color = Color("3a2250")
const RAIL_DARK: Color = Color("1c0f2b")
const RAIL_LIGHT: Color = Color("5c3d82")
const CLOTH_COLOR: Color = Color("1f6b5a")
const CUSHION_COLOR: Color = Color("2b8f78")
const CUSHION_OUTLINE: Color = Color("0f3a30")
const MARK_COLOR: Color = Color("2c8a73")
const DIAMOND_COLOR: Color = Color("d8c8f0")
const POCKET_RIM: Color = Color("7a5ad0")
const POCKET_HOLE: Color = Color("150b2a")
const POCKET_DEEP: Color = Color("04020a")

@onready var _balls_layer: Node2D = $Balls
@onready var _target_indicator: TargetIndicator = $TargetIndicator
@onready var _aiming_guide: Node2D = $AimingGuide
@onready var _selection_tag: Node2D = $SelectionTag
@onready var _cue_in_hand: Node2D = $CueBallInHand
@onready var _refrain_trails: Node2D = $RefrainTrails


func _ready() -> void:
	_balls_layer.position = TableGeometry.get_playfield_origin()
	_target_indicator.position = TableGeometry.get_playfield_origin()
	_aiming_guide.position = TableGeometry.get_playfield_origin()
	_selection_tag.position = TableGeometry.get_playfield_origin()
	_cue_in_hand.position = TableGeometry.get_playfield_origin()
	_refrain_trails.position = TableGeometry.get_playfield_origin()


func _draw() -> void:
	var rail: int = int(TableGeometry.RAIL_WIDTH)
	var field: Vector2i = Vector2i(TableGeometry.PLAYFIELD_SIZE)
	var outer: Vector2i = Vector2i(TableGeometry.get_outer_size())
	var origin: Vector2 = TableGeometry.get_playfield_origin()

	# レール(外枠・本体・ハイライト)
	draw_rect(Rect2(0, 0, outer.x, outer.y), RAIL_DARK)
	draw_rect(Rect2(1, 1, outer.x - 2, outer.y - 2), RAIL_COLOR)
	draw_rect(Rect2(1, 1, outer.x - 2, 1), RAIL_LIGHT)
	draw_rect(Rect2(1, 1, 1, outer.y - 2), RAIL_LIGHT)

	# クロス面
	draw_rect(Rect2(rail, rail, field.x, field.y), CLOTH_COLOR)

	# ポケットの穴(口の線から奥側。コーナーでは、口の線と角の間の三角形も穴になる)
	_draw_pockets(origin)

	_draw_diamonds(rail, field)
	_draw_spots(origin, field)
	_draw_cushions(origin)


func _draw_diamonds(rail: int, field: Vector2i) -> void:
	var d: int = TableGeometry.px(2.0)
	var half: int = d / 2
	var mid: int = int(float(rail) / 2.0) - half
	for k in [1, 2, 3, 5, 6, 7]:
		var x: int = rail + int(float(field.x) * float(k) / 8.0) - half
		draw_rect(Rect2(x, mid, d, d), DIAMOND_COLOR)
		draw_rect(Rect2(x, rail + field.y + mid, d, d), DIAMOND_COLOR)
	for k in [1, 2, 3]:
		var y: int = rail + int(float(field.y) * float(k) / 4.0) - half
		draw_rect(Rect2(mid, y, d, d), DIAMOND_COLOR)
		draw_rect(Rect2(rail + field.x + mid, y, d, d), DIAMOND_COLOR)


func _draw_spots(origin: Vector2, field: Vector2i) -> void:
	# ヘッドストリング(点線)
	var head: Vector2i = Vector2i((TableGeometry.get_head_spot() + origin).round())
	var pitch: int = TableGeometry.px(4.0)
	var dash: int = TableGeometry.px(2.0)
	for y in range(pitch, field.y - pitch + 1, pitch):
		draw_rect(Rect2(head.x, int(origin.y) + y, 1, dash), MARK_COLOR)
	# ヘッドスポットとフットスポット
	var foot: Vector2i = Vector2i((TableGeometry.get_foot_spot() + origin).round())
	var spot: int = TableGeometry.px(1.0)
	draw_rect(Rect2(head.x - spot, head.y - spot, spot * 2 + 1, spot * 2 + 1), MARK_COLOR)
	draw_rect(Rect2(foot.x - spot, foot.y - spot, spot * 2 + 1, spot * 2 + 1), MARK_COLOR)


## ポケットの穴を描く。口の線から奥へ、ジョーの面に挟まれた領域(縁・穴・最深部の3段)。
func _draw_pockets(origin: Vector2) -> void:
	for pocket in RailGeometry.build_pockets():
		var polygon: PackedVector2Array = _shifted(pocket.hole_polygon, origin)
		_fill_offset(polygon, 1.5 * TableGeometry.WORLD_SCALE, POCKET_RIM)
		PixelDraw.fill_polygon(self, polygon, POCKET_HOLE)
		_fill_offset(polygon, -2.5 * TableGeometry.WORLD_SCALE, POCKET_DEEP)


func _fill_offset(polygon: PackedVector2Array, delta: float, color: Color) -> void:
	for shape in Geometry2D.offset_polygon(polygon, delta):
		PixelDraw.fill_polygon(self, shape, color)


func _shifted(polygon: PackedVector2Array, offset: Vector2) -> PackedVector2Array:
	var result: PackedVector2Array = PackedVector2Array()
	for point in polygon:
		result.append(point + offset)
	return result


## クッションとツノ(ジョー)を描く。物理と同じ RailGeometry の形を使うので、見た目と当たり判定が一致する。
func _draw_cushions(origin: Vector2) -> void:
	var capsules: Array[RailCapsule] = RailGeometry.build_capsules()
	for capsule in capsules:
		PixelDraw.fill_capsule(self, capsule.a + origin, capsule.b + origin, capsule.radius + 1.0, CUSHION_OUTLINE)
	for capsule in capsules:
		PixelDraw.fill_capsule(self, capsule.a + origin, capsule.b + origin, capsule.radius, CUSHION_COLOR)
