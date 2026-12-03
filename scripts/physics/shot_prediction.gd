class_name ShotPrediction
extends RefCounted
## 照準線の予測(幾何計算のみ。読み取り専用で、物理状態は変更しない)。
## 手球を origin から direction へ直進させたとき、最初に何に当たるかを求める。
## 摩擦・回転・ポケットは考慮しない簡易予測。

## 手球の中心が止まる位置(ボールに接触する位置、または壁に当たる位置)。
var end_position: Vector2 = Vector2.ZERO
## 最初に当たる的球。壁が先なら null。
var hit_ball: BallState = null
## 的球が進む向き(単位ベクトル)。hit_ball が null のときはゼロ。
var target_direction: Vector2 = Vector2.ZERO
## 衝突後に手球がそれる向き(接線成分。長さ0〜1、正面衝突ならほぼゼロ)。
var deflection: Vector2 = Vector2.ZERO


static func compute(
		origin: Vector2,
		direction: Vector2,
		balls: Array[BallState],
		field_size: Vector2,
		cue_id: int = 0) -> ShotPrediction:
	var result: ShotPrediction = ShotPrediction.new()
	var dir: Vector2 = direction.normalized()
	var radius: float = TableGeometry.BALL_RADIUS
	var best_t: float = _distance_to_wall(origin, dir, field_size, radius)

	for state in balls:
		if state.ball_id == cue_id or state.is_pocketed:
			continue
		var to_ball: Vector2 = state.position - origin
		var along: float = to_ball.dot(dir)
		if along <= 0.0:
			continue
		var contact: float = state.radius + radius
		var perp_sq: float = to_ball.length_squared() - along * along
		if perp_sq >= contact * contact:
			continue
		var t: float = along - sqrt(contact * contact - perp_sq)
		if t < best_t:
			best_t = t
			result.hit_ball = state

	best_t = maxf(best_t, 0.0)
	result.end_position = origin + dir * best_t
	if result.hit_ball != null:
		var normal: Vector2 = (result.hit_ball.position - result.end_position).normalized()
		result.target_direction = normal
		result.deflection = dir - normal * dir.dot(normal)
	return result


## 手球の中心が壁(ボール半径だけ内側)に達するまでの距離。
static func _distance_to_wall(origin: Vector2, dir: Vector2, field_size: Vector2, radius: float) -> float:
	var t: float = INF
	if dir.x > 0.0001:
		t = minf(t, (field_size.x - radius - origin.x) / dir.x)
	elif dir.x < -0.0001:
		t = minf(t, (radius - origin.x) / dir.x)
	if dir.y > 0.0001:
		t = minf(t, (field_size.y - radius - origin.y) / dir.y)
	elif dir.y < -0.0001:
		t = minf(t, (radius - origin.y) / dir.y)
	return maxf(t, 0.0)
