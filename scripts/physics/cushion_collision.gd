class_name CushionCollision
extends RefCounted
## クッション・ツノ(ジョー)との衝突。レールの形(RailCapsule)に対して、接触面の法線方向に
## 反射し、反発係数でエネルギーを失う。ナックルの丸みやジョーの傾きに応じて、反射の向きが変わる。
## 縦回転(BallState.spin)は、クッションに向かう成分だけ CUSHION_SPIN_RETAIN 倍に減らし、沿う成分はそのまま残す
## (クッションの当たる高さは中心より少し上なので、押し球の回転は弱まりつつ残る)。暫定の簡易モデル。

## 反発係数。暫定値。
const RESTITUTION: float = 0.8
## クッションに当たったとき、回転のうちクッションに向かう成分を残す割合。暫定値。
const CUSHION_SPIN_RETAIN: float = 0.5


## レールに触れていれば位置を補正して速度を反射する。接触があったら true。
static func resolve(state: BallState, capsules: Array[RailCapsule], field_size: Vector2) -> bool:
	# クッション面から半径以上離れていれば、どのカプセルにも触れない(ほとんどのボールはここで終わる)
	var r: float = state.radius
	var p: Vector2 = state.position
	if p.x >= r and p.x <= field_size.x - r and p.y >= r and p.y <= field_size.y - r:
		return false
	var hit: bool = false
	for capsule in capsules:
		if _resolve_capsule(state, capsule):
			hit = true
	return hit


static func _resolve_capsule(state: BallState, capsule: RailCapsule) -> bool:
	var closest: Vector2 = _closest_point(capsule.a, capsule.b, state.position)
	var delta: Vector2 = state.position - closest
	var min_dist: float = state.radius + capsule.radius
	var dist_sq: float = delta.length_squared()
	if dist_sq >= min_dist * min_dist:
		return false

	var normal: Vector2 = Vector2.DOWN
	var dist: float = sqrt(dist_sq)
	if dist > 0.0001:
		normal = delta / dist
	else:
		var from_mid: Vector2 = state.position - (capsule.a + capsule.b) * 0.5
		if from_mid.length_squared() > 0.0001:
			normal = from_mid.normalized()

	state.position = closest + normal * min_dist
	var approach: float = state.velocity.dot(normal)
	if approach < 0.0:
		state.velocity -= normal * ((1.0 + RESTITUTION) * approach)
		var spin_in: float = state.spin.dot(normal)
		state.spin -= normal * (spin_in * (1.0 - CUSHION_SPIN_RETAIN))
	return true


static func _closest_point(a: Vector2, b: Vector2, p: Vector2) -> Vector2:
	var ab: Vector2 = b - a
	var len_sq: float = ab.length_squared()
	if len_sq <= 0.0:
		return a
	var t: float = clampf((p - a).dot(ab) / len_sq, 0.0, 1.0)
	return a + ab * t
