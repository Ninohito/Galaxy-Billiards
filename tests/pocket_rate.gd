extends SceneTree
## ポケットへの入りやすさの記録(ヘッドレス)。合否の判定はしない(数値を見て口の広さなどを決めるため)。
##  1) 手球と的球を台の上にランダムに置き(種は固定)、いちばんカットの小さいポケット(カット60°以内)の口の中央を
##     ゴーストボールで狙い、照準に誤差(正規分布、標準偏差 0° / 0.5° / 1°)を足して PLAY で撞く。
##     的球がどこかのポケットに落ちたら成功。カットの角度・ポケットの種類(コーナー / サイド)ごとにも出す。
##  2) mouth sweep: 口へまっすぐ転がした的球(PLAY 60% の速さ)を横に 0.1px ずつずらし、入る幅を直径単位で出す
##     (向き: 口に正面 0° から、クッション寄りへ 20/40/60°)。ツノの形の違いが細かく見える。
##  3) ブレイク: 手球の位置6通り × BREAK 160/180/200% × 照準5通り × 不揃いのラック4種で、落ちた的球の平均とスクラッチ。
## 実行: <Godot> --headless --path . -s res://tests/pocket_rate.gd

const SHOTS: int = 400
const NOISE_DEG: Array[float] = [0.0, 0.5, 1.0]
const POWERS: Array[float] = [1.0, 1.25]
const MAX_CUT_DEG: float = 60.0
const BREAK_AIM_DEG: Array[float] = [0.0, -0.2, 0.2, -0.4, 0.4]
const BREAK_RACKS: int = 4

var _world: BilliardPhysicsWorld
var _pockets: Array[PocketShape] = []


func _init() -> void:
	_world = BilliardPhysicsWorld.new()
	root.add_child(_world)
	_world.set_process(false)
	_pockets = RailGeometry.build_pockets()
	print("mouth: corner offset %.2f  side half %.2f (scale 1.0 px)" % [
			TableGeometry.CORNER_MOUTH_OFFSET / TableGeometry.WORLD_SCALE, TableGeometry.SIDE_MOUTH_HALF / TableGeometry.WORLD_SCALE])
	var setups: Array[Dictionary] = _make_setups()
	print("pocketing rate: %d random shots, cut <= %d deg, aim at the mouth centre" % [setups.size(), roundi(MAX_CUT_DEG)])
	for power in POWERS:
		for noise in NOISE_DEG:
			_run(setups, power, noise)
	_mouth_sweep()
	_breaks()
	quit()


## 盤面: 手球・的球の位置、狙うポケット、カットの角度。
func _make_setups() -> Array[Dictionary]:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 31
	var r: float = TableGeometry.BALL_RADIUS
	var size: Vector2 = TableGeometry.PLAYFIELD_SIZE
	var out: Array[Dictionary] = []
	while out.size() < SHOTS:
		var cue: Vector2 = Vector2(rng.randf_range(r * 2.0, size.x - r * 2.0), rng.randf_range(r * 2.0, size.y - r * 2.0))
		var obj: Vector2 = Vector2(rng.randf_range(r * 2.0, size.x - r * 2.0), rng.randf_range(r * 2.0, size.y - r * 2.0))
		if cue.distance_to(obj) < r * 6.0:
			continue
		var best: Dictionary = {}
		for i in range(_pockets.size()):
			var to_pocket: Vector2 = (_pockets[i].mouth_center - obj).normalized()
			var ghost: Vector2 = obj - to_pocket * r * 2.0
			var approach: Vector2 = ghost - cue
			if approach.dot(to_pocket) <= 0.0:
				continue
			var cut: float = rad_to_deg(absf(approach.angle_to(to_pocket)))
			if cut <= MAX_CUT_DEG and (best.is_empty() or cut < float(best["cut"])):
				# 左上・上中央・右上・左下・下中央・右下(RailGeometry.build_pockets の順)
				best = {"cue": cue, "obj": obj, "ghost": ghost, "cut": cut, "side": i == 1 or i == 4}
		if not best.is_empty():
			out.append(best)
	return out


func _settle(steps_limit: int) -> void:
	var steps: int = 0
	while _world.is_any_moving() and steps < steps_limit:
		_world.step(BilliardPhysicsWorld.FIXED_DT)
		steps += 1


func _run(setups: Array[Dictionary], power: float, noise_deg: float) -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 7
	var made: int = 0
	var by_cut: Dictionary = {0: [0, 0], 20: [0, 0], 40: [0, 0]}
	var by_kind: Dictionary = {"corner": [0, 0], "side": [0, 0]}
	for s in setups:
		var cue: BallState = BallState.new(0, s["cue"])
		var obj: BallState = BallState.new(1, s["obj"])
		var states: Array[BallState] = [cue, obj]
		_world.setup(states)
		var aim: Vector2 = ((s["ghost"] as Vector2) - (s["cue"] as Vector2)).normalized()
		if noise_deg > 0.0:
			aim = aim.rotated(deg_to_rad(rng.randfn(0.0, noise_deg)))
		var shot: Dictionary = ShotController.shot_state(aim, power, 0.0, 0.0, 0.0, CueType.Kind.PLAY)
		_world.set_ball_velocity(0, shot["velocity"], shot["spin"], shot["side_spin"], shot["vertical_velocity"])
		_settle(120 * 20)
		var ok: int = 1 if obj.is_pocketed else 0
		made += ok
		var bucket: int = mini(int(float(s["cut"]) / 20.0), 2) * 20
		var kind: String = "side" if s["side"] else "corner"
		by_cut[bucket][0] += ok
		by_cut[bucket][1] += 1
		by_kind[kind][0] += ok
		by_kind[kind][1] += 1
	var line: String = "  PLAY %d%% aim sd %.1f deg: made %2d%%" % [roundi(power * 100.0), noise_deg,
			roundi(100.0 * made / setups.size())]
	for bucket in [0, 20, 40]:
		var v: Array = by_cut[bucket]
		line += "  cut %d-%d:%2d%%" % [bucket, bucket + 20, roundi(100.0 * v[0] / maxi(v[1], 1))]
	for kind in ["corner", "side"]:
		var v: Array = by_kind[kind]
		line += "  %s:%2d%%" % [kind, roundi(100.0 * v[0] / maxi(v[1], 1))]
	print(line)


func _mouth_sweep() -> void:
	var d: float = TableGeometry.BALL_RADIUS * 2.0
	var speed: float = ShotController.power_to_speed(0.6)
	var step: float = 0.1 * TableGeometry.WORLD_SCALE
	print("mouth sweep (width that drops, in ball diameters; approach angle from straight in):")
	for idx in [0, 1]:
		var p: PocketShape = _pockets[idx]
		var line: String = "  %s:" % ("corner" if idx == 0 else "side  ")
		for approach in [0.0, 20.0, 40.0, 60.0]:
			var dir: Vector2 = p.outward.rotated(deg_to_rad(approach))
			var made: int = 0
			var off: float = -3.0 * d
			while off <= 3.0 * d:
				var ball: BallState = BallState.new(1, p.mouth_center - dir * (8.0 * d) + dir.orthogonal() * off)
				var states: Array[BallState] = [ball]
				_world.setup(states)
				_world.set_ball_velocity(1, dir * speed, dir * speed)
				_settle(120 * 8)
				if ball.is_pocketed:
					made += 1
				off += step
			line += "  %2d deg %.2f" % [roundi(approach), made * step / d]
		print(line)


func _breaks() -> void:
	var head: Vector2 = TableGeometry.get_head_spot()
	var h: float = TableGeometry.PLAYFIELD_SIZE.y
	var r: float = TableGeometry.BALL_RADIUS
	var s: float = TableGeometry.WORLD_SCALE
	var positions: Array[Vector2] = [head, Vector2(head.x, h * 0.25), Vector2(head.x, h * 0.75),
			Vector2(head.x, r + 10.0 * s), Vector2(head.x, h - r - 10.0 * s), Vector2(head.x - 40.0 * s, r + 20.0 * s)]
	var layout_source: GameManager = GameManager.new()
	var foot: Vector2 = TableGeometry.get_foot_spot()
	var line: String = "break (positions 6 x aim 5 x racks %d):" % BREAK_RACKS
	for power in [1.6, 1.8, 2.0]:
		var balls_in: int = 0
		var scratches: int = 0
		var shots: int = 0
		for pos in positions:
			for aim_deg in BREAK_AIM_DEG:
				for rack in range(BREAK_RACKS):
					var states: Array[BallState] = layout_source._create_initial_layout(GameManager.RACK_JITTER, rack)
					states[0].position = pos
					_world.setup(states)
					var aim: Vector2 = (foot - pos).normalized().rotated(deg_to_rad(aim_deg))
					var shot: Dictionary = ShotController.shot_state(aim, power, 0.0, 0.0, 0.0, CueType.Kind.BREAK)
					_world.set_ball_velocity(0, shot["velocity"], shot["spin"], shot["side_spin"], shot["vertical_velocity"])
					_settle(120 * 30)
					for st in states:
						if st.is_pocketed:
							if st.ball_id == 0:
								scratches += 1
							else:
								balls_in += 1
					shots += 1
		line += "  BREAK %d%%: balls in %.2f scratch %d%%" % [roundi(power * 100.0), float(balls_in) / shots,
				roundi(100.0 * scratches / shots)]
	layout_source.free()
	print(line)
