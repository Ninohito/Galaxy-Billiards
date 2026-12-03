class_name RailGeometry
extends RefCounted
## クッションとツノ(ジョー)の形を、カプセルの集まりとして作る(データのみ)。
## 物理(CushionCollision)と描画(table_renderer)が同じ形を共有する。
##
## ナックル(クッション先端)は、クッション面とジョー面の角(頂点)を、半径 JAW_RADIUS の円で丸めたもの。
## 面を表すカプセルの軸は、面から外側へ JAW_RADIUS だけずらした線上にあり、
## ボール中心がクッション面から半径以内に入ったときに接触する。


static func build_capsules() -> Array[RailCapsule]:
	var capsules: Array[RailCapsule] = []
	var w: float = TableGeometry.PLAYFIELD_SIZE.x
	var h: float = TableGeometry.PLAYFIELD_SIZE.y
	var a: float = TableGeometry.CORNER_MOUTH_OFFSET
	var s: float = TableGeometry.SIDE_MOUTH_HALF
	var cb: float = TableGeometry.CORNER_JAW_INTERIOR_ANGLE
	var sb: float = TableGeometry.SIDE_JAW_INTERIOR_ANGLE
	var up: Vector2 = Vector2(0.0, -1.0)
	var down: Vector2 = Vector2(0.0, 1.0)
	var left: Vector2 = Vector2(-1.0, 0.0)
	var right: Vector2 = Vector2(1.0, 0.0)

	# 各ポケットのナックル中心(ジョーのカプセルも capsules に追加される)
	var tl_top: Vector2 = _knuckle(Vector2(a, 0.0), right, up, cb, capsules)
	var tl_left: Vector2 = _knuckle(Vector2(0.0, a), down, left, cb, capsules)
	var tr_top: Vector2 = _knuckle(Vector2(w - a, 0.0), left, up, cb, capsules)
	var tr_right: Vector2 = _knuckle(Vector2(w, a), down, right, cb, capsules)
	var bl_bottom: Vector2 = _knuckle(Vector2(a, h), right, down, cb, capsules)
	var bl_left: Vector2 = _knuckle(Vector2(0.0, h - a), up, left, cb, capsules)
	var br_bottom: Vector2 = _knuckle(Vector2(w - a, h), left, down, cb, capsules)
	var br_right: Vector2 = _knuckle(Vector2(w, h - a), up, right, cb, capsules)
	var tm_left: Vector2 = _knuckle(Vector2(w * 0.5 - s, 0.0), left, up, sb, capsules)
	var tm_right: Vector2 = _knuckle(Vector2(w * 0.5 + s, 0.0), right, up, sb, capsules)
	var bm_left: Vector2 = _knuckle(Vector2(w * 0.5 - s, h), left, down, sb, capsules)
	var bm_right: Vector2 = _knuckle(Vector2(w * 0.5 + s, h), right, down, sb, capsules)

	# クッション面(ナックル中心どうしを結ぶ)
	var k: float = TableGeometry.JAW_RADIUS
	capsules.append(RailCapsule.new(tl_top, tm_left, k))
	capsules.append(RailCapsule.new(tm_right, tr_top, k))
	capsules.append(RailCapsule.new(bl_bottom, bm_left, k))
	capsules.append(RailCapsule.new(bm_right, br_bottom, k))
	capsules.append(RailCapsule.new(tl_left, bl_left, k))
	capsules.append(RailCapsule.new(tr_right, br_right, k))
	return capsules


## ナックル1つ分を作る。戻り値はナックル(丸め円)の中心。
## vertex: クッション面とジョー面の角(丸める前の頂点)
## face_dir: 頂点からクッション面に沿って、ポケットと反対側へ向かう単位ベクトル
## outward: 台の外側(レール側)を向く単位ベクトル
## interior: クッション面とジョー面がなす内角(固体側、ラジアン)
static func _knuckle(
		vertex: Vector2,
		face_dir: Vector2,
		outward: Vector2,
		interior: float,
		out: Array[RailCapsule]) -> Vector2:
	var k: float = TableGeometry.JAW_RADIUS
	var jaw_dir: Vector2 = face_dir * cos(interior) + outward * sin(interior)
	var bisector: Vector2 = (face_dir + jaw_dir).normalized()
	var center: Vector2 = vertex + bisector * (k / sin(interior * 0.5))
	out.append(RailCapsule.new(center, center + jaw_dir * TableGeometry.JAW_LENGTH, k))
	return center


## ポケット6つ分の形を作る。順序: 左上・上中央・右上・左下・下中央・右下。
static func build_pockets() -> Array[PocketShape]:
	var pockets: Array[PocketShape] = []
	var w: float = TableGeometry.PLAYFIELD_SIZE.x
	var h: float = TableGeometry.PLAYFIELD_SIZE.y
	var a: float = TableGeometry.CORNER_MOUTH_OFFSET
	var s: float = TableGeometry.SIDE_MOUTH_HALF
	var cb: float = TableGeometry.CORNER_JAW_INTERIOR_ANGLE
	var sb: float = TableGeometry.SIDE_JAW_INTERIOR_ANGLE
	var up: Vector2 = Vector2(0.0, -1.0)
	var down: Vector2 = Vector2(0.0, 1.0)
	var left: Vector2 = Vector2(-1.0, 0.0)
	var right: Vector2 = Vector2(1.0, 0.0)
	pockets.append(_pocket(Vector2(a, 0.0), right, up, Vector2(0.0, a), down, left, cb))
	pockets.append(_pocket(Vector2(w * 0.5 - s, 0.0), left, up, Vector2(w * 0.5 + s, 0.0), right, up, sb))
	pockets.append(_pocket(Vector2(w - a, 0.0), left, up, Vector2(w, a), down, right, cb))
	pockets.append(_pocket(Vector2(0.0, h - a), up, left, Vector2(a, h), right, down, cb))
	pockets.append(_pocket(Vector2(w * 0.5 - s, h), left, down, Vector2(w * 0.5 + s, h), right, down, sb))
	pockets.append(_pocket(Vector2(w, h - a), up, right, Vector2(w - a, h), left, down, cb))
	return pockets


## ポケット1つ分。va / vb は口の両端のナックル頂点、fa / fb は各頂点からクッション面に沿って
## ポケットと反対側へ向かう向き、oa / ob は台の外向き、interior はクッション面とジョー面の内角。
static func _pocket(
		va: Vector2, fa: Vector2, oa: Vector2,
		vb: Vector2, fb: Vector2, ob: Vector2,
		interior: float) -> PocketShape:
	var jaw_a: Vector2 = fa * cos(interior) + oa * sin(interior)
	var jaw_b: Vector2 = fb * cos(interior) + ob * sin(interior)
	var ea: Vector2 = va + jaw_a * TableGeometry.JAW_LENGTH
	var eb: Vector2 = vb + jaw_b * TableGeometry.JAW_LENGTH
	var outward: Vector2 = (oa + ob).normalized()
	var control: Vector2 = (ea + eb) * 0.5 + outward * (TableGeometry.POCKET_BACK_BULGE * 2.0)

	# 穴の輪郭: 口の線 → 片側のジョー面 → 奥の丸み(2次ベジェ) → 反対側のジョー面
	var polygon: PackedVector2Array = PackedVector2Array([va, ea])
	for i in range(1, 6):
		var t: float = float(i) / 6.0
		polygon.append(ea * ((1.0 - t) * (1.0 - t)) + control * (2.0 * (1.0 - t) * t) + eb * (t * t))
	polygon.append(eb)
	polygon.append(vb)
	return PocketShape.new((va + vb) * 0.5, outward, polygon)
