extends SceneTree
## ブレイクの散らばり方を数値で見る(合否は判定しない。摩擦やブレイクの強さを変えるときに流す)。
## BREAK の強さごとに、本番と同じ不揃いのラック(種 0〜7)× 手球の位置3通り × 照準3通り = 72本を打ち、平均を出す:
##   点数(BreakEvaluator)、散らばり(ラックの中心からの平均距離、直径単位)、落ちた的球、スクラッチ、
##   固まり(ほかの的球と 1.5 直径以内にいる的球の数)、最も近い的球までの平均距離(直径)、止まるまでの秒数。
## 実行: <Godot> --headless --path . -s res://tests/break_spread.gd

const POWERS: Array[float] = [1.6, 1.8, 1.9, 2.0]


func _init() -> void:
	var world: BilliardPhysicsWorld = BilliardPhysicsWorld.new()
	root.add_child(world)
	world.set_process(false)
	var gm: GameManager = GameManager.new()
	var d: float = TableGeometry.BALL_RADIUS * 2.0
	print("BREAK  score  spread  pocketed  scratch  clustered  nearest  seconds  (72 shots each)")
	for power in POWERS:
		var sum: Dictionary = {"score": 0.0, "spread": 0.0, "pocketed": 0.0, "scratch": 0.0, "clustered": 0.0, "nearest": 0.0, "seconds": 0.0}
		var shots: int = 0
		for k in range(8):
			for cue_offset in [-1, 0, 1]:
				for aim_deg in [-0.3, 0.0, 0.3]:
					var states: Array[BallState] = gm._create_initial_layout(GameManager.RACK_JITTER, k)
					var cue: BallState = states[0]
					cue.position.y += float(cue_offset) * 30.0 * TableGeometry.WORLD_SCALE
					world.setup(states)
					var before: Dictionary = {}
					for s in states:
						before[s.ball_id] = s.position
					var dir: Vector2 = (states[1].position - cue.position).normalized().rotated(deg_to_rad(aim_deg))
					var v: Vector2 = dir * ShotController.shot_speed(power, CueType.Kind.BREAK)
					world.set_ball_velocity(0, v, ShotController.spin_for(v, 0.0, CueType.Kind.BREAK))
					var steps: int = 0
					while world.is_any_moving() and steps < 120 * 60:
						world.step(BilliardPhysicsWorld.FIXED_DT)
						steps += 1
					var report: Dictionary = BreakEvaluator.evaluate(before, states)
					sum["score"] += float(report["score"])
					sum["spread"] += float(report["spread"])
					sum["pocketed"] += float(report["pocketed"])
					sum["scratch"] += 1.0 if cue.is_pocketed else 0.0
					sum["seconds"] += float(steps) / 120.0
					var on_table: Array[BallState] = []
					for s in states:
						if s.ball_id >= 1 and not s.is_pocketed:
							on_table.append(s)
					var clustered: int = 0
					var nearest_total: float = 0.0
					for a in on_table:
						var nearest: float = INF
						for b in on_table:
							if a != b:
								nearest = minf(nearest, a.position.distance_to(b.position) / d)
						if nearest < 1.5:
							clustered += 1
						if nearest < INF:
							nearest_total += nearest
					sum["clustered"] += float(clustered)
					sum["nearest"] += nearest_total / float(maxi(on_table.size(), 1))
					shots += 1
		var n: float = float(shots)
		print("%4d%%  %5.1f  %6.2f  %8.2f  %6.0f%%  %9.2f  %7.2f  %7.1f" % [roundi(power * 100.0),
				sum["score"] / n, sum["spread"] / n, sum["pocketed"] / n, 100.0 * sum["scratch"] / n,
				sum["clustered"] / n, sum["nearest"] / n, sum["seconds"] / n])
	gm.free()
	quit()
