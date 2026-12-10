class_name BreakEvaluator
extends RefCounted
## ブレイクの散り方を簡単に評価する(チュートリアル用)。ルール上の合法性とは別で、物理も変えない(読むだけ)。
## 見るもの:
##   - 散らばり: 盤上に残った的球が、ラックの中心からどれだけ離れたか(平均、球の直径を単位にする)。
##     落ちた的球は SPREAD_GOOD だけ離れたものとして数える(落ちたのは良いブレイク)。
##   - 落ちた的球の数(少しだけ加点)。
## 点数(0〜100) = 散らばりの割合 × SPREAD_WEIGHT + 落ちた数の割合 × (100 - SPREAD_WEIGHT)。
## 数値は暫定(tests/tutorial_advice.gd の表で、強さごとの点数の分かれ方を見て決めた)。

enum Grade { WEAK, FAIR, GOOD }

## 散らばりの平均距離(球の直径単位)。ラックのままがおよそ RACK_SPREAD、SPREAD_GOOD 以上で満点。
const RACK_SPREAD: float = 1.1
const SPREAD_GOOD: float = 8.0
## 点数のうち散らばりの割合(残りは落ちた的球の数)。落ちた数は POCKET_FULL 個で満点。
const SPREAD_WEIGHT: float = 85.0
const POCKET_FULL: int = 2
## 評価の境目(点数)。WEAK のブレイクはチュートリアルの対象。転がりの摩擦を減らして(ユーザー指示)弱いブレイクでも
## 点が上がったので、FAIR を 35 → 38 にして、強さごとの分かれ方を以前と同じにした(tests/tutorial_advice.gd の表)。
const FAIR_SCORE: int = 38
const GOOD_SCORE: int = 60


## before: 打つ前の位置(ball_id -> Vector2。的球のラックの中心を求めるのに使う)。
## after: 止まった後の球。手球(0)は見ない。
## 返り値: {"score": int, "grade": Grade, "spread": float(直径単位), "pocketed": int}
static func evaluate(before: Dictionary, after: Array[BallState]) -> Dictionary:
	var diameter: float = TableGeometry.BALL_RADIUS * 2.0
	var center: Vector2 = Vector2.ZERO
	var count: int = 0
	for id in before:
		if int(id) >= 1:
			center += before[id] as Vector2
			count += 1
	if count == 0:
		return {"score": 0, "grade": Grade.WEAK, "spread": 0.0, "pocketed": 0}
	center /= float(count)
	var total: float = 0.0
	var balls: int = 0
	var pocketed: int = 0
	for state in after:
		if state.ball_id < 1 or not before.has(state.ball_id):
			continue
		balls += 1
		if state.is_pocketed:
			pocketed += 1
			total += SPREAD_GOOD
		else:
			total += state.position.distance_to(center) / diameter
	var spread: float = total / float(maxi(balls, 1))
	var spread_part: float = clampf((spread - RACK_SPREAD) / (SPREAD_GOOD - RACK_SPREAD), 0.0, 1.0)
	var pocket_part: float = clampf(float(pocketed) / float(POCKET_FULL), 0.0, 1.0)
	var score: int = roundi(spread_part * SPREAD_WEIGHT + pocket_part * (100.0 - SPREAD_WEIGHT))
	return {"score": score, "grade": grade_for(score), "spread": spread, "pocketed": pocketed}


static func grade_for(score: int) -> Grade:
	if score >= GOOD_SCORE:
		return Grade.GOOD
	if score >= FAIR_SCORE:
		return Grade.FAIR
	return Grade.WEAK
