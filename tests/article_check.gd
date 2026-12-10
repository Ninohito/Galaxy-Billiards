extends SceneTree
## 記事(billiards-textbook.com の手球コントロール)の基礎知識と、物理の挙動を数値で比べる(合否は判定しない)。
## 実行: <Godot> --headless --path . -s res://tests/article_check.gd

const S: float = TableGeometry.WORLD_SCALE
## 縮尺1.0で 1px = 57.15mm / 12px
const MM_PER_PX: float = 57.15 / 12.0

var world: BilliardPhysicsWorld


func _init() -> void:
	world = BilliardPhysicsWorld.new()
	root.add_child(world)
	world.set_process(false)
	_separation()
	_speeds()
	_cushion()
	_rolling_distance()
	_geometry()
	quit()


func _run(states: Array[BallState], max_seconds: float = 30.0) -> void:
	var steps: int = 0
	while world.is_any_moving() and steps < int(max_seconds * 120.0):
		world.step(BilliardPhysicsWorld.FIXED_DT)
		steps += 1


## 厚み f(幅) → カット角 θ = asin(1 - f)。手球を的球の左下から当て、分離角を測る。
func _separation() -> void:
	print("== 分離角(手球の最終進路と、的球の進路のなす角 / 手球の入射方向からの曲がり)")
	var fractions: Array[float] = [0.875, 0.75, 0.5, 0.25, 0.125]
	for mode in ["stun", "roll"]:
		for f in fractions:
			var cut: float = asin(1.0 - f)
			var obj_pos: Vector2 = Vector2(208.0, 104.0) * S
			# 的球をポケット方向(+x)へ送る: ゴーストボールは的球の -x 側。手球はゴーストから角度 cut だけ傾けた方向から来る
			var ghost: Vector2 = obj_pos - Vector2(2.0 * TableGeometry.BALL_RADIUS, 0.0)
			var incoming: Vector2 = Vector2(cos(cut), sin(cut))
			var dist: float = 60.0 * S
			var cue_pos: Vector2 = ghost - incoming * dist
			var cue: BallState = BallState.new(0, cue_pos)
			var obj: BallState = BallState.new(1, obj_pos)
			world.setup([cue, obj] as Array[BallState])
			var speed: float = ShotController.power_to_speed(0.6)
			var v: Vector2 = incoming * speed
			# stun: 当たる瞬間に無回転になるよう、滑りの分だけ引きを入れる代わりに、spin=0 のまま近距離で当てる
			var spin: Vector2 = v if mode == "roll" else Vector2.ZERO
			if mode == "stun":
				cue.position = ghost - incoming * 0.5
			world.set_ball_velocity(0, v, spin)
			var cue_dir_after: Vector2 = Vector2.ZERO
			var cue_dir_initial: Vector2 = Vector2.ZERO
			var obj_dir: Vector2 = Vector2.ZERO
			var hit: bool = false
			var steps: int = 0
			while world.is_any_moving() and steps < 120 * 20:
				world.step(BilliardPhysicsWorld.FIXED_DT)
				steps += 1
				if not hit and obj.velocity != Vector2.ZERO:
					hit = true
					obj_dir = obj.velocity.normalized()
					cue_dir_initial = cue.velocity.normalized()
				# 手球が滑り終えて転がりに移った時点の向き(= 以後まっすぐ)
				if hit and cue_dir_after == Vector2.ZERO and cue.velocity != Vector2.ZERO and cue.velocity.is_equal_approx(cue.spin):
					cue_dir_after = cue.velocity.normalized()
			if cue_dir_after == Vector2.ZERO:
				cue_dir_after = cue_dir_initial
			var sep: float = rad_to_deg(absf(obj_dir.angle_to(cue_dir_after)))
			var deflect: float = rad_to_deg(absf(incoming.angle_to(cue_dir_after)))
			var sep0: float = rad_to_deg(absf(obj_dir.angle_to(cue_dir_initial)))
			print("  %s 厚み %.3f カット %4.1f°: 直後の分離 %5.1f°  最終の分離 %5.1f°  入射方向から %5.1f°" % [mode, f, rad_to_deg(cut), sep0, sep, deflect])


## スタンで当てたときの、的球・手球の速さの比(cosθ, sinθ)
func _speeds() -> void:
	print("== 速さの比(スタン、当たった直後)")
	for f in [0.75, 0.5, 0.25]:
		var cut: float = asin(1.0 - f)
		var obj_pos: Vector2 = Vector2(208.0, 104.0) * S
		var ghost: Vector2 = obj_pos - Vector2(2.0 * TableGeometry.BALL_RADIUS, 0.0)
		var incoming: Vector2 = Vector2(cos(cut), sin(cut))
		var cue: BallState = BallState.new(0, ghost - incoming * 0.5)
		var obj: BallState = BallState.new(1, obj_pos)
		world.setup([cue, obj] as Array[BallState])
		var speed: float = 300.0 * S
		world.set_ball_velocity(0, incoming * speed, Vector2.ZERO)
		for i in range(6):
			world.step(BilliardPhysicsWorld.FIXED_DT)
			if obj.velocity != Vector2.ZERO:
				break
		print("  厚み %.2f: 的球 %.3f (cos %.3f)  手球 %.3f (sin %.3f)" % [f, obj.velocity.length() / speed, cos(cut), cue.velocity.length() / speed, sin(cut)])


## クッション: 垂直に当てたときの速さの比、斜めの反射角(転がり、強さ別。直後の向きと、転がりに戻った後の向き)
func _cushion() -> void:
	print("== クッション(長いクッション、ポケットから離れた位置)")
	for p in [0.3, 1.0, 2.0]:
		var speed: float = ShotController.power_to_speed(p)
		var cue: BallState = BallState.new(0, Vector2(104.0, 40.0) * S)
		world.setup([cue] as Array[BallState])
		var v: Vector2 = Vector2(0.0, -speed)
		world.set_ball_velocity(0, v, v)
		var ratio: float = NAN
		var steps: int = 0
		while world.is_any_moving() and steps < 120 * 10:
			var before: Vector2 = cue.velocity
			world.step(BilliardPhysicsWorld.FIXED_DT)
			steps += 1
			if before.y < 0.0 and cue.velocity.y > 0.0:
				ratio = cue.velocity.length() / before.length()
				break
		print("  垂直・転がり %3d%%: 反発後/前 = %.2f" % [roundi(p * 100.0), ratio])
	for incidence in [30.0, 45.0, 60.0]:
		var line: String = "  入射 %2d°(法線から) 転がり:" % roundi(incidence)
		for p in [0.3, 1.0, 2.0]:
			var speed: float = ShotController.power_to_speed(p)
			var dir: Vector2 = Vector2(sin(deg_to_rad(incidence)), -cos(deg_to_rad(incidence)))
			var start: Vector2 = Vector2(104.0 - 50.0 * tan(deg_to_rad(incidence)), 50.0 + TableGeometry.BALL_RADIUS / S) * S
			var cue: BallState = BallState.new(0, start)
			world.setup([cue] as Array[BallState])
			world.set_ball_velocity(0, dir * speed, dir * speed)
			var first: float = NAN
			var final: float = NAN
			var bounced: bool = false
			var steps: int = 0
			while world.is_any_moving() and steps < 120 * 10:
				var vy: float = cue.velocity.y
				world.step(BilliardPhysicsWorld.FIXED_DT)
				steps += 1
				if not bounced and vy < 0.0 and cue.velocity.y > 0.0:
					bounced = true
					first = rad_to_deg(atan2(cue.velocity.x, cue.velocity.y))
				if bounced and cue.velocity != Vector2.ZERO and cue.velocity.is_equal_approx(cue.spin):
					final = rad_to_deg(atan2(cue.velocity.x, cue.velocity.y))
					break
			line += "  %3d%% → 直後 %4.1f° 最終 %4.1f°" % [roundi(p * 100.0), first, final]
		print(line)


## 手球だけを中心撞きで撞き、止まるまでの距離(台の長い辺の何倍、何往復)と初速(m/s)
func _rolling_distance() -> void:
	print("== 中心撞きの転がる距離(手球だけ、壁なしの計算)")
	var length: float = TableGeometry.PLAYFIELD_SIZE.x
	for p in [0.25, 0.5, 1.0, 1.25, 2.0]:
		var speed: float = ShotController.power_to_speed(p)
		var cue: BallState = BallState.new(0, Vector2(0.0, 0.0))
		# 壁を避けるため直接摩擦だけを回す
		var d: float = 0.0
		var t: float = 0.0
		cue.velocity = Vector2(speed, 0.0)
		cue.spin = Vector2.ZERO
		while cue.velocity != Vector2.ZERO and t < 60.0:
			FrictionModel.apply(cue, BilliardPhysicsWorld.FIXED_DT)
			d += cue.velocity.length() * BilliardPhysicsWorld.FIXED_DT
			t += BilliardPhysicsWorld.FIXED_DT
		var mps: float = speed / S * MM_PER_PX / 1000.0
		print("  %3d%%: 初速 %.2f m/s (%.1f mph)  距離 %.2f 台長 = %.2f m(実寸換算) %.1f秒" % [roundi(p * 100.0), mps, mps * 2.237, d / length, d / S * MM_PER_PX / 1000.0, t])


func _geometry() -> void:
	print("== 台とポケット(球の直径単位)")
	var d: float = TableGeometry.BALL_RADIUS * 2.0
	print("  プレー面 %.1f × %.1f 直径(9ft = 44.4 × 22.2、8ft = 40.9 × 20.4、7ft = 34.7 × 17.3)" % [TableGeometry.PLAYFIELD_SIZE.x / d, TableGeometry.PLAYFIELD_SIZE.y / d])
	print("  滑り減速 %.2f m/s² (μ=%.3f)  転がり減速 %.3f m/s² (μ=%.4f)" % [
		FrictionModel.SLIDING_DECELERATION / S * MM_PER_PX / 1000.0, FrictionModel.SLIDING_DECELERATION / S * MM_PER_PX / 1000.0 / 9.8,
		FrictionModel.ROLLING_DECELERATION / S * MM_PER_PX / 1000.0, FrictionModel.ROLLING_DECELERATION / S * MM_PER_PX / 1000.0 / 9.8])
