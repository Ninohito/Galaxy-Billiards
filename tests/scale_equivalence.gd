extends SceneTree
## 縮尺(TableGeometry.WORLD_SCALE)を変えても打ち心地が変わらないことを確かめるための記録。
## 盤面を「台の大きさに対する割合」で決め、決まった乱数で打って、止まった位置を縮尺で割って出力する。
## WORLD_SCALE を変えて2回流し、出力を比べる(位置のずれが小さく、落ちた球・止まるまでの刻み数が同じなら相似)。
## 出力: build/scale_equivalence_<縮尺>.txt と、要約を標準出力。

const SHOTS: int = 200


func _init() -> void:
	var scale: float = TableGeometry.WORLD_SCALE
	var size: Vector2 = TableGeometry.PLAYFIELD_SIZE
	var r: float = TableGeometry.BALL_RADIUS
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 777
	var world: BilliardPhysicsWorld = BilliardPhysicsWorld.new()
	var lines: PackedStringArray = []
	var total_steps: int = 0
	var total_pockets: int = 0
	for shot in range(SHOTS):
		var states: Array[BallState] = []
		if shot % 4 == 0:
			# ラック(不揃いなし)とヘッドスポットからのブレイク
			var foot: Vector2 = TableGeometry.get_foot_spot()
			var spacing: float = r * 2.0 + GameManager.RACK_GAP
			var col_step: float = spacing * sqrt(3.0) / 2.0
			states.append(BallState.new(0, TableGeometry.get_head_spot()))
			var rack: Array = GameManager.RACK_LAYOUT
			for c in range(rack.size()):
				var column: Array = rack[c]
				for k in range(column.size()):
					var oy: float = (float(k) - float(column.size() - 1) * 0.5) * spacing
					states.append(BallState.new(column[k], Vector2(foot.x + col_step * c, foot.y + oy)))
		else:
			for id in range(10):
				var p: Vector2
				var ok: bool = false
				while not ok:
					# 割合で決めるので、縮尺によらず同じ並びになる
					p = Vector2(rng.randf_range(0.02, 0.98) * size.x, rng.randf_range(0.04, 0.96) * size.y)
					ok = true
					for s in states:
						if s.position.distance_to(p) < r * 2.2:
							ok = false
				states.append(BallState.new(id, p))
		world.setup(states)
		var kind: CueType.Kind = CueType.ORDER[shot % CueType.ORDER.size()]
		var power: float = 2.0 if shot % 4 == 0 else rng.randf_range(0.05, 2.0)
		var angle: float = 0.0 if shot % 4 == 0 else rng.randf() * TAU
		if shot % 4 == 0:
			angle = rng.randf_range(-0.01, 0.01)
		var spin_y: float = rng.randf_range(-1.0, 1.0)
		var cue: BallState = states[0]
		cue.velocity = Vector2.from_angle(angle) * ShotController.shot_speed(power, kind)
		cue.spin = ShotController.spin_for(cue.velocity, spin_y, kind)
		var steps: int = 0
		while world.is_any_moving() and steps < 120 * 60:
			world.step(BilliardPhysicsWorld.FIXED_DT)
			steps += 1
		total_steps += steps
		var parts: PackedStringArray = ["shot %d steps %d" % [shot, steps]]
		for s in states:
			if s.is_pocketed:
				total_pockets += 1
				parts.append("%d:P" % s.ball_id)
			else:
				var p: Vector2 = s.position / scale
				parts.append("%d:%.4f,%.4f" % [s.ball_id, p.x, p.y])
		lines.append(" ".join(parts))
	world.free()
	var path: String = "res://build/scale_equivalence_%s.txt" % str(scale)
	var f: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if f != null:
		f.store_string("\n".join(lines) + "\n")
		f.close()
	print("scale=%s shots=%d steps=%d pockets=%d -> %s" % [str(scale), SHOTS, total_steps, total_pockets, path])
	quit()
