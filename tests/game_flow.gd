extends SceneTree
## Headless integration test of GameManager + rules through the real main scene.

var _evaluated: Array = []


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var main: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await process_frame
	var gm: GameManager = main.get_node("GameManager")
	var sc: ShotController = main.get_node("ShotController")
	var phys: BilliardPhysicsWorld = main.get_node("PhysicsWorld")
	gm.shot_evaluated.connect(func(f: Array[NineBallRules.FoulReason]) -> void: _evaluated.append(f.duplicate()))

	# 1) legal break: aim at the 1 ball
	var cue: BallState = phys.get_ball(0)
	var one: BallState = phys.get_ball(1)
	print("can_shoot before:", gm.can_shoot())
	await _shoot(sc, gm, (one.position - cue.position).normalized(), 1.6)
	print("break fouls:", _fmt(_evaluated.back()))

	# 2) miss everything: aim straight into a cushion away from balls (cue to a fresh spot first)
	gm.setup_balls()
	cue = phys.get_ball(0)
	await _shoot(sc, gm, Vector2.LEFT, 0.3)
	print("miss fouls:", _fmt(_evaluated.back()))

	# 3) scratch: put the cue ball in front of the top-left corner pocket and shoot into it
	gm.setup_balls()
	cue = phys.get_ball(0)
	cue.position = Vector2(30.0, 30.0) * TableGeometry.WORLD_SCALE
	await _shoot(sc, gm, Vector2(-1, -1).normalized(), 0.6)
	print("scratch fouls:", _fmt(_evaluated.back()), " cue respawned pocketed=", cue.is_pocketed, " pos=", cue.position)
	print("can_shoot after scratch:", gm.can_shoot())

	# 4) wrong first contact: hit the 2 ball first
	gm.setup_balls()
	cue = phys.get_ball(0)
	var two: BallState = phys.get_ball(2)
	cue.position = two.position + Vector2(-40.0, -30.0) * TableGeometry.WORLD_SCALE
	await _shoot(sc, gm, (two.position - cue.position).normalized(), 0.5)
	print("wrong-first fouls:", _fmt(_evaluated.back()))
	quit()


func _shoot(sc: ShotController, gm: GameManager, dir: Vector2, power: float) -> void:
	var before: int = _evaluated.size()
	var data: ShotData = ShotData.new()
	data.aim_direction = dir
	data.power = power
	print("fire ok:", sc.fire(data))
	var frames: int = 0
	while _evaluated.size() == before and frames < 3000:
		await process_frame
		frames += 1
	print("  frames until evaluated:", frames)


func _fmt(fouls: Variant) -> String:
	if fouls == null:
		return "<none>"
	var typed: Array[NineBallRules.FoulReason] = []
	typed.assign(fouls)
	var m: String = NineBallRules.format_foul_message(typed)
	return "LEGAL" if m.is_empty() else m
