extends SceneTree
## Headless soak test: fires many random shots and checks physics invariants.

var pocket_count: int = 0
var collide_count: int = 0


func _init() -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 12345
	var world: BilliardPhysicsWorld = BilliardPhysicsWorld.new()
	world.ball_pocketed.connect(func(_id: int) -> void: pocket_count += 1)
	world.balls_collided.connect(func(_a: int, _b: int) -> void: collide_count += 1)
	var problems: int = 0
	var total_steps: int = 0
	var t0: int = Time.get_ticks_usec()
	var max_steps_shot: int = 0
	for shot in range(300):
		var states: Array[BallState] = _layout(rng, shot)
		world.setup(states)
		var cue: BallState = states[0]
		var kind: CueType.Kind = CueType.ORDER[shot % CueType.ORDER.size()]  # キューも順に変える
		var speed: float = ShotController.shot_speed(rng.randf_range(0.0, 2.0), kind)
		cue.velocity = Vector2.from_angle(rng.randf() * TAU) * speed
		cue.spin = ShotController.spin_for(cue.velocity, rng.randf_range(-1.0, 1.0), kind)  # 縦回転もランダム
		var steps: int = 0
		while world.is_any_moving() and steps < 120 * 60:
			world.step(BilliardPhysicsWorld.FIXED_DT)
			steps += 1
			for s in states:
				if s.is_pocketed:
					continue
				if is_nan(s.position.x) or is_nan(s.position.y):
					problems += 1
					print("NaN shot=%d ball=%d" % [shot, s.ball_id])
				var size: Vector2 = TableGeometry.PLAYFIELD_SIZE
				var m: float = TableGeometry.POCKET_DROP_DEPTH + BilliardPhysicsWorld.OUT_OF_FIELD_EXTRA
				if s.position.x < -m or s.position.x > size.x + m or s.position.y < -m or s.position.y > size.y + m:
					problems += 1
					print("escaped shot=%d ball=%d pos=%s" % [shot, s.ball_id, s.position])
		total_steps += steps
		max_steps_shot = maxi(max_steps_shot, steps)
		if steps >= 120 * 60:
			problems += 1
			print("never stopped shot=%d" % shot)
		# resting overlap check
		for i in range(states.size()):
			for j in range(i + 1, states.size()):
				var a: BallState = states[i]
				var b: BallState = states[j]
				if a.is_pocketed or b.is_pocketed:
					continue
				var d: float = a.position.distance_to(b.position)
				if d < a.radius + b.radius - 0.5 * TableGeometry.WORLD_SCALE:
					problems += 1
					print("overlap at rest shot=%d %d-%d d=%.2f" % [shot, a.ball_id, b.ball_id, d])
			var st: BallState = states[i]
			if not st.is_pocketed:
				var sz: Vector2 = TableGeometry.PLAYFIELD_SIZE
				var inside: bool = st.position.x > 0 and st.position.y > 0 and st.position.x < sz.x and st.position.y < sz.y
				if not inside:
					print("rest outside cloth (in pocket throat?) shot=%d ball=%d pos=%s" % [shot, st.ball_id, st.position])
	var ms: float = float(Time.get_ticks_usec() - t0) / 1000.0
	print("shots=300 steps=%d (%.1fs sim) wall=%.0fms  max_shot=%.1fs  pockets=%d collisions=%d problems=%d" % [
		total_steps, float(total_steps) / 120.0, ms, float(max_steps_shot) / 120.0, pocket_count, collide_count, problems])
	print("per 120Hz step avg: %.3f ms" % (ms / float(maxi(total_steps, 1))))
	world.free()
	quit()


func _layout(rng: RandomNumberGenerator, shot: int) -> Array[BallState]:
	var states: Array[BallState] = []
	var size: Vector2 = TableGeometry.PLAYFIELD_SIZE
	if shot % 3 == 0:
		# real rack + break from head spot
		var foot: Vector2 = TableGeometry.get_foot_spot()
		var spacing: float = TableGeometry.BALL_RADIUS * 2.0 + GameManager.RACK_GAP
		var col_step: float = spacing * sqrt(3.0) / 2.0
		states.append(BallState.new(0, TableGeometry.get_head_spot()))
		var rack: Array = GameManager.RACK_LAYOUT
		for c in range(rack.size()):
			var column: Array = rack[c]
			for r in range(column.size()):
				var oy: float = (float(r) - float(column.size() - 1) * 0.5) * spacing
				states.append(BallState.new(column[r], Vector2(foot.x + col_step * c, foot.y + oy)))
		return states
	for id in range(10):
		var p: Vector2
		var ok: bool = false
		while not ok:
			p = Vector2(rng.randf_range(7.0 * TableGeometry.WORLD_SCALE, size.x - 7.0 * TableGeometry.WORLD_SCALE), rng.randf_range(7.0 * TableGeometry.WORLD_SCALE, size.y - 7.0 * TableGeometry.WORLD_SCALE))
			ok = true
			for s in states:
				if s.position.distance_to(p) < 13.0 * TableGeometry.WORLD_SCALE:
					ok = false
		states.append(BallState.new(id, p))
	return states
