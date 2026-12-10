extends SceneTree
## 縦回転の確認(ヘッドレス)。手球と的球を一直線に置き、撞点の縦だけを変えて真っすぐ当てる。
## 期待: 押し(+)は手球が前へ進み、中心(0)付近は止まる/少し進む、引き(-)は手前へ戻る。
## 実行: <Godot> --headless --path . -s res://tests/spin_shots.gd

## 距離・位置は縮尺 1.0 のときの px(TableGeometry.WORLD_SCALE を掛けて使う)。
const DISTANCES: Array[float] = [40.0, 120.0]
const SPINS: Array[float] = [1.0, 0.5, 0.0, -0.5, -1.0]
const POWERS: Array[float] = [0.5, 1.0]


func _init() -> void:
	var world: BilliardPhysicsWorld = BilliardPhysicsWorld.new()
	root.add_child(world)
	world.set_process(false)
	var problems: int = 0
	for power in POWERS:
		for gap in DISTANCES:
			var line: String = "power %3d%% gap %3dpx :" % [roundi(power * 100.0), roundi(gap)]
			var gap_px: float = gap * TableGeometry.WORLD_SCALE
			var results: Array[float] = []
			for spin_y in SPINS:
				var cue_start: Vector2 = Vector2(100.0, 104.0) * TableGeometry.WORLD_SCALE
				var object_start: Vector2 = cue_start + Vector2(gap_px + TableGeometry.BALL_RADIUS * 2.0, 0.0)
				var cue: BallState = BallState.new(0, cue_start)
				var obj: BallState = BallState.new(1, object_start)
				var states: Array[BallState] = [cue, obj]
				world.setup(states)
				var v: Vector2 = Vector2.RIGHT * ShotController.power_to_speed(power)
				world.set_ball_velocity(0, v, ShotController.spin_for(v, spin_y))
				var contact_x: float = NAN
				# 的球がクッションから戻って手球にまた当たることがあるので、2回当たった打ち方は比べない(nan)
				var hits: Array[int] = [0]
				var on_hit: Callable = func(_a: int, _b: int, _speed: float) -> void:
					hits[0] += 1
				world.ball_hit.connect(on_hit)
				var steps: int = 0
				while world.is_any_moving() and steps < 120 * 30:
					world.step(BilliardPhysicsWorld.FIXED_DT)
					steps += 1
					if is_nan(contact_x) and obj.velocity != Vector2.ZERO:
						contact_x = cue.position.x
				world.ball_hit.disconnect(on_hit)
				if world.is_any_moving():
					problems += 1
				if hits[0] > 1:
					contact_x = NAN
				# 当たった位置から、手球が最終的にどれだけ進んだか(+ = 前、- = 戻った)
				var after: float = cue.position.x - contact_x if not is_nan(contact_x) else NAN
				results.append(after)
				line += "  y%+.1f:%+6.1f" % [spin_y, after / TableGeometry.WORLD_SCALE]
			print(line)
			# 押しほど前、引きほど後ろ(単調)になっているか
			# (弱い強烈な引きは、当たる前に勢いを失って届かないことがある = nan。的球がクッションから戻って2回当たったものも nan。比較から外す)
			for i in range(results.size() - 1):
				if is_nan(results[i]) or is_nan(results[i + 1]):
					continue
				if not (results[i] >= results[i + 1] - 0.01):
					problems += 1
			if not (results[results.size() - 1] < 0.0) and gap <= 40.0:
				problems += 1  # 近い距離のフル引きは戻るはず
	print("problems=%d" % problems)
	quit()
