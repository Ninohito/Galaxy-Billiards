class_name BallCollision
extends RefCounted
## ボール同士の衝突(質量を考慮した単純な弾性衝突)。球どうしの摩擦は無視するので、回転(spin)は
## 衝突で変わらずそれぞれの球に残る(手球の押し・引きは、衝突後に滑り摩擦で効いてくる)。スローは扱わない。

## 反発係数。暫定値。
const RESTITUTION: float = 0.95


## 同時の衝突をまとめて解くときの、反復の最大回数と収束の目安(px/s)。
const GROUP_MAX_ITERATIONS: int = 64
const GROUP_TOLERANCE: float = 0.001 * TableGeometry.WORLD_SCALE


## 2球が重なっていれば、重なりを補正して速度を更新する。衝突があれば true。
static func resolve(a: BallState, b: BallState) -> bool:
	var normal: Vector2 = separate(a, b)
	if normal == Vector2.ZERO:
		return false
	var inv_a: float = 1.0 / a.mass
	var inv_b: float = 1.0 / b.mass
	var inv_sum: float = inv_a + inv_b
	# 法線方向の速度更新(近づいている場合のみ)
	var approach: float = (a.velocity - b.velocity).dot(normal)
	if approach <= 0.0:
		return true
	var impulse: float = (1.0 + RESTITUTION) * approach / inv_sum
	a.velocity -= normal * impulse * inv_a
	b.velocity += normal * impulse * inv_b
	return true


## 重なっていれば、重なりを質量の逆数に応じて分配して押し離し、法線(a→b)を返す。重なっていなければ ZERO。
static func separate(a: BallState, b: BallState) -> Vector2:
	var normal: Vector2 = contact_normal(a, b)
	if normal == Vector2.ZERO:
		return normal
	var inv_a: float = 1.0 / a.mass
	var inv_b: float = 1.0 / b.mass
	var inv_sum: float = inv_a + inv_b
	var overlap: float = a.radius + b.radius - a.position.distance_to(b.position)
	a.position -= normal * overlap * (inv_a / inv_sum)
	b.position += normal * overlap * (inv_b / inv_sum)
	return normal


## 重なっていれば法線(a→b の単位ベクトル)、重なっていなければ ZERO。
static func contact_normal(a: BallState, b: BallState) -> Vector2:
	var delta: Vector2 = b.position - a.position
	var min_dist: float = a.radius + b.radius
	var dist_sq: float = delta.length_squared()
	if dist_sq >= min_dist * min_dist:
		return Vector2.ZERO
	var dist: float = sqrt(dist_sq)
	return delta / dist if dist > 0.0001 else Vector2.RIGHT


## 同じ瞬間に起きた複数の衝突(pairs: [[a, b], ...]、どれも近づいている)をまとめて解く。
## 1組ずつ順に解くと、先に解いた組が有利になり、左右対称な当たり(ブレイクで1番が2番と3番に同時に当たる等)でも
## 結果が非対称になる。ここでは、各組が「衝突後に離れる速さ = 反発係数 × 近づいていた速さ」になるよう、
## 押し合う力積(0以上)を全組まとめて反復で求める(順番によらない解に収束し、エネルギーも増えない)。
static func resolve_group(pairs: Array) -> void:
	var count: int = pairs.size()
	var normals: Array[Vector2] = []
	var targets: Array[float] = []
	var impulses: Array[float] = []
	for pair in pairs:
		var a: BallState = pair[0]
		var b: BallState = pair[1]
		var normal: Vector2 = separate(a, b)
		normals.append(normal)
		targets.append(RESTITUTION * maxf((a.velocity - b.velocity).dot(normal), 0.0))
		impulses.append(0.0)
	for iteration in range(GROUP_MAX_ITERATIONS):
		var largest: float = 0.0
		# 前から・後ろからを交互に回して、順番の偏りを打ち消す
		for step in range(count):
			var k: int = step if iteration % 2 == 0 else count - 1 - step
			var a: BallState = pairs[k][0]
			var b: BallState = pairs[k][1]
			var normal: Vector2 = normals[k]
			if normal == Vector2.ZERO:
				continue
			var inv_a: float = 1.0 / a.mass
			var inv_b: float = 1.0 / b.mass
			var approach: float = (a.velocity - b.velocity).dot(normal)
			var wanted: float = maxf(impulses[k] + (approach + targets[k]) / (inv_a + inv_b), 0.0)
			var change: float = wanted - impulses[k]
			impulses[k] = wanted
			a.velocity -= normal * change * inv_a
			b.velocity += normal * change * inv_b
			largest = maxf(largest, absf(change))
		if largest < GROUP_TOLERANCE:
			break


## 2球が現在重なっており、かつ互いに近づく向きの速度を持っている場合、
## サブステップ内でどれほど早く接触したかの指標(大きいほど早期接触)を返す。非衝突なら -1.0。
static func get_approach_lead(a: BallState, b: BallState) -> float:
	var delta: Vector2 = b.position - a.position
	var min_dist: float = a.radius + b.radius
	var dist_sq: float = delta.length_squared()
	if dist_sq >= min_dist * min_dist:
		return -1.0
	var dist: float = sqrt(dist_sq)
	var normal: Vector2 = Vector2.RIGHT
	if dist > 0.0001:
		normal = delta / dist
	var approach: float = (a.velocity - b.velocity).dot(normal)
	if approach <= 0.0:
		return -1.0
	return (min_dist - dist) / maxf(approach, 0.001 * TableGeometry.WORLD_SCALE)


## どちらかが浮いているときの衝突(高さを入れた3次元の球どうし)。重なっていれば押し離し、
## 近づいていれば法線方向の力積で速度と上下の速さを変える。台の上の球は台に支えられるので、下向きには動かない。
## 近づく速さ(当たったとき)を返す。当たらなければ 0。
static func resolve_3d(a: BallState, b: BallState) -> float:
	var offset: Vector3 = Vector3(b.position.x - a.position.x, b.position.y - a.position.y, b.height - a.height)
	var min_dist: float = a.radius + b.radius
	var dist: float = offset.length()
	if dist >= min_dist:
		return 0.0
	var normal: Vector3 = offset / dist if dist > 0.0001 else Vector3.RIGHT
	var inv_a: float = 1.0 / a.mass
	var inv_b: float = 1.0 / b.mass
	var inv_sum: float = inv_a + inv_b
	var push: Vector3 = normal * (min_dist - dist)
	_move_3d(a, -push * (inv_a / inv_sum))
	_move_3d(b, push * (inv_b / inv_sum))
	var va: Vector3 = Vector3(a.velocity.x, a.velocity.y, a.vertical_velocity)
	var vb: Vector3 = Vector3(b.velocity.x, b.velocity.y, b.vertical_velocity)
	var approach: float = (va - vb).dot(normal)
	if approach <= 0.0:
		return 0.0
	var impulse: float = (1.0 + RESTITUTION) * approach / inv_sum
	va -= normal * impulse * inv_a
	vb += normal * impulse * inv_b
	_set_velocity_3d(a, va)
	_set_velocity_3d(b, vb)
	return approach


static func _move_3d(state: BallState, delta: Vector3) -> void:
	state.position += Vector2(delta.x, delta.y)
	state.height = maxf(state.height + delta.z, 0.0)


## 台の上(高さ 0)の球は、下向きの速さを台が受け止める。
static func _set_velocity_3d(state: BallState, v: Vector3) -> void:
	state.velocity = Vector2(v.x, v.y)
	state.vertical_velocity = v.z if state.height > 0.0 or v.z > 0.0 else 0.0
