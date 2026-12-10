extends SceneTree
## 横回転(ひねり)の確認(ヘッドレス)。手球だけを打ち、撞点の横を変えてクッションに当てる。
##  - 真っすぐ(垂直に)当てる: ひねりなしはまっすぐ戻り、右ひねりは右へ、左ひねりは左へ、効きは撞点の横に単調。
##  - 斜めに当てる(スクワートなしで入射角をそろえる): ひねりなしは入射より少し狭く戻り、順ひねりは広く、逆ひねりは狭く。
##    45°ではひねりなしでもクッションの摩擦が上限に達しているので、逆ひねりはひねりなしと同じ(20°で狭まることを見る)。
##  - スクワート: 横を撞くと狙った向きから反対側へずれる(キューごとの角度)。縦だけならずれない。
##  - 横回転は時間とともに無くなり、止まった球のその場の回転も止まる。向きは鉛直軸まわりにだけ回る。
##  - 同じショットは同じ結果(決定的)。
## 実行: <Godot> --headless --path . -s res://tests/side_spin_shots.gd

const SIDES: Array[float] = [-1.0, -0.5, 0.0, 0.5, 1.0]

var _world: BilliardPhysicsWorld
var _problems: int = 0


func _init() -> void:
	_world = BilliardPhysicsWorld.new()
	root.add_child(_world)
	_world.set_process(false)
	_straight_into_rail()
	_angled_into_rail()
	_squirt()
	_spin_in_place()
	_deterministic()
	print("problems=%d" % _problems)
	quit()


func _check(ok: bool, label: String) -> void:
	print("%s %s" % ["ok  " if ok else "FAIL", label])
	if not ok:
		_problems += 1


## 手球だけを start から aim へ、撞点の横 side・縦 0 で撞く。最初にクッションで跳ね返った直後の速度を返す。
## run_to_stop なら止まるまで進める。squirt = false ならスクワートなし(入射角をそろえる)。
func _shoot(start: Vector2, aim: Vector2, side: float, power: float = 1.0,
		kind: CueType.Kind = CueType.Kind.PLAY, run_to_stop: bool = false, squirt: bool = true) -> Dictionary:
	var cue: BallState = BallState.new(0, start)
	var states: Array[BallState] = [cue]
	_world.setup(states)
	var speed: float = ShotController.shot_speed(power, kind)
	var dir: Vector2 = ShotController.squirt_direction(aim, side, kind) if squirt else aim.normalized()
	var v: Vector2 = dir * speed
	_world.set_ball_velocity(0, v, ShotController.spin_for(v, 0.0, kind), ShotController.side_spin_for(speed, side, kind))
	var incoming: Vector2 = Vector2.ZERO
	var outgoing: Vector2 = Vector2.ZERO
	var steps: int = 0
	while _world.is_any_moving() and steps < 120 * 30:
		var before: Vector2 = cue.velocity
		_world.step(BilliardPhysicsWorld.FIXED_DT)
		steps += 1
		if outgoing == Vector2.ZERO and before.dot(cue.velocity) < before.length_squared() * 0.5:
			incoming = before
			outgoing = cue.velocity
			if not run_to_stop:
				break
	return {"incoming": incoming, "outgoing": outgoing, "cue": cue, "steps": steps, "dir": dir}


func _straight_into_rail() -> void:
	var size: Vector2 = TableGeometry.PLAYFIELD_SIZE
	var start: Vector2 = Vector2(size.x * 0.3, size.y * 0.8)
	var line: String = "straight into the top rail, sideways speed after (px/s, scale 1.0):"
	var sideways: Array[float] = []
	for side in SIDES:
		var r: Dictionary = _shoot(start, Vector2.UP, side)
		var out: Vector2 = r["outgoing"]
		sideways.append(out.x)
		line += "  x%+.1f:%+6.1f" % [side, out.x / TableGeometry.WORLD_SCALE]
	print(line)
	_check(absf(sideways[2]) < 0.001, "no side spin: comes straight back")
	_check(sideways[4] > 1.0 and sideways[0] < -1.0, "right english goes right, left english goes left")
	var mono: bool = true
	for i in range(sideways.size() - 1):
		mono = mono and sideways[i] < sideways[i + 1]
	_check(mono, "the sideways speed grows with the side tip offset")
	_check(is_equal_approx(sideways[0], -sideways[4]), "left and right are mirror images")


func _angled_into_rail() -> void:
	var size: Vector2 = TableGeometry.PLAYFIELD_SIZE
	var start: Vector2 = Vector2(size.x * 0.2, size.y * 0.8)
	var results: Dictionary = {}
	for angle in [45.0, 20.0]:
		var aim: Vector2 = Vector2.UP.rotated(deg_to_rad(angle))
		var line: String = "%d deg into the top rail, angle off the rail (deg from the normal):" % angle
		var angles: Array[float] = []
		for side in SIDES:
			var r: Dictionary = _shoot(start, aim, side, 1.0, CueType.Kind.PLAY, false, false)
			var out: Vector2 = r["outgoing"]
			angles.append(rad_to_deg(atan2(out.x, absf(out.y))))
			line += "  x%+.1f:%5.1f" % [side, angles[angles.size() - 1]]
		print(line)
		results[angle] = angles
	# 右へ進みながら上のレールに当たる: 右ひねり(+)が順ひねり
	var a45: Array[float] = results[45.0]
	var a20: Array[float] = results[20.0]
	_check(a45[2] < 45.0 and a45[2] > 35.0 and a20[2] < 20.0, "no side spin: a little narrower than the mirror angle")
	_check(a45[4] > a45[2] and a20[4] > a20[2], "running english widens")
	var mono: bool = true
	for i in range(a20.size() - 1):
		mono = mono and a20[i] < a20[i + 1]
	_check(mono, "at 20 deg the rebound angle grows with the side tip offset")
	_check(a20[0] < a20[2] and a45[0] <= a45[2] + 0.001, "reverse english narrows (at 45 deg friction is already at its limit)")


func _squirt() -> void:
	for kind in CueType.ORDER:
		var dir: Vector2 = ShotController.squirt_direction(Vector2.UP, 1.0, kind)
		var deg: float = rad_to_deg(Vector2.UP.angle_to(dir))
		print("squirt %s full right: %.2f deg" % [CueType.display_name(kind), deg])
		_check(is_equal_approx(-deg, CueType.squirt_deg(kind)) and dir.x < 0.0,
				"%s: full right english squirts left by %.1f deg" % [CueType.display_name(kind), CueType.squirt_deg(kind)])
	var half: Vector2 = ShotController.squirt_direction(Vector2.UP, 0.5, CueType.Kind.PLAY)
	_check(is_equal_approx(rad_to_deg(Vector2.UP.angle_to(half)), -CueType.squirt_deg(CueType.Kind.PLAY) * 0.25),
			"half english squirts a quarter (same curve as the spin)")
	_check(ShotController.squirt_direction(Vector2.UP, 0.0, CueType.Kind.BREAK) == Vector2.UP, "no side tip: no squirt")


func _spin_in_place() -> void:
	var size: Vector2 = TableGeometry.PLAYFIELD_SIZE
	var cue: BallState = BallState.new(0, size * 0.5)
	var states: Array[BallState] = [cue]
	_world.setup(states)
	var full: float = ShotController.side_spin_for(ShotController.shot_speed(1.25, CueType.Kind.PLAY), 1.0)
	_world.set_ball_velocity(0, Vector2.ZERO, Vector2.ZERO, full)
	var up_before: Vector3 = cue.orientation * Vector3.BACK
	var steps: int = 0
	while _world.is_any_moving() and steps < 120 * 10:
		_world.step(BilliardPhysicsWorld.FIXED_DT)
		steps += 1
	var seconds: float = float(steps) / 120.0
	print("spin in place from PLAY 125%% full english (%.0f px/s): stops after %.2f s" % [full, seconds])
	_check(not _world.is_any_moving() and seconds > 0.8 and seconds < 2.5, "spin in place stops in 0.8-2.5 s")
	# キューのデータの差し替え(カスタム・追加用)が効き、元に戻せること
	var custom: CueSpec = CueType.spec(CueType.Kind.PLAY).duplicate() as CueSpec
	custom.squirt_deg = 5.0
	CueType.set_spec(CueType.Kind.PLAY, custom)
	var swapped: bool = is_equal_approx(CueType.squirt_deg(CueType.Kind.PLAY), 5.0)
	CueType.reset_specs()
	_check(swapped and is_equal_approx(CueType.squirt_deg(CueType.Kind.PLAY), 1.5),
			"a custom CueSpec replaces the cue's values and reset_specs restores them")
	_check(cue.position == size * 0.5, "spinning in place does not move the ball")
	_check((cue.orientation * Vector3.BACK).is_equal_approx(up_before), "spinning turns the ball only around the vertical axis")
	_check(not cue.orientation.is_equal_approx(Basis.IDENTITY), "the ball pattern turned")


func _deterministic() -> void:
	var size: Vector2 = TableGeometry.PLAYFIELD_SIZE
	var start: Vector2 = Vector2(size.x * 0.2, size.y * 0.7)
	var aim: Vector2 = Vector2(1.0, -0.6).normalized()
	var a: Dictionary = _shoot(start, aim, 0.7, 1.2, CueType.Kind.PLAY, true)
	var pa: Vector2 = (a["cue"] as BallState).position
	var b: Dictionary = _shoot(start, aim, 0.7, 1.2, CueType.Kind.PLAY, true)
	var pb: Vector2 = (b["cue"] as BallState).position
	_check(pa == pb and int(a["steps"]) == int(b["steps"]), "same shot, same result")
