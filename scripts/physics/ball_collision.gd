class_name BallCollision
extends RefCounted
## ボール同士の衝突(質量を考慮した単純な弾性衝突)。球どうしの摩擦は無視するので、回転(spin)は
## 衝突で変わらずそれぞれの球に残る(手球の押し・引きは、衝突後に滑り摩擦で効いてくる)。スローは扱わない。

## 反発係数。暫定値。
const RESTITUTION: float = 0.95


## 2球が重なっていれば、重なりを補正して速度を更新する。衝突があれば true。
static func resolve(a: BallState, b: BallState) -> bool:
	var delta: Vector2 = b.position - a.position
	var min_dist: float = a.radius + b.radius
	var dist_sq: float = delta.length_squared()
	if dist_sq >= min_dist * min_dist:
		return false

	var dist: float = sqrt(dist_sq)
	var normal: Vector2 = Vector2.RIGHT
	if dist > 0.0001:
		normal = delta / dist

	# 重なりの補正(質量の逆数に応じて分配)
	var inv_a: float = 1.0 / a.mass
	var inv_b: float = 1.0 / b.mass
	var inv_sum: float = inv_a + inv_b
	var overlap: float = min_dist - dist
	a.position -= normal * overlap * (inv_a / inv_sum)
	b.position += normal * overlap * (inv_b / inv_sum)

	# 法線方向の速度更新(近づいている場合のみ)
	var approach: float = (a.velocity - b.velocity).dot(normal)
	if approach <= 0.0:
		return true
	var impulse: float = (1.0 + RESTITUTION) * approach / inv_sum
	a.velocity -= normal * impulse * inv_a
	b.velocity += normal * impulse * inv_b
	return true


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
	return (min_dist - dist) / maxf(approach, 0.001)
